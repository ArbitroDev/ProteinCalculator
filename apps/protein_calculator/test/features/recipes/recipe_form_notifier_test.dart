import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:food_data/common_foods.dart';
import 'package:food_data/open_food_facts.dart';
import 'package:food_data/quantity_unit.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:protein_calculator/core/database/app_database.dart';
import 'package:protein_calculator/core/database/protein_amounts.dart';
import 'package:protein_calculator/core/domain/entry_mode.dart';
import 'package:protein_calculator/core/domain/product_kind.dart';
import 'package:protein_calculator/core/domain/protein_amount.dart';
import 'package:protein_calculator/core/domain/recipe_calc.dart';
import 'package:protein_calculator/core/food_facts/product_lookup.dart';
import 'package:protein_calculator/core/providers.dart';
import 'package:protein_calculator/features/recipes/recipe_form_notifier.dart';
import 'package:protein_calculator/features/recipes/recipe_form_state.dart';

import '../../helpers.dart';

void main() {
  late AppDatabase db;
  late ProviderContainer container;
  const egg = CommonFood(
    ciqualCode: 22000,
    family: 'eggs',
    nameFr: 'Œuf',
    nameEn: 'Egg',
    proteinPer100: 12.7,
    portionFr: '1 œuf moyen',
    portionEn: '1 medium egg',
    portionGrams: 50,
  );

  /// What Open Food Facts answers about any barcode.
  late http.Response Function() foodFacts;

  setUp(() {
    db = openTestDatabase();
    foodFacts = () => http.Response('', 404);
    container = ProviderContainer(
      overrides: [
        databaseProvider.overrideWithValue(db),
        clockProvider.overrideWithValue(() => DateTime(2026, 10, 1, 9)),
        openFoodFactsProvider.overrideWithValue(
          OpenFoodFacts(
            MockClient((_) async => foodFacts()),
            appName: 'ProteinCalculator',
            appVersion: Future.value('1.3.0'),
          ),
        ),
      ],
    );
    addTearDown(() async {
      container.dispose();
      await db.close();
    });
  });

  Future<RecipeFormNotifier> open(RecipeFormArgs args) async {
    final subscription = container.listen(recipeFormProvider(args), (_, _) {});
    addTearDown(subscription.close);
    await container.read(recipeFormProvider(args).future);
    return container.read(recipeFormProvider(args).notifier);
  }

  RecipeFormState stateOf(RecipeFormArgs args) =>
      container.read(recipeFormProvider(args)).value!;

  const args = NewRecipeArgs();

  test('adds a common food, a product and a free food', () async {
    final whey = await db.productsDao.insertProduct(
      name: 'Whey',
      amount: const DirectAmount(24),
      createdAt: DateTime(2026, 9, 1),
      creatineDoses: 1,
    );
    final form = await open(args);
    form
      ..addFood(egg, 'fr')
      ..addProduct((await db.productsDao.getProduct(whey))!)
      ..addFree('Sauce');

    final ingredients = stateOf(args).ingredients;
    expect(ingredients.map((i) => i.source), [
      IngredientSource.food,
      IngredientSource.product,
      IngredientSource.free,
    ]);
    expect(ingredients[0].values!.protein, 6.4);
    expect(ingredients[1].form.mode, EntryMode.direct);
    expect(ingredients[1].values!.protein, 24);
    // The free food waits for its values; the last one added is unfolded.
    expect(ingredients[2].values, isNull);
    expect(stateOf(args).expanded, 2);
  });

  test('one ingredient is unfolded at a time, and can be removed', () async {
    final form = await open(args);
    form
      ..addFood(egg, 'fr')
      ..addFood(egg, 'en')
      ..expand(0);
    expect(stateOf(args).expanded, 0);

    form.removeIngredient(0);
    expect(stateOf(args).ingredients.single.form.name, 'Egg');
    expect(stateOf(args).expanded, isNull);
  });

  test('counts the units of a protein typed directly', () async {
    final bar = await db.productsDao.insertProduct(
      name: 'Barre',
      amount: const DirectAmount(14),
      createdAt: DateTime(2026, 9, 1),
    );
    final form = await open(args);
    form
      ..addProduct((await db.productsDao.getProduct(bar))!)
      ..setCount(0, 2);

    expect(stateOf(args).ingredients.single.values!.protein, 28);
  });

  test('saves a recipe, its parts and its cooked weight', () async {
    final form = await open(args);
    form
      ..setName('Œufs brouillés')
      ..addFood(egg, 'fr')
      ..updateIngredient(0, (f) => f.copyWith(consumed: '200'))
      ..setParts(2)
      ..setCookedGrams('180');

    expect(await form.submit(), isTrue);

    final recipe = (await db.select(db.products).get()).single;
    expect(recipe.kind, ProductKind.recipe);
    expect(recipe.recipeParts, 2);
    expect(recipe.recipeCookedGrams, 180);
    // 200 g of egg: 25.4 g, in 2 parts of 90 g.
    expect(
      recipe.amount,
      const PerQuantityAmount(
        consumedGrams: 90,
        proteinPerReference: 12.7,
        referenceGrams: 90,
      ),
    );
    final ingredient = (await db.recipesDao.getIngredients(recipe.id)).single;
    expect(ingredient.portionLabel, '1 œuf moyen');
    expect(ingredient.fromCiqual, isTrue);
  });

  test('saves the creatine doses of one part, up to 9', () async {
    final form = await open(args);
    form
      ..setName('Shake')
      ..addFood(egg, 'fr')
      ..setCreatineDoses(12);
    expect(stateOf(args).creatineDoses, 9);
    form.setCreatineDoses(1);

    expect(await form.submit(), isTrue);

    final recipe = (await db.select(db.products).get()).single;
    expect(recipe.creatineDoses, 1);
    container.invalidate(recipeFormProvider(EditRecipeArgs(recipe.id)));
    await open(EditRecipeArgs(recipe.id));
    expect(stateOf(EditRecipeArgs(recipe.id)).creatineDoses, 1);
  });

  test('a drink is saved in milliliters, parts included', () async {
    final form = await open(args);
    form
      ..setName('Shake')
      ..addFree('Lait')
      ..updateIngredient(
        0,
        (f) => f.copyWith(
          consumed: '500',
          proteinPerReference: '3,4',
          unit: QuantityUnit.milliliters,
        ),
      )
      ..setParts(2);

    expect(stateOf(args).unit, QuantityUnit.milliliters);
    expect(await form.submit(), isTrue);

    final recipe = (await db.select(db.products).get()).single;
    expect(
      recipe.amount,
      const PerQuantityAmount(
        consumedGrams: 250,
        proteinPerReference: 8.5,
        referenceGrams: 250,
        unit: QuantityUnit.milliliters,
      ),
    );
  });

  group('added to the day', () {
    const forDay = NewRecipeArgs(forDay: true);

    Future<RecipeFormNotifier> scrambled() async {
      final form = await open(forDay);
      form
        ..addFood(egg, 'fr')
        ..updateIngredient(0, (f) => f.copyWith(consumed: '200'))
        ..setParts(2)
        ..setCookedGrams('180')
        ..setEatenParts(2);
      return form;
    }

    test('adds its parts eaten, without saving it nor a name', () async {
      final form = await scrambled();

      expect(await form.submit(), isTrue);

      expect(await db.select(db.products).get(), isEmpty);
      final entry = (await db.select(db.entries).get()).single;
      expect(entry.name, isNull);
      // 2 parts of 90 g with 12.7 g of protein each, counted in parts.
      expect(
        entry.amount,
        const PerQuantityAmount(
          consumedGrams: 180,
          proteinPerReference: 12.7,
          referenceGrams: 90,
        ),
      );
      expect(entry.portionGrams, 90);
    });

    test(
      'adds the creatine of its parts eaten, or of the weight eaten',
      () async {
        final form = await scrambled();
        form.setCreatineDoses(1);
        expect(await form.submit(), isTrue);

        var entry = (await db.select(db.entries).get()).single;
        expect(entry.creatineDoses, 2);
        expect(entry.creatineDoseGrams, isNotNull);
        expect(entry.recipeCreatineDoses, 1);

        // 40 g, less than half a part of 90 g: no dose.
        final args = EditRecipeEntryArgs(entry.id);
        final edit = await open(args);
        expect(stateOf(args).creatineDoses, 1);
        edit
          ..setEatenByWeight(true)
          ..setEatenGrams('40');
        expect(await edit.submit(), isTrue);
        entry = (await db.entriesDao.getEntry(entry.id))!;
        expect(entry.creatineDoses, 0);
        expect(entry.creatineDoseGrams, isNull);
        expect(entry.recipeCreatineDoses, 1);
      },
    );

    test('cannot be saved under the name of a product', () async {
      await db.productsDao.insertProduct(
        name: 'Omelette',
        amount: const DirectAmount(20),
        createdAt: DateTime(2026, 9, 1),
      );
      final form = await scrambled();
      form
        ..setKeep(true)
        ..setName('omelette');

      expect(stateOf(forDay).nameTaken, isTrue);
      expect(stateOf(forDay).keep, isFalse);

      // Added to the day only, the name of a product is fine.
      expect(await form.submit(), isTrue);
      expect((await db.select(db.entries).get()).single.name, 'omelette');
    });

    test('saves it too when asked, then needs a name', () async {
      final form = await scrambled();
      form.setKeep(true);
      expect(await form.submit(), isFalse);
      expect(stateOf(forDay).errors, {RecipeFormError.nameRequired});

      form.setName('Œufs brouillés');
      expect(await form.submit(), isTrue);

      final recipe = (await db.select(db.products).get()).single;
      expect(recipe.kind, ProductKind.recipe);
      final entry = (await db.select(db.entries).get()).single;
      expect(entry.name, 'Œufs brouillés');
      expect(entry.amount.proteinGrams, closeTo(25.4, 0.05));
    });
  });

  test('needs a name and an ingredient with values', () async {
    final form = await open(args);
    expect(await form.submit(), isFalse);
    expect(stateOf(args).errors, {
      RecipeFormError.nameRequired,
      RecipeFormError.noIngredient,
    });

    form
      ..setName('Sauce maison')
      ..addFree('Sauce');
    expect(await form.submit(), isFalse);
    expect(stateOf(args).errors, {RecipeFormError.invalidIngredient});
    expect(stateOf(args).expanded, 0);
  });

  test('an ingredient may have no protein, but not more than its '
      'reference', () async {
    final form = await open(args);
    form
      ..setName('Vinaigrette')
      ..addFood(egg, 'fr')
      ..addFree('Huile')
      ..updateIngredient(
        1,
        (f) => f.copyWith(consumed: '20', proteinPerReference: '0'),
      );
    expect(stateOf(args).ingredients[1].values!.protein, 0);

    form.updateIngredient(1, (f) => f.copyWith(proteinPerReference: '120'));
    expect(stateOf(args).ingredients[1].values, isNull);
  });

  test('refuses a part without protein, until the quantities '
      'change', () async {
    final form = await open(args);
    form
      ..setName('Eau citronnée')
      ..addFree('Eau')
      ..updateIngredient(
        0,
        (f) => f.copyWith(consumed: '500', proteinPerReference: '0'),
      );
    expect(await form.submit(), isFalse);
    expect(stateOf(args).errors, {RecipeFormError.invalidProtein});
    expect(await db.select(db.products).get(), isEmpty);

    form.setParts(2);
    expect(stateOf(args).errors, isEmpty);
  });

  test('tells a recipe deleted meanwhile, saving nothing', () async {
    final form = await open(args);
    form
      ..setName('Omelette')
      ..addFood(egg, 'fr');
    expect(await form.submit(), isTrue);
    final id = (await db.select(db.products).get()).single.id;

    final edit = EditRecipeArgs(id);
    final editing = await open(edit);
    await db.productsDao.deleteProduct(id);

    expect(await editing.submit(), isFalse);
    expect(stateOf(edit).errors, {RecipeFormError.deleted});
    expect(await db.select(db.products).get(), isEmpty);
    expect(await db.select(db.recipeIngredients).get(), isEmpty);
  });

  test('reopens a recipe, and copies it under a taken name', () async {
    final form = await open(args);
    form
      ..setName('Omelette')
      ..addFood(egg, 'fr')
      ..setParts(3);
    expect(await form.submit(), isTrue);
    final id = (await db.select(db.products).get()).single.id;

    final edit = EditRecipeArgs(id);
    await open(edit);
    expect(stateOf(edit).name, 'Omelette');
    expect(stateOf(edit).parts, 3);
    expect(stateOf(edit).ingredients.single.form.picked, isTrue);

    final copy = NewRecipeArgs(copyOf: id);
    await open(copy);
    expect(stateOf(copy).errors, {RecipeFormError.nameTaken});
  });

  group('scanned barcode', () {
    const nutella = '3017620422003';

    test('a product of Open Food Facts waits for its quantity', () async {
      foodFacts = () => http.Response(
        jsonEncode({
          'product': {
            'product_name': 'Hazelnut spread',
            'brands': 'Nutella',
            'nutriments': {'proteins_100g': 6.3},
          },
          'result': {'id': 'product_found'},
        }),
        200,
      );
      final form = await open(args);

      expect(
        await form.scanned(nutella, language: 'fr'),
        isA<ScannedProductFound>(),
      );

      final ingredient = stateOf(args).ingredients.single;
      expect(ingredient.source, IngredientSource.free);
      expect(ingredient.form.name, contains('Hazelnut spread'));
      expect(ingredient.form.proteinPerReference, '6.3');
      expect(ingredient.values, isNull);
      expect(stateOf(args).expanded, 0);

      form.updateIngredient(0, (f) => f.copyWith(consumed: '200'));
      expect(stateOf(args).ingredients.single.values!.protein, 12.6);
    });

    test('a saved product is added as picked among the suggestions', () async {
      await db.productsDao.insertProduct(
        name: 'Nutella',
        amount: const PerQuantityAmount(
          consumedGrams: 15,
          proteinPerReference: 6.3,
          referenceGrams: 100,
        ),
        createdAt: DateTime(2026, 9, 1),
        barcode: nutella,
      );
      final form = await open(args);

      expect(
        await form.scanned(nutella, language: 'fr'),
        isA<SavedProductFound>(),
      );

      final ingredient = stateOf(args).ingredients.single;
      expect(ingredient.source, IngredientSource.product);
      expect(ingredient.form.consumed, '15');
    });

    test('a barcode nobody knows adds nothing', () async {
      final form = await open(args);

      expect(
        await form.scanned(nutella, language: 'fr'),
        isA<ProductNotFound>(),
      );
      expect(stateOf(args).ingredients, isEmpty);
    });
  });

  group('an entry made from a recipe', () {
    const forDay = NewRecipeArgs(forDay: true);

    /// Adds 2 parts of 90 g of scrambled eggs, made of 200 g of eggs cut
    /// in 2 parts, and returns the entry.
    Future<Entry> addScrambled() async {
      final form = await open(forDay);
      form
        ..addFood(egg, 'fr')
        ..updateIngredient(0, (f) => f.copyWith(consumed: '200'))
        ..setParts(2)
        ..setCookedGrams('180')
        ..setEatenParts(2);
      expect(await form.submit(), isTrue);
      return (await db.select(db.entries).get()).single;
    }

    test('keeps a copy of the recipe added to the day', () async {
      final entry = await addScrambled();
      expect(entry.recipeParts, 2);
      expect(entry.recipeCookedGrams, 180);
      expect(entry.recipeEatenParts, 2);
      final ingredients = await db.entriesDao.getEntryIngredients(entry.id);
      expect(ingredients.single.name, 'Œuf');
      expect(ingredients.single.consumedGrams, 200);
    });

    test('opens with its recipe and what was eaten of it', () async {
      final entry = await addScrambled();
      final args = EditRecipeEntryArgs(entry.id);
      await open(args);

      final form = stateOf(args);
      expect(form.parts, 2);
      expect(form.cookedGrams, '180');
      expect(form.ingredients.single.form.name, 'Œuf');
      expect(form.ingredients.single.form.consumed, '200');
      expect(form.eatenParts, 2);
      expect(form.eatenByWeight, isFalse);
      expect(form.time, DateTime(2026, 10, 1, 9));
      expect(form.keep, isFalse);
    });

    test('saves the entry only', () async {
      final entry = await addScrambled();
      final args = EditRecipeEntryArgs(entry.id);
      final form = await open(args);
      form
        ..setName('Omelette')
        ..setEatenParts(1)
        ..setTime(DateTime(2026, 10, 1, 8, 30));

      expect(await form.submit(), isTrue);

      expect(await db.select(db.products).get(), isEmpty);
      final saved = (await db.entriesDao.getEntry(entry.id))!;
      expect(saved.name, 'Omelette');
      expect(saved.createdAt, DateTime(2026, 10, 1, 8, 30));
      expect(saved.recipeEatenParts, 1);
      expect(
        saved.amount,
        const PerQuantityAmount(
          consumedGrams: 90,
          proteinPerReference: 12.7,
          referenceGrams: 90,
        ),
      );
    });

    test('takes a weight eaten, and opens again with it', () async {
      final entry = await addScrambled();
      final args = EditRecipeEntryArgs(entry.id);
      final form = await open(args);
      form.setEatenByWeight(true);
      // Starts as the weight of the parts eaten.
      expect(stateOf(args).eatenGrams, '180');
      form.setEatenGrams('135');

      expect(await form.submit(), isTrue);

      final saved = (await db.entriesDao.getEntry(entry.id))!;
      expect(saved.recipeEatenParts, isNull);
      expect(
        saved.amount,
        const PerQuantityAmount(
          consumedGrams: 135,
          proteinPerReference: 12.7,
          referenceGrams: 90,
        ),
      );
      container.invalidate(recipeFormProvider(args));
      await open(args);
      expect(stateOf(args).eatenByWeight, isTrue);
      expect(stateOf(args).eatenGrams, '135');
    });

    test('refuses a weight the forms do not take', () async {
      final entry = await addScrambled();
      final args = EditRecipeEntryArgs(entry.id);
      final form = await open(args);
      form
        ..setEatenByWeight(true)
        ..setEatenGrams('0');

      expect(await form.submit(), isFalse);
      expect(stateOf(args).errors, contains(RecipeFormError.invalidEatenGrams));
    });

    test('refuses a time yet to come', () async {
      final entry = await addScrambled();
      final args = EditRecipeEntryArgs(entry.id);
      final form = await open(args);
      form.setTime(DateTime(2026, 10, 1, 10));
      expect(stateOf(args).errors, contains(RecipeFormError.futureTime));

      expect(await form.submit(), isFalse);
      expect(
        (await db.entriesDao.getEntry(entry.id))!.createdAt,
        DateTime(2026, 10, 1, 9),
      );
    });

    test('saves a new recipe when asked, under a name of its own', () async {
      await db.productsDao.insertProduct(
        name: 'Omelette',
        amount: const DirectAmount(20),
        createdAt: DateTime(2026, 9, 1),
      );
      final entry = await addScrambled();
      final args = EditRecipeEntryArgs(entry.id);
      final form = await open(args);
      form
        ..setKeep(true)
        ..setName('omelette');
      expect(stateOf(args).nameTaken, isTrue);
      expect(stateOf(args).keep, isFalse);

      form
        ..setName('Brouillade')
        ..setKeep(true);
      expect(await form.submit(), isTrue);

      final recipe = (await db.productsDao.findByName('Brouillade'))!;
      expect(recipe.kind, ProductKind.recipe);
      expect(await db.recipesDao.getIngredients(recipe.id), hasLength(1));
      expect((await db.entriesDao.getEntry(entry.id))!.name, 'Brouillade');
    });

    test('saves nothing once the entry is deleted', () async {
      final entry = await addScrambled();
      final args = EditRecipeEntryArgs(entry.id);
      final form = await open(args);
      form
        ..setName('Brouillade')
        ..setKeep(true);
      await db.entriesDao.deleteEntry(entry.id);

      expect(await form.submit(), isFalse);

      expect(stateOf(args).errors, contains(RecipeFormError.deleted));
      expect(await db.select(db.products).get(), isEmpty);
      expect(await db.select(db.entries).get(), isEmpty);
      expect(await db.select(db.entryIngredients).get(), isEmpty);
    });

    test('a weight refused is taken again once the recipe changes', () async {
      final entry = await addScrambled();
      final args = EditRecipeEntryArgs(entry.id);
      final form = await open(args);
      form
        ..setEatenByWeight(true)
        ..setEatenGrams('0');
      expect(await form.submit(), isFalse);

      form.setParts(1);
      expect(
        stateOf(args).errors,
        isNot(contains(RecipeFormError.invalidEatenGrams)),
      );
    });

    test('an entry not made from a recipe does not open as one', () async {
      final id = await db.entriesDao.insertEntry(
        name: 'Skyr',
        amount: const DirectAmount(15),
        createdAt: DateTime(2026, 10, 1, 8),
      );
      final args = EditRecipeEntryArgs(id);
      final form = await open(args);
      expect(stateOf(args).errors, contains(RecipeFormError.deleted));

      form
        ..addFood(egg, 'fr')
        ..updateIngredient(0, (f) => f.copyWith(consumed: '200'));
      expect(await form.submit(), isFalse);
      expect((await db.entriesDao.getEntry(id))!.recipeParts, isNull);
    });
  });
}
