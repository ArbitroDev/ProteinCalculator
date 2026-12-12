import 'package:drift/drift.dart' show Value;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:food_data/common_foods.dart';
import 'package:food_data/grams.dart';
import 'package:food_data/product_name.dart';
import 'package:food_data/quantity_unit.dart';
import 'package:protein_calculator/core/database/app_database.dart';
import 'package:protein_calculator/core/database/entries_dao.dart';
import 'package:protein_calculator/core/database/products_dao.dart';
import 'package:protein_calculator/core/database/protein_amounts.dart';
import 'package:protein_calculator/core/database/recipes_dao.dart';
import 'package:protein_calculator/core/database/tables.dart';
import 'package:protein_calculator/core/domain/creatine.dart';
import 'package:protein_calculator/core/domain/entry_mode.dart';
import 'package:protein_calculator/core/domain/portions.dart';
import 'package:protein_calculator/core/domain/protein_amount.dart';
import 'package:protein_calculator/core/domain/protein_calc.dart';
import 'package:protein_calculator/core/domain/recipe_calc.dart';
import 'package:protein_calculator/core/food_facts/product_lookup.dart';
import 'package:protein_calculator/core/providers.dart';
import 'package:protein_calculator/features/entry_form/entry_form_state.dart';
import 'package:protein_calculator/features/entry_form/suggestions.dart';
import 'package:protein_calculator/features/recipes/recipe_form_state.dart';

final recipeFormProvider = AsyncNotifierProvider.autoDispose
    .family<RecipeFormNotifier, RecipeFormState, RecipeFormArgs>(
      RecipeFormNotifier.new,
    );

/// Edits a recipe: its name, parts, weight once cooked and ingredients.
class RecipeFormNotifier extends AsyncNotifier<RecipeFormState> {
  RecipeFormNotifier(this.args);

  final RecipeFormArgs args;

  AppDatabase get _db => ref.read(databaseProvider);

  /// Next id of an ingredient, see [IngredientDraft.id].
  int _nextId = 0;

  /// Normalized names of the products, which a recipe added to the day
  /// cannot take to be saved.
  Set<String> _takenNames = const {};

  /// Whether parts of the recipe make an entry: a recipe added to the day,
  /// or an entry edited as a recipe.
  bool get _forDay => switch (args) {
    NewRecipeArgs(:final forDay) => forDay,
    EditRecipeArgs() => false,
    EditRecipeEntryArgs() => true,
  };

  @override
  Future<RecipeFormState> build() async {
    final db = ref.read(databaseProvider);
    if (_forDay) _takenNames = await db.productsDao.getNameKeys();
    final id = switch (args) {
      NewRecipeArgs(:final copyOf) => copyOf,
      EditRecipeArgs(:final recipeId) => recipeId,
      EditRecipeEntryArgs() => null,
    };
    if (args case EditRecipeEntryArgs(:final entryId)) {
      return _withNameStatus(await _entryForm(entryId));
    }
    if (id == null) return const RecipeFormState();
    final recipe = await db.productsDao.getProduct(id);
    if (recipe == null) return const RecipeFormState();
    final rows = await db.recipesDao.getIngredients(id);
    final form = RecipeFormState(
      name: recipe.name,
      parts: recipe.recipeParts ?? 1,
      cookedGrams: switch (recipe.recipeCookedGrams) {
        final grams? => gramsText(grams),
        null => '',
      },
      ingredients: [for (final row in rows) _fromRow(row, _nextId++)],
      creatineDoses: recipe.creatineDoses,
    );
    // A copy keeps the name until changed, which then tells it is taken.
    return args is NewRecipeArgs
        ? form.copyWith(errors: {RecipeFormError.nameTaken})
        : form;
  }

  /// The form of the entry [entryId], made from a recipe: its copy of the
  /// recipe, and what was eaten of it.
  Future<RecipeFormState> _entryForm(int entryId) async {
    final db = _db;
    final entry = await db.entriesDao.getEntry(entryId);
    // Deleted, or no longer made from a recipe: nothing to edit as one.
    if (entry == null || entry.recipeParts == null) {
      return const RecipeFormState(errors: {RecipeFormError.deleted});
    }
    final rows = await db.entriesDao.getEntryIngredients(entryId);
    final eatenParts = entry.recipeEatenParts;
    final consumed = entry.consumedGrams;
    return RecipeFormState(
      name: entry.name ?? '',
      parts: entry.recipeParts ?? 1,
      cookedGrams: switch (entry.recipeCookedGrams) {
        final grams? => gramsText(grams),
        null => '',
      },
      ingredients: [for (final row in rows) _fromRow(row, _nextId++)],
      eatenParts: eatenParts ?? 1,
      eatenByWeight: eatenParts == null && consumed != null,
      eatenGrams: eatenParts == null && consumed != null
          ? gramsText(consumed)
          : '',
      time: entry.createdAt,
      creatineDoses: entry.recipeCreatineDoses,
    );
  }

  static IngredientDraft _fromRow(IngredientRow row, int id) => IngredientDraft(
    id: id,
    source: row.source,
    count: row.count,
    form: EntryFormState(
      name: row.name,
      mode: row.mode,
      protein: switch (row.proteinGrams) {
        final grams? => proteinText(grams),
        null => '',
      },
      consumed: switch (row.consumedGrams) {
        final grams? => gramsText(grams),
        null => '',
      },
      proteinPerReference: switch (row.proteinPerReference) {
        final grams? => proteinText(grams),
        null => '',
      },
      reference: gramsText(row.referenceGrams ?? defaultReferenceGrams),
      unit: row.unit,
      portionLabel: row.portionLabel,
      portionGrams: row.portionGrams,
      fromCiqual: row.fromCiqual,
      picked: row.source != IngredientSource.free,
    ),
  );

  void _update(RecipeFormState Function(RecipeFormState) change) {
    final current = state.value;
    if (current == null) return;
    var next = change(current);
    // The protein of a part is checked again on saving: a change of the
    // quantities clears its error.
    final quantitiesChanged =
        !identical(next.ingredients, current.ingredients) ||
        next.parts != current.parts ||
        next.eatenParts != current.eatenParts ||
        next.eatenByWeight != current.eatenByWeight ||
        next.eatenGrams != current.eatenGrams ||
        next.cookedGrams != current.cookedGrams;
    if (quantitiesChanged &&
        (next.errors.contains(RecipeFormError.invalidProtein) ||
            next.errors.contains(RecipeFormError.invalidEatenGrams))) {
      next = next.copyWith(
        errors: {...next.errors}
          ..remove(RecipeFormError.invalidProtein)
          ..remove(RecipeFormError.invalidEatenGrams),
      );
    }
    state = AsyncData(_withNameStatus(next));
  }

  /// [form] knowing whether its name is taken, which unchecks saving it, as
  /// in the entry form.
  RecipeFormState _withNameStatus(RecipeFormState form) {
    final taken = _takenNames.contains(productNameKey(form.name));
    return form.copyWith(nameTaken: taken, keep: form.keep && !taken);
  }

  void setName(String value) => _update(
    (s) => s.copyWith(
      name: value,
      errors: {...s.errors}
        ..remove(RecipeFormError.nameRequired)
        ..remove(RecipeFormError.nameTaken),
    ),
  );

  void setParts(int value) =>
      _update((s) => s.copyWith(parts: value.clamp(1, maxPortions)));

  /// Sets the creatine doses in one part, from 0 to [maxCreatineDoses].
  void setCreatineDoses(int value) => _update(
    (s) => s.copyWith(creatineDoses: value.clamp(0, maxCreatineDoses)),
  );

  /// Sets the parts added to the day, for a recipe added to the day.
  void setEatenParts(int value) =>
      _update((s) => s.copyWith(eatenParts: value.clamp(1, maxPortions)));

  /// Sets whether the weight eaten is told rather than the parts. The
  /// weight starts as that of the parts eaten.
  void setEatenByWeight(bool value) => _update((s) {
    final totals = s.totals;
    final parts = totals == null
        ? null
        : recipeEntryAmount(totals, s.eatenParts);
    final grams = value && s.eatenGrams.isEmpty && parts is PerQuantityAmount
        ? gramsText(parts.consumedGrams)
        : s.eatenGrams;
    return s.copyWith(
      eatenByWeight: value,
      eatenGrams: grams,
      errors: {...s.errors}..remove(RecipeFormError.invalidEatenGrams),
    );
  });

  /// Sets the weight eaten, as typed.
  void setEatenGrams(String value) => _update(
    (s) => s.copyWith(
      eatenGrams: value,
      errors: {...s.errors}..remove(RecipeFormError.invalidEatenGrams),
    ),
  );

  /// Sets the time of the entry edited; a time yet to come is refused at
  /// once.
  void setTime(DateTime value) {
    final future = value.isAfter(ref.read(clockProvider)());
    _update((s) {
      final errors = {...s.errors}..remove(RecipeFormError.futureTime);
      if (future) errors.add(RecipeFormError.futureTime);
      return s.copyWith(time: value, errors: errors);
    });
  }

  /// Sets whether a recipe added to the day is also saved.
  void setKeep(bool value) => _update(
    (s) => s.copyWith(
      keep: value,
      errors: {...s.errors}
        ..remove(RecipeFormError.nameRequired)
        ..remove(RecipeFormError.nameTaken),
    ),
  );

  void setCookedGrams(String value) =>
      _update((s) => s.copyWith(cookedGrams: value));

  /// Unfolds the ingredient [index], folding the others; folds all if null.
  void expand(int? index) => _update(
    (s) => index == null
        ? s.copyWith(collapse: true)
        : s.copyWith(expanded: index),
  );

  void _add(IngredientDraft ingredient) => _update(
    (s) => s.copyWith(
      ingredients: [...s.ingredients, ingredient],
      expanded: s.ingredients.length,
      errors: {...s.errors}..remove(RecipeFormError.noIngredient),
    ),
  );

  /// Adds one portion of a common food, named in [languageCode].
  void addFood(CommonFood food, String languageCode) => _add(
    IngredientDraft(
      id: _nextId++,
      source: IngredientSource.food,
      form: EntryFormState(
        name: food.name(languageCode),
        mode: EntryMode.perQuantity,
        proteinPerReference: proteinText(food.proteinPer100),
        reference: gramsText(defaultReferenceGrams),
        consumed: gramsText(food.portionGrams),
        unit: food.unit,
        portionLabel: food.portion(languageCode),
        portionGrams: food.portionGrams,
        fromCiqual: true,
        picked: true,
      ),
    ),
  );

  /// Adds one portion of [product], without its creatine: the creatine of
  /// a recipe is counted in doses per part, see
  /// [RecipeFormState.creatineDoses].
  void addProduct(Product product) => _add(
    IngredientDraft(
      id: _nextId++,
      source: IngredientSource.product,
      form: switch (product.amount) {
        DirectAmount(:final proteinGrams) => EntryFormState(
          name: product.name,
          protein: proteinText(proteinGrams),
          picked: true,
        ),
        PerQuantityAmount(
          :final consumedGrams,
          :final proteinPerReference,
          :final referenceGrams,
          :final unit,
        ) =>
          EntryFormState(
            name: product.name,
            mode: EntryMode.perQuantity,
            consumed: gramsText(consumedGrams),
            proteinPerReference: proteinText(proteinPerReference),
            reference: gramsText(referenceGrams),
            unit: unit,
            portionGrams: consumedGrams,
            picked: true,
          ),
      },
    ),
  );

  /// Adds a food typed for this recipe only, named [name], whose values are
  /// left for the user.
  void addFree(String name) => _add(
    IngredientDraft(
      id: _nextId++,
      source: IngredientSource.free,
      form: EntryFormState(name: name.trim(), mode: EntryMode.perQuantity),
    ),
  );

  /// Looks up [barcode], scanned, and adds its product: one portion of a
  /// saved product, as picked among the suggestions; or else a food of the
  /// recipe only, filled in from Open Food Facts, whose quantity is left to
  /// the user, named in [language]. Returns what was found, which tells
  /// what is missing.
  Future<ProductLookup> scanned(
    String barcode, {
    required String language,
  }) async {
    final lookup = ref.read(productLookupProvider);
    final result = await lookup.lookUp(barcode, language: language);
    if (!ref.mounted) return result;
    switch (result) {
      case SavedProductFound(:final product) when isIngredient(product):
        addProduct(product);
      case SavedProductFound():
        break;
      case ScannedProductFound(:final scan):
        final protein = scan.proteinPer100;
        final serving = scan.servingQuantity;
        _add(
          IngredientDraft(
            id: _nextId++,
            source: IngredientSource.free,
            form: EntryFormState(
              name: scannedProductName(scan.name, scan.brands) ?? '',
              mode: EntryMode.perQuantity,
              // An ingredient may have no protein, as sugar.
              proteinPerReference: protein == null ? '' : proteinText(protein),
              reference: gramsText(defaultReferenceGrams),
              consumed: serving == null ? '' : gramsText(serving),
              unit: scan.unit,
            ),
          ),
        );
      case ProductNotFound() || ProductLookupFailed():
        break;
    }
    return result;
  }

  void updateIngredient(
    int index,
    EntryFormState Function(EntryFormState) change,
  ) => _update((s) {
    final ingredients = [...s.ingredients];
    ingredients[index] = ingredients[index].copyWith(
      form: change(ingredients[index].form),
    );
    return s.copyWith(
      ingredients: ingredients,
      errors: {...s.errors}..remove(RecipeFormError.invalidIngredient),
    );
  });

  /// Sets how many units of a protein amount typed directly the ingredient
  /// [index] counts.
  void setCount(int index, int count) => _update((s) {
    final ingredients = [...s.ingredients];
    ingredients[index] = ingredients[index].copyWith(
      count: count.clamp(1, maxPortions).toDouble(),
    );
    return s.copyWith(ingredients: ingredients);
  });

  void removeIngredient(int index) => _update((s) {
    final ingredients = [...s.ingredients]..removeAt(index);
    final expanded = s.expanded;
    return s.copyWith(
      ingredients: ingredients,
      expanded: expanded != null && expanded > index ? expanded - 1 : expanded,
      collapse: expanded == index,
      errors: {...s.errors}..remove(RecipeFormError.invalidIngredient),
    );
  });

  /// Checks and saves the recipe; for a recipe added to the day, adds its
  /// parts eaten to the day, and saves it only if asked. Returns whether it
  /// was done.
  Future<bool> submit() async {
    final current = state.value;
    if (current == null) return false;
    final name = current.name.trim();
    final id = switch (args) {
      EditRecipeArgs(:final recipeId) => recipeId,
      // An entry saves a new recipe, if asked.
      NewRecipeArgs() || EditRecipeEntryArgs() => null,
    };
    final forDay = _forDay;
    // Added to the day only, it may stay unnamed, like an entry.
    final save = !forDay || current.keep;
    final errors = <RecipeFormError>{};
    if (save && !isValidName(name)) errors.add(RecipeFormError.nameRequired);
    if (save &&
        errors.isEmpty &&
        await _db.productsDao.isNameTaken(name, exceptId: id)) {
      errors.add(RecipeFormError.nameTaken);
    }
    final invalid = current.ingredients.indexWhere(
      (i) => i.values == null || !isValidName(i.form.name.trim()),
    );
    if (current.ingredients.isEmpty) errors.add(RecipeFormError.noIngredient);
    if (invalid >= 0) errors.add(RecipeFormError.invalidIngredient);
    final totals = current.totals;
    final amount = totals == null ? null : recipeAmount(totals);
    final eaten = totals == null || !forDay
        ? null
        : current.eatenAmount(totals);
    final weighed = totals != null && current.eatenWeighed(totals);
    if (forDay && weighed && eaten == null) {
      errors.add(RecipeFormError.invalidEatenGrams);
    }
    final time = current.time;
    if (time != null && time.isAfter(ref.read(clockProvider)())) {
      errors.add(RecipeFormError.futureTime);
    }
    if (invalid < 0 &&
        amount != null &&
        (!isValidRecipeAmount(amount) ||
            (eaten != null && !isValidRecipeAmount(eaten)))) {
      errors.add(RecipeFormError.invalidProtein);
    }
    if (errors.isNotEmpty ||
        totals == null ||
        amount == null ||
        (forDay && eaten == null)) {
      if (ref.mounted) {
        state = AsyncData(
          current.copyWith(
            errors: errors,
            expanded: invalid >= 0 ? invalid : null,
          ),
        );
      }
      return false;
    }

    final cooked = parseGrams(current.cookedGrams);
    final db = _db;
    final now = ref.read(clockProvider)();
    var deleted = false;
    final entryRecipe = EntryRecipe(
      parts: totals.parts,
      cookedGrams: cooked != null && cooked > 0 ? cooked : null,
      eatenParts: weighed ? null : current.eatenParts,
      creatineDoses: current.creatineDoses,
      ingredients: [
        for (final ingredient in current.ingredients)
          entryIngredientFrom(_companion(ingredient)),
      ],
    );
    final eatenDoses = forDay ? current.eatenCreatineDoses(totals) : 0;
    // Counted in parts, as an entry from the recipe saved: a part weighs
    // the reference of the amount.
    final portionGrams = switch (eaten) {
      PerQuantityAmount(:final referenceGrams) => referenceGrams,
      DirectAmount() || null => null,
    };
    try {
      await db.transaction(() async {
        final Entry? entry;
        if (args case EditRecipeEntryArgs(:final entryId)) {
          entry = await db.entriesDao.getEntry(entryId);
          // Deleted meanwhile, or no longer made from a recipe: nothing
          // saved, not even the recipe.
          if (entry == null || entry.recipeParts == null) {
            deleted = true;
            return;
          }
        } else {
          entry = null;
        }
        // The recipe goes first so this entry counts as its first use.
        if (save) {
          deleted =
              null ==
              await db.recipesDao.saveRecipe(
                id: id,
                name: name,
                parts: totals.parts,
                cookedGrams: cooked != null && cooked > 0 ? cooked : null,
                amount: amount,
                creatineDoses: current.creatineDoses,
                ingredients: [
                  for (final ingredient in current.ingredients)
                    _companion(ingredient),
                ],
                now: now,
              );
        }
        if (eaten == null) return;
        if (entry != null) {
          deleted = !await db.entriesDao.updateEntry(
            entry
                .withAmount(eaten)
                .copyWith(
                  name: Value(name.isEmpty ? null : name),
                  portionLabel: const Value(null),
                  portionGrams: Value(portionGrams),
                  creatineDoses: eatenDoses,
                ),
            createdAt: time,
            recipe: ReplaceRecipe(entryRecipe),
          );
        } else {
          await db.entriesDao.insertEntry(
            name: name.isEmpty ? null : name,
            amount: eaten,
            createdAt: now,
            portionGrams: portionGrams,
            creatineDoses: eatenDoses,
            recipe: entryRecipe,
          );
        }
      });
    } on DuplicateProductNameException {
      if (ref.mounted) {
        state = AsyncData(
          current.copyWith(errors: {RecipeFormError.nameTaken}),
        );
      }
      return false;
    }
    if (deleted) {
      if (ref.mounted) {
        state = AsyncData(current.copyWith(errors: {RecipeFormError.deleted}));
      }
      return false;
    }
    return true;
  }

  static RecipeIngredientsCompanion _companion(IngredientDraft ingredient) {
    final values = ingredient.values!;
    final form = ingredient.form;
    final columns = amountColumns(switch (values.mode) {
      EntryMode.direct => DirectAmount(values.proteinGrams!),
      EntryMode.perQuantity => PerQuantityAmount(
        consumedGrams: values.consumedGrams!,
        proteinPerReference: values.proteinPerReference!,
        referenceGrams: values.referenceGrams!,
        unit: values.unit,
      ),
    });
    final portion = values.mode == EntryMode.perQuantity
        ? form.portionGrams
        : null;
    return RecipeIngredientsCompanion.insert(
      recipeId: 0,
      position: 0,
      source: ingredient.source,
      name: form.name.trim(),
      mode: columns.mode,
      proteinGrams: Value(columns.directGrams),
      count: Value(values.count),
      consumedGrams: Value(columns.consumedGrams),
      proteinPerReference: Value(columns.proteinPerReference),
      referenceGrams: Value(columns.referenceGrams),
      unit: Value(
        values.mode == EntryMode.perQuantity ? values.unit : QuantityUnit.grams,
      ),
      portionLabel: Value(portion == null ? null : form.portionLabel),
      portionGrams: Value(portion),
      fromCiqual: Value(form.fromCiqual),
    );
  }
}
