import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:protein_calculator/core/database/app_database.dart';
import 'package:protein_calculator/core/database/protein_amounts.dart';
import 'package:protein_calculator/core/domain/entry_mode.dart';
import 'package:protein_calculator/core/domain/product_kind.dart';
import 'package:protein_calculator/core/domain/protein_amount.dart';
import 'package:protein_calculator/core/domain/recipe_calc.dart';
import 'package:protein_calculator/core/foods/common_foods.dart';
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

  setUp(() {
    db = openTestDatabase();
    container = ProviderContainer(
      overrides: [
        databaseProvider.overrideWithValue(db),
        clockProvider.overrideWithValue(() => DateTime(2026, 10, 1, 9)),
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
}
