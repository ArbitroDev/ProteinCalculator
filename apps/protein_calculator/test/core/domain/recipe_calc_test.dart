import 'package:flutter_test/flutter_test.dart';
import 'package:food_data/quantity_unit.dart';
import 'package:protein_calculator/core/domain/protein_amount.dart';
import 'package:protein_calculator/core/domain/recipe_calc.dart';

void main() {
  const chicken = IngredientValues.perQuantity(
    consumedGrams: 500,
    proteinPerReference: 23.4,
    referenceGrams: 100,
  );
  const pasta = IngredientValues.perQuantity(
    consumedGrams: 160,
    proteinPerReference: 13,
    referenceGrams: 100,
  );

  test('adds the ingredients and cuts the recipe in parts', () {
    final totals = computeRecipe(const [chicken, pasta], parts: 4);

    expect(totals.protein, closeTo(137.8, 1e-9));
    expect(totals.weight, 660);
    expect(totals.partProtein, closeTo(34.45, 1e-9));
    expect(totals.partGrams, 165);
  });

  test('the cooked weight replaces the sum of the ingredients', () {
    expect(
      computeRecipe(const [chicken, pasta], parts: 2, cookedGrams: 800).weight,
      800,
    );
    // Emptied, or zero: back to the sum.
    expect(computeRecipe(const [chicken], parts: 1).weight, 500);
    expect(
      computeRecipe(const [chicken], parts: 1, cookedGrams: 0).weight,
      500,
    );
  });

  test('milliliters count as grams', () {
    const milk = IngredientValues.perQuantity(
      consumedGrams: 200,
      proteinPerReference: 3.4,
      referenceGrams: 100,
      unit: QuantityUnit.milliliters,
    );
    expect(computeRecipe(const [milk], parts: 1).weight, 200);
  });

  group('a recipe whose quantities are all in milliliters', () {
    const milk = IngredientValues.perQuantity(
      consumedGrams: 300,
      proteinPerReference: 3.4,
      referenceGrams: 100,
      unit: QuantityUnit.milliliters,
    );
    const water = IngredientValues.perQuantity(
      consumedGrams: 200,
      proteinPerReference: 0,
      referenceGrams: 100,
      unit: QuantityUnit.milliliters,
    );
    const whey = IngredientValues.direct(proteinGrams: 24);

    test('is a drink, counted in milliliters, parts included', () {
      final totals = computeRecipe(const [milk, water, whey], parts: 2);

      expect(totals.unit, QuantityUnit.milliliters);
      expect(
        recipeAmount(totals),
        const PerQuantityAmount(
          consumedGrams: 250,
          proteinPerReference: 17.1,
          referenceGrams: 250,
          unit: QuantityUnit.milliliters,
        ),
      );
      expect(
        recipeEntryAmount(totals, 2),
        const PerQuantityAmount(
          consumedGrams: 500,
          proteinPerReference: 17.1,
          referenceGrams: 250,
          unit: QuantityUnit.milliliters,
        ),
      );
      expect(
        recipeEntryAmountByWeight(totals, 100),
        const PerQuantityAmount(
          consumedGrams: 100,
          proteinPerReference: 17.1,
          referenceGrams: 250,
          unit: QuantityUnit.milliliters,
        ),
      );
    });

    test('is in grams with one ingredient in grams', () {
      expect(recipeUnit(const [milk, chicken]), QuantityUnit.grams);
      expect(
        recipeAmount(computeRecipe(const [milk, pasta], parts: 1)),
        isA<PerQuantityAmount>().having(
          (a) => a.unit,
          'unit',
          QuantityUnit.grams,
        ),
      );
    });

    test('takes no unit from proteins typed directly', () {
      expect(recipeUnit(const [whey]), QuantityUnit.grams);
      expect(recipeUnit(const [whey, milk]), QuantityUnit.milliliters);
      expect(recipeUnit(const []), QuantityUnit.grams);
    });
  });

  group('creatine doses eaten of a recipe', () {
    const chicken = IngredientValues.perQuantity(
      consumedGrams: 1000,
      proteinPerReference: 10,
      referenceGrams: 100,
    );
    final totals = computeRecipe(const [chicken], parts: 4);

    test('are those of the parts eaten', () {
      expect(recipeEntryCreatineDoses(totals, 1, parts: 3), 3);
      expect(recipeEntryCreatineDoses(totals, 0, parts: 3), 0);
    });

    test('follow the weight eaten, rounded', () {
      // A part weighs 250 g.
      expect(recipeEntryCreatineDoses(totals, 2, parts: 1, grams: 250), 2);
      expect(recipeEntryCreatineDoses(totals, 1, parts: 1, grams: 500), 2);
      expect(recipeEntryCreatineDoses(totals, 1, parts: 1, grams: 100), 0);
      expect(recipeEntryCreatineDoses(totals, 1, parts: 1, grams: 130), 1);
    });

    test('are at most 9', () {
      expect(recipeEntryCreatineDoses(totals, 5, parts: 2), 9);
      expect(recipeEntryCreatineDoses(totals, 9, parts: 1, grams: 9999), 9);
    });

    test('count in parts for a recipe whose protein is typed directly', () {
      const bar = IngredientValues.direct(proteinGrams: 20);
      expect(
        recipeEntryCreatineDoses(
          computeRecipe(const [bar], parts: 1),
          1,
          parts: 2,
          grams: 100,
        ),
        2,
      );
    });
  });

  test('a protein typed directly counts its units, without weight', () {
    const bar = IngredientValues.direct(proteinGrams: 14, count: 2);
    final totals = computeRecipe(const [bar], parts: 1);

    expect(totals.protein, 28);
    expect(totals.weight, 0);
    expect(recipeAmount(totals), const DirectAmount(28));
  });

  test('a recipe is saved as one part for its weight', () {
    final amount = recipeAmount(
      computeRecipe(const [chicken, pasta], parts: 2),
    );

    expect(
      amount,
      const PerQuantityAmount(
        consumedGrams: 330,
        proteinPerReference: 68.9,
        referenceGrams: 330,
      ),
    );
    expect(amount.proteinGrams, 68.9);
  });

  test('a part takes its protein directly when its weight is not one '
      'a form takes', () {
    const flour = IngredientValues.perQuantity(
      consumedGrams: 6000,
      proteinPerReference: 10,
      referenceGrams: 100,
    );
    const water = IngredientValues.perQuantity(
      consumedGrams: 4000,
      proteinPerReference: 0,
      referenceGrams: 100,
    );
    // 10 kg in one part.
    expect(
      recipeAmount(computeRecipe(const [flour, water], parts: 1)),
      const DirectAmount(600),
    );
    // More protein than weight, from a protein typed directly.
    const powder = IngredientValues.direct(proteinGrams: 30);
    const milk = IngredientValues.perQuantity(
      consumedGrams: 20,
      proteinPerReference: 3.4,
      referenceGrams: 100,
    );
    expect(
      recipeAmount(computeRecipe(const [powder, milk], parts: 1)),
      const DirectAmount(30.7),
    );
  });

  test('parts added to the day above 9999 g count their protein '
      'directly', () {
    const flour = IngredientValues.perQuantity(
      consumedGrams: 9000,
      proteinPerReference: 10,
      referenceGrams: 100,
    );
    final totals = computeRecipe(const [flour], parts: 2);
    expect(recipeEntryAmount(totals, 1), isA<PerQuantityAmount>());
    expect(recipeEntryAmount(totals, 3), const DirectAmount(1350));
  });

  test('a part needs from 0.1 g of protein', () {
    const water = IngredientValues.perQuantity(
      consumedGrams: 500,
      proteinPerReference: 0,
      referenceGrams: 100,
    );
    expect(
      isValidRecipeAmount(recipeAmount(computeRecipe(const [water], parts: 1))),
      isFalse,
    );
    expect(
      isValidRecipeAmount(
        recipeAmount(computeRecipe(const [chicken, pasta], parts: 2)),
      ),
      isTrue,
    );
  });

  test('parts stay between 1 and 20', () {
    expect(computeRecipe(const [chicken], parts: 0).parts, 1);
    expect(computeRecipe(const [chicken], parts: 50).parts, 20);
  });

  group('a weight eaten of a recipe', () {
    const chicken = IngredientValues.perQuantity(
      consumedGrams: 1000,
      proteinPerReference: 10,
      referenceGrams: 100,
    );
    final totals = computeRecipe(const [chicken], parts: 4);

    test('takes the protein of a part for that weight', () {
      expect(
        recipeEntryAmountByWeight(totals, 450),
        const PerQuantityAmount(
          consumedGrams: 450,
          proteinPerReference: 25,
          referenceGrams: 250,
        ),
      );
    });

    test('is refused when not a weight the forms take', () {
      expect(recipeEntryAmountByWeight(totals, 0), isNull);
      expect(recipeEntryAmountByWeight(totals, 10000), isNull);
      expect(recipeEntryAmountByWeight(totals, 12.5), isNull);
    });

    test('is refused for a recipe whose protein is typed directly', () {
      const bar = IngredientValues.direct(proteinGrams: 20);
      expect(
        recipeEntryAmountByWeight(computeRecipe(const [bar], parts: 1), 100),
        isNull,
      );
    });

    test('needs 0.1 g of protein', () {
      const water = IngredientValues.perQuantity(
        consumedGrams: 1000,
        proteinPerReference: 0.5,
        referenceGrams: 100,
      );
      expect(
        recipeEntryAmountByWeight(computeRecipe(const [water], parts: 1), 1),
        isNull,
      );
    });
  });
}
