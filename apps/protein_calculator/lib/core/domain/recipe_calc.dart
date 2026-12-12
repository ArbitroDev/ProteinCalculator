import 'package:collection/collection.dart';
import 'package:food_data/grams.dart';
import 'package:food_data/quantity_unit.dart';
import 'package:protein_calculator/core/domain/creatine.dart';
import 'package:protein_calculator/core/domain/entry_mode.dart';
import 'package:protein_calculator/core/domain/portions.dart';
import 'package:protein_calculator/core/domain/protein_amount.dart';
import 'package:protein_calculator/core/domain/protein_calc.dart';

/// Where an ingredient of a recipe comes from. Its values are a copy: a
/// later change of the product never changes the recipe.
enum IngredientSource {
  /// A common food of the Ciqual table.
  food,

  /// A saved product.
  product,

  /// A food typed for the recipe only.
  free,
}

/// Quantities of an ingredient: like an entry, a protein amount typed
/// directly, [count] times (a bar of 14 g, twice), or a quantity of a food
/// of known protein content.
class IngredientValues {
  const IngredientValues.direct({required this.proteinGrams, this.count = 1})
    : mode = EntryMode.direct,
      consumedGrams = null,
      proteinPerReference = null,
      referenceGrams = null,
      unit = QuantityUnit.grams;

  const IngredientValues.perQuantity({
    required double this.consumedGrams,
    required double this.proteinPerReference,
    required double this.referenceGrams,
    this.unit = QuantityUnit.grams,
  }) : mode = EntryMode.perQuantity,
       proteinGrams = null,
       count = 1;

  final EntryMode mode;

  /// Protein of one unit, typed directly.
  final double? proteinGrams;
  final double count;
  final double? consumedGrams;
  final double? proteinPerReference;
  final double? referenceGrams;
  final QuantityUnit unit;

  /// Protein grams of the ingredient.
  double get protein => switch (mode) {
    EntryMode.direct => proteinGrams! * count,
    EntryMode.perQuantity => computeProtein(
      consumedGrams: consumedGrams!,
      proteinPerReference: proteinPerReference!,
      referenceGrams: referenceGrams!,
    ),
  };

  /// Weight of the ingredient in the recipe: its quantity, milliliters
  /// counting as grams; none when its protein is typed directly.
  double get weight => mode == EntryMode.perQuantity ? consumedGrams! : 0;
}

/// Protein and weight of a whole recipe, and of one of its [parts]. Its
/// weight is in [unit]: milliliters for a drink, see [recipeUnit].
typedef RecipeTotals = ({
  double protein,
  double weight,
  int parts,
  double partProtein,
  double partGrams,
  QuantityUnit unit,
});

/// Unit of a recipe made of [ingredients]: milliliters when all those of
/// them with a quantity are in milliliters, as a shake of milk and water;
/// grams otherwise. Those typed directly weigh nothing and change nothing.
QuantityUnit recipeUnit(Iterable<IngredientValues> ingredients) {
  final units = ingredients
      .where((i) => i.mode == EntryMode.perQuantity)
      .map((i) => i.unit);
  return units.isNotEmpty && units.every((u) => u == QuantityUnit.milliliters)
      ? QuantityUnit.milliliters
      : QuantityUnit.grams;
}

/// Totals of a recipe made of [ingredients], cut in [parts], from 1 to
/// [maxPortions]. Its weight is [cookedGrams], weighed once cooked, or else
/// the sum of the quantities of its ingredients, in the [recipeUnit].
RecipeTotals computeRecipe(
  List<IngredientValues> ingredients, {
  required int parts,
  double? cookedGrams,
}) {
  final cut = parts.clamp(1, maxPortions);
  final protein = ingredients.map((i) => i.protein).sum;
  final weight = cookedGrams != null && cookedGrams > 0
      ? cookedGrams
      : ingredients.map((i) => i.weight).sum;
  return (
    protein: protein,
    weight: weight,
    parts: cut,
    partProtein: protein / cut,
    partGrams: weight / cut,
    unit: recipeUnit(ingredients),
  );
}

/// The amount a recipe is saved with, as a product: the protein of one
/// part for the weight of one part, which is also its portion, so the
/// entries can take another weight; in milliliters for a drink. Rounded like the values typed in the
/// forms: a whole number of grams, protein with one decimal. Its protein
/// directly when that weight is not one a form takes: none, above
/// [maxFoodGrams], or below the protein, which ingredients typed directly
/// add without weight.
ProteinAmount recipeAmount(RecipeTotals totals) {
  final protein = _oneDecimal(totals.partProtein);
  final grams = totals.partGrams.round().toDouble();
  if (!isValidFoodGrams(grams) || protein > grams) return DirectAmount(protein);
  return PerQuantityAmount(
    consumedGrams: grams,
    proteinPerReference: protein,
    referenceGrams: grams,
    unit: totals.unit,
  );
}

/// Amount of an entry of [parts] parts of the recipe of [totals], counted
/// like an entry from the recipe saved: in parts of [recipeAmount]. Its
/// protein directly when the parts weigh more than [maxFoodGrams].
ProteinAmount recipeEntryAmount(RecipeTotals totals, int parts) =>
    switch (recipeAmount(totals)) {
      DirectAmount(:final proteinGrams) => DirectAmount(
        _oneDecimal(proteinGrams * parts),
      ),
      PerQuantityAmount(:final consumedGrams, :final proteinPerReference)
          when consumedGrams * parts > maxFoodGrams =>
        DirectAmount(_oneDecimal(proteinPerReference * parts)),
      PerQuantityAmount(
        :final consumedGrams,
        :final proteinPerReference,
        :final referenceGrams,
        :final unit,
      ) =>
        PerQuantityAmount(
          consumedGrams: consumedGrams * parts,
          proteinPerReference: proteinPerReference,
          referenceGrams: referenceGrams,
          unit: unit,
        ),
    };

/// Amount of an entry of [grams] of the recipe of [totals], weighed rather
/// than counted in parts: the protein of [recipeAmount] for that weight.
/// Null when the recipe has no weight to take it from, its protein being
/// typed directly, when [grams] is not a weight the forms take, or when it
/// gives less than 0.1 g of protein.
ProteinAmount? recipeEntryAmountByWeight(RecipeTotals totals, double grams) {
  final recipe = recipeAmount(totals);
  if (recipe is! PerQuantityAmount || !isValidFoodGrams(grams)) return null;
  final amount = PerQuantityAmount(
    consumedGrams: grams,
    proteinPerReference: recipe.proteinPerReference,
    referenceGrams: recipe.referenceGrams,
    unit: recipe.unit,
  );
  return amount.proteinGrams < 0.1 ? null : amount;
}

/// Creatine doses of an entry of the recipe of [totals], whose parts hold
/// [doses] each: those of the [parts] eaten, or, when [grams] of it were
/// eaten, those of that weight, rounded, in proportion to the weight of one
/// part of [recipeAmount]. At most [maxCreatineDoses].
int recipeEntryCreatineDoses(
  RecipeTotals totals,
  int doses, {
  required int parts,
  double? grams,
}) {
  if (doses == 0) return 0;
  final eaten = switch ((grams, recipeAmount(totals))) {
    (final grams?, PerQuantityAmount(:final referenceGrams)) =>
      (doses * grams / referenceGrams).round(),
    _ => doses * parts,
  };
  return eaten.clamp(0, maxCreatineDoses);
}

/// Whether [amount], of a recipe or of the parts of it added to the day,
/// has a protein the forms and the backups accept: from 0.1 to
/// [maxProteinGrams], per part or for the parts added.
bool isValidRecipeAmount(ProteinAmount amount) => switch (amount) {
  DirectAmount(:final proteinGrams) => isValidProteinGrams(proteinGrams),
  PerQuantityAmount(:final proteinPerReference) => isValidProteinGrams(
    proteinPerReference,
  ),
};

double _oneDecimal(double value) => (value * 10).round() / 10;
