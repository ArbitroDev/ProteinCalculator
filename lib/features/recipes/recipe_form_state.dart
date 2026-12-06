import 'package:flutter/foundation.dart';
import 'package:protein_calculator/core/domain/entry_mode.dart';
import 'package:protein_calculator/core/domain/grams.dart';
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

/// Errors of the recipe screen.
enum RecipeFormError {
  nameRequired,
  nameTaken,
  noIngredient,
  invalidIngredient,

  /// A part, or the parts added to the day, has less than 0.1 g of protein,
  /// or more than the forms take.
  invalidProtein,

  /// The recipe edited was deleted meanwhile: nothing to save it in.
  deleted,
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
  );
}
