import 'package:flutter/foundation.dart';
import 'package:food_data/grams.dart';
import 'package:food_data/quantity_unit.dart';
import 'package:protein_calculator/core/domain/entry_mode.dart';
import 'package:protein_calculator/core/domain/protein_amount.dart';
import 'package:protein_calculator/core/domain/recipe_calc.dart';
import 'package:protein_calculator/features/entry_form/entry_form_state.dart';

/// What the recipe screen edits.
sealed class RecipeFormArgs {
  const RecipeFormArgs();
}

/// A new recipe, or a copy of the recipe [copyOf]. [forDay], a recipe
/// added to the day: some of its parts make an entry, and it is saved only
/// if the user chooses to.
final class NewRecipeArgs extends RecipeFormArgs {
  const NewRecipeArgs({this.copyOf, this.forDay = false});

  final int? copyOf;
  final bool forDay;

  @override
  bool operator ==(Object other) =>
      other is NewRecipeArgs &&
      other.copyOf == copyOf &&
      other.forDay == forDay;

  @override
  int get hashCode => Object.hash(NewRecipeArgs, copyOf, forDay);
}

final class EditRecipeArgs extends RecipeFormArgs {
  const EditRecipeArgs(this.recipeId);

  final int recipeId;

  @override
  bool operator ==(Object other) =>
      other is EditRecipeArgs && other.recipeId == recipeId;

  @override
  int get hashCode => Object.hash(EditRecipeArgs, recipeId);
}

/// The entry [entryId], made from a recipe, edited as a recipe: saving it
/// changes the entry only, and saves a new recipe if the user chooses to.
final class EditRecipeEntryArgs extends RecipeFormArgs {
  const EditRecipeEntryArgs(this.entryId);

  final int entryId;

  @override
  bool operator ==(Object other) =>
      other is EditRecipeEntryArgs && other.entryId == entryId;

  @override
  int get hashCode => Object.hash(EditRecipeEntryArgs, entryId);
}

/// Errors of the recipe screen.
enum RecipeFormError {
  nameRequired,
  nameTaken,
  noIngredient,
  invalidIngredient,

  /// A part, or the parts added to the day, has less than 0.1 g of protein,
  /// or more than the forms take.
  invalidProtein,

  /// The recipe or the entry edited was deleted meanwhile: nothing to save
  /// it in.
  deleted,

  /// The weight eaten is not one the forms take, or gives less than 0.1 g
  /// of protein.
  invalidEatenGrams,

  /// The time of the entry is not past yet.
  futureTime,
}

/// An ingredient being edited: its values, typed like those of an entry in
/// [form], where it comes from, and how many units of a protein amount
/// typed directly it counts.
@immutable
class IngredientDraft {
  const IngredientDraft({
    required this.id,
    required this.form,
    required this.source,
    this.count = 1,
  });

  /// Identifies the ingredient while the recipe is edited, whatever its
  /// place in the list.
  final int id;
  final EntryFormState form;
  final IngredientSource source;

  /// Units of a protein amount typed directly: 2 bars of 14 g.
  final double count;

  /// Values of the ingredient, or null while they are not valid.
  IngredientValues? get values {
    if (form.mode == EntryMode.direct) {
      final protein = parseGrams(form.protein);
      return protein != null && protein > 0
          ? IngredientValues.direct(proteinGrams: protein, count: count)
          : null;
    }
    return switch (form.amount) {
      PerQuantityAmount(
        :final consumedGrams,
        :final proteinPerReference,
        :final referenceGrams,
        :final unit,
      )
          // As in the entry form, but an ingredient may have no protein,
          // as oil or sugar: it still weighs in the recipe.
          when consumedGrams > 0 &&
              referenceGrams > 0 &&
              proteinPerReference >= 0 &&
              proteinPerReference <= referenceGrams =>
        IngredientValues.perQuantity(
          consumedGrams: consumedGrams,
          proteinPerReference: proteinPerReference,
          referenceGrams: referenceGrams,
          unit: unit,
        ),
      _ => null,
    };
  }

  IngredientDraft copyWith({EntryFormState? form, double? count}) =>
      IngredientDraft(
        id: id,
        form: form ?? this.form,
        source: source,
        count: count ?? this.count,
      );
}

/// Values typed in the recipe screen.
@immutable
class RecipeFormState {
  const RecipeFormState({
    this.name = '',
    this.parts = 1,
    this.cookedGrams = '',
    this.ingredients = const [],
    this.expanded,
    this.errors = const {},
    this.revision = 0,
    this.eatenParts = 1,
    this.keep = false,
    this.nameTaken = false,
    this.eatenByWeight = false,
    this.eatenGrams = '',
    this.time,
    this.creatineDoses = 0,
  });

  final String name;

  /// Parts the recipe is cut in, from 1.
  final int parts;

  /// Weight of the dish once cooked, as typed; empty to take the sum of the
  /// ingredients.
  final String cookedGrams;
  final List<IngredientDraft> ingredients;

  /// Index of the ingredient unfolded, one at most.
  final int? expanded;
  final Set<RecipeFormError> errors;

  /// Increases when values are replaced as a whole, so the text fields
  /// reload them.
  final int revision;

  /// Parts added to the day, for a recipe added to the day.
  final int eatenParts;

  /// Whether a recipe added to the day is also saved among the recipes.
  /// Off while the [name] is [nameTaken].
  final bool keep;

  /// Whether the name of a recipe added to the day is the name of a
  /// product: it cannot then be saved, a recipe needing a name of its own.
  final bool nameTaken;

  /// Whether the user tells the weight eaten, [eatenGrams], rather than the
  /// [eatenParts]. Only for a recipe with a weight, see [eatenWeighed].
  final bool eatenByWeight;

  /// Weight eaten, as typed.
  final String eatenGrams;

  /// Time of the entry edited; null for a recipe added now.
  final DateTime? time;

  /// Creatine doses in one part, from 0 to `maxCreatineDoses`.
  final int creatineDoses;

  /// Whether the parts of the recipe of [totals] can be weighed: its
  /// protein is not typed directly.
  static bool weighable(RecipeTotals totals) =>
      recipeAmount(totals) is PerQuantityAmount;

  /// Whether what was eaten is the weight typed: counted in parts when the
  /// recipe of [totals] cannot be weighed.
  bool eatenWeighed(RecipeTotals totals) => eatenByWeight && weighable(totals);

  /// Amount eaten of the recipe of [totals], for a recipe added to the day
  /// or an entry; null for a weight that cannot be taken.
  ProteinAmount? eatenAmount(RecipeTotals totals) => eatenWeighed(totals)
      ? recipeEntryAmountByWeight(totals, parseGrams(eatenGrams) ?? 0)
      : recipeEntryAmount(totals, eatenParts);

  /// Creatine doses of what was eaten of the recipe of [totals], see
  /// [recipeEntryCreatineDoses].
  int eatenCreatineDoses(RecipeTotals totals) => recipeEntryCreatineDoses(
    totals,
    creatineDoses,
    parts: eatenParts,
    grams: eatenWeighed(totals) ? parseGrams(eatenGrams) : null,
  );

  /// Unit of the recipe, from its valid ingredients, see [recipeUnit].
  QuantityUnit get unit =>
      recipeUnit(ingredients.map((i) => i.values).nonNulls);

  /// Totals of the valid ingredients, or null without any.
  RecipeTotals? get totals {
    final values = ingredients.map((i) => i.values).nonNulls.toList();
    if (values.isEmpty) return null;
    return computeRecipe(
      values,
      parts: parts,
      cookedGrams: parseGrams(cookedGrams),
    );
  }

  /// Sum of the quantities of the valid ingredients.
  double get ingredientsWeight => ingredients
      .map((i) => i.values?.weight ?? 0)
      .fold(0, (sum, weight) => sum + weight);

  RecipeFormState copyWith({
    String? name,
    int? parts,
    String? cookedGrams,
    List<IngredientDraft>? ingredients,
    int? expanded,
    bool collapse = false,
    Set<RecipeFormError>? errors,
    int? revision,
    int? eatenParts,
    bool? keep,
    bool? nameTaken,
    bool? eatenByWeight,
    String? eatenGrams,
    DateTime? time,
    int? creatineDoses,
  }) => RecipeFormState(
    name: name ?? this.name,
    parts: parts ?? this.parts,
    cookedGrams: cookedGrams ?? this.cookedGrams,
    ingredients: ingredients ?? this.ingredients,
    expanded: collapse ? null : expanded ?? this.expanded,
    errors: errors ?? this.errors,
    revision: revision ?? this.revision,
    eatenParts: eatenParts ?? this.eatenParts,
    keep: keep ?? this.keep,
    nameTaken: nameTaken ?? this.nameTaken,
    eatenByWeight: eatenByWeight ?? this.eatenByWeight,
    eatenGrams: eatenGrams ?? this.eatenGrams,
    time: time ?? this.time,
    creatineDoses: creatineDoses ?? this.creatineDoses,
  );
}
