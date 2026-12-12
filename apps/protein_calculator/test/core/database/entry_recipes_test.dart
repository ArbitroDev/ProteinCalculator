import 'package:drift/drift.dart' show Value;
import 'package:flutter_test/flutter_test.dart';
import 'package:food_data/quantity_unit.dart';
import 'package:protein_calculator/core/database/app_database.dart';
import 'package:protein_calculator/core/database/entries_dao.dart';
import 'package:protein_calculator/core/database/protein_amounts.dart';
import 'package:protein_calculator/core/database/recipes_dao.dart';
import 'package:protein_calculator/core/domain/daily_routine.dart';
import 'package:protein_calculator/core/domain/entry_mode.dart';
import 'package:protein_calculator/core/domain/protein_amount.dart';
import 'package:protein_calculator/core/domain/recipe_calc.dart';
import 'package:protein_calculator/core/watch/watch_addition.dart';

import 'test_database.dart';

RecipeIngredientsCompanion ingredient(String name, double consumed) =>
    RecipeIngredientsCompanion.insert(
      recipeId: 0,
      position: 0,
      source: IngredientSource.free,
      name: name,
      mode: EntryMode.perQuantity,
      consumedGrams: Value(consumed),
      proteinPerReference: const Value(10),
      referenceGrams: const Value(100),
    );

/// One part of the gratin: 250 g, 25 g of protein.
const gratinPart = PerQuantityAmount(
  consumedGrams: 250,
  proteinPerReference: 25,
  referenceGrams: 250,
);

void main() {
  late AppDatabase db;
  late EntriesDao dao;

  setUp(() {
    db = openTestDatabase();
    dao = db.entriesDao;
  });

  /// The gratin, in 4 parts of 250 g, 25 g of protein each.
  Future<Product> saveGratin() async {
    final id = await db.recipesDao.saveRecipe(
      name: 'Gratin',
      parts: 4,
      amount: gratinPart,
      ingredients: [ingredient('Poulet', 500), ingredient('Pâtes', 500)],
      now: DateTime(2026, 10, 1),
    );
    return (await db.productsDao.getProduct(id!))!;
  }

  Future<Entry> addGratin(int parts) async {
    final gratin = await saveGratin();
    final amount = recipeEntryAmount(
      computeRecipe([
        for (final row in await db.recipesDao.getIngredients(gratin.id))
          row.values,
      ], parts: 4),
      parts,
    );
    final id = await dao.insertEntry(
      name: 'Gratin',
      amount: amount,
      createdAt: DateTime(2026, 10, 2, 12),
      recipe: await db.recipesDao.entryRecipeOf(gratin, amount),
    );
    return (await dao.getEntry(id))!;
  }

  group('entryRecipeOf', () {
    test('finds the parts of an amount counted in parts', () async {
      final gratin = await saveGratin();
      final recipe = await db.recipesDao.entryRecipeOf(
        gratin,
        const PerQuantityAmount(
          consumedGrams: 500,
          proteinPerReference: 25,
          referenceGrams: 250,
        ),
      );
      expect(recipe!.eatenParts, 2);
      expect(recipe.parts, 4);
      expect(recipe.ingredients.map((i) => i.name.value), ['Poulet', 'Pâtes']);
    });

    test('takes another weight of the recipe as a weight eaten', () async {
      final gratin = await saveGratin();
      final recipe = await db.recipesDao.entryRecipeOf(
        gratin,
        const PerQuantityAmount(
          consumedGrams: 450,
          proteinPerReference: 25,
          referenceGrams: 250,
        ),
      );
      expect(recipe, isNotNull);
      expect(recipe!.eatenParts, isNull);
    });

    test('is null for another unit', () async {
      final gratin = await saveGratin();
      expect(
        await db.recipesDao.entryRecipeOf(
          gratin,
          const PerQuantityAmount(
            consumedGrams: 450,
            proteinPerReference: 25,
            referenceGrams: 250,
            unit: QuantityUnit.milliliters,
          ),
        ),
        isNull,
      );
    });

    test('is null for an amount that is not of the recipe', () async {
      final gratin = await saveGratin();
      expect(
        await db.recipesDao.entryRecipeOf(
          gratin,
          const PerQuantityAmount(
            consumedGrams: 250,
            proteinPerReference: 30,
            referenceGrams: 250,
          ),
        ),
        isNull,
      );
    });

    test('counts in parts a recipe whose protein is typed directly', () async {
      final id = await db.recipesDao.saveRecipe(
        name: 'Barres',
        parts: 2,
        amount: const DirectAmount(10),
        ingredients: [
          RecipeIngredientsCompanion.insert(
            recipeId: 0,
            position: 0,
            source: IngredientSource.free,
            name: 'Barre',
            mode: EntryMode.direct,
            proteinGrams: const Value(20),
          ),
        ],
        now: DateTime(2026, 10, 1),
      );
      final bars = (await db.productsDao.getProduct(id!))!;
      final recipe = await db.recipesDao.entryRecipeOf(
        bars,
        const DirectAmount(20),
      );
      expect(recipe!.eatenParts, 2);
    });
  });

  test('an entry keeps a copy of its recipe and its ingredients', () async {
    final entry = await addGratin(2);
    expect(entry.recipeParts, 4);
    expect(entry.recipeEatenParts, 2);
    final rows = await dao.getEntryIngredients(entry.id);
    expect(rows.map((i) => i.name), ['Poulet', 'Pâtes']);
    expect(rows.map((i) => i.position), [0, 1]);
  });

  test('changing or deleting the recipe keeps the copy of the entry', () async {
    final entry = await addGratin(1);
    final gratin = (await db.productsDao.findByName('Gratin'))!;
    await db.recipesDao.saveRecipe(
      id: gratin.id,
      name: 'Gratin',
      parts: 2,
      amount: gratinPart,
      ingredients: [ingredient('Tofu', 300)],
      now: DateTime(2026, 10, 3),
    );
    expect((await dao.getEntryIngredients(entry.id)).map((i) => i.name), [
      'Poulet',
      'Pâtes',
    ]);
    await db.productsDao.deleteProduct(gratin.id);
    expect(await dao.getEntryIngredients(entry.id), hasLength(2));
    expect((await dao.getEntry(entry.id))!.recipeParts, 4);
  });

  group('updateEntry', () {
    test('keeps the copy of the recipe by default', () async {
      final entry = await addGratin(2);
      expect(
        await dao.updateEntry(entry.copyWith(name: const Value('G'))),
        isTrue,
      );
      final saved = (await dao.getEntry(entry.id))!;
      expect(saved.recipeParts, 4);
      expect(await dao.getEntryIngredients(entry.id), hasLength(2));
    });

    test('replaces the copy of the recipe', () async {
      final entry = await addGratin(2);
      await dao.updateEntry(
        entry,
        recipe: ReplaceRecipe(
          EntryRecipe(
            parts: 3,
            cookedGrams: 900,
            ingredients: [entryIngredientFrom(ingredient('Tofu', 300))],
          ),
        ),
      );
      final saved = (await dao.getEntry(entry.id))!;
      expect(saved.recipeParts, 3);
      expect(saved.recipeCookedGrams, 900);
      expect(saved.recipeEatenParts, isNull);
      final rows = await dao.getEntryIngredients(entry.id);
      expect(rows.map((i) => (i.name, i.position)), [('Tofu', 0)]);
    });

    test('clears the copy of the recipe', () async {
      final entry = await addGratin(2);
      await dao.updateEntry(entry, recipe: const ClearRecipe());
      final saved = (await dao.getEntry(entry.id))!;
      expect(saved.recipeParts, isNull);
      expect(saved.recipeEatenParts, isNull);
      expect(await dao.getEntryIngredients(entry.id), isEmpty);
    });

    test('saves nothing for an entry deleted meanwhile', () async {
      final entry = await addGratin(2);
      await dao.deleteEntry(entry.id);
      final saved = await dao.updateEntry(
        entry,
        recipe: ReplaceRecipe(
          EntryRecipe(
            parts: 1,
            ingredients: [entryIngredientFrom(ingredient('Tofu', 300))],
          ),
        ),
      );
      expect(saved, isFalse);
      expect(await dao.getEntry(entry.id), isNull);
      expect(await db.select(db.entryIngredients).get(), isEmpty);
    });
  });

  test('undoing the deletion of an entry puts back its ingredients', () async {
    final entry = await addGratin(2);
    final (deleted, ingredients) = (await dao.deleteEntry(entry.id))!;
    expect(await db.select(db.entryIngredients).get(), isEmpty);

    await dao.restoreEntry(deleted, ingredients);
    expect(await dao.getEntry(entry.id), entry);
    expect((await dao.getEntryIngredients(entry.id)).map((i) => i.name), [
      'Poulet',
      'Pâtes',
    ]);
  });

  test(
    'a portion of a recipe is one part of it, with its ingredients',
    () async {
      final gratin = await saveGratin();
      final id = await dao.addPortion(gratin, createdAt: DateTime(2026, 10, 2));
      final entry = (await dao.getEntry(id))!;
      expect(entry.amount, gratinPart);
      expect(entry.recipeEatenParts, 1);
      expect(await dao.getEntryIngredients(id), hasLength(2));
    },
  );

  test('a portion of a recipe with creatine takes the doses of one part, '
      'and the entry the doses of a part of its recipe', () async {
    final id = await db.recipesDao.saveRecipe(
      name: 'Shake',
      parts: 2,
      amount: gratinPart,
      creatineDoses: 1,
      ingredients: [ingredient('Lait', 500)],
      now: DateTime(2026, 10, 1),
    );
    final shake = (await db.productsDao.getProduct(id!))!;
    expect(shake.creatineDoses, 1);

    final entryId = await dao.addPortion(
      shake,
      createdAt: DateTime(2026, 10, 2),
    );
    final entry = (await dao.getEntry(entryId))!;
    expect(entry.creatineDoses, 1);
    expect(entry.creatineDoseGrams, isNotNull);
    expect(entry.recipeCreatineDoses, 1);
  });

  test('the copy of a recipe keeps, replaces or clears its creatine', () async {
    final gratin = await addGratin(1);
    expect(gratin.recipeCreatineDoses, 0);
    final recipe = EntryRecipe(
      parts: 4,
      eatenParts: 2,
      creatineDoses: 2,
      ingredients: [entryIngredientFrom(ingredient('Poulet', 500))],
    );
    await dao.updateEntry(
      gratin.copyWith(creatineDoses: 4),
      recipe: ReplaceRecipe(recipe),
    );
    expect((await dao.getEntry(gratin.id))!.recipeCreatineDoses, 2);
    await dao.updateEntry((await dao.getEntry(gratin.id))!);
    expect((await dao.getEntry(gratin.id))!.recipeCreatineDoses, 2);
    await dao.updateEntry(
      (await dao.getEntry(gratin.id))!,
      recipe: const ClearRecipe(),
    );
    expect((await dao.getEntry(gratin.id))!.recipeCreatineDoses, 0);
  });

  test('a recipe added every day keeps its ingredients', () async {
    final gratin = await saveGratin();
    await db.productsDao.setRoutine(
      gratin.id,
      DailyRoutine.autoAdd,
      minutes: 12 * 60,
      now: DateTime(2026, 10, 1, 8),
    );
    await dao.addRoutineEntries(DateTime(2026, 10, 2, 13));
    final entries = await db.select(db.entries).get();
    expect(entries, hasLength(2));
    for (final entry in entries) {
      expect(entry.recipeEatenParts, 1);
      expect(await dao.getEntryIngredients(entry.id), hasLength(2));
    }
  });

  test('a recipe added on the watch keeps its ingredients', () async {
    final gratin = await saveGratin();
    await db.watchDao.add(
      WatchAddition(
        id: 'a1',
        productId: gratin.id,
        name: 'Gratin',
        protein: 25,
        addedAt: DateTime(2026, 10, 2, 12),
      ),
      DateTime(2026, 10, 2, 13),
    );
    final entry = await db.select(db.entries).getSingle();
    expect(entry.recipeParts, 4);
    expect(await dao.getEntryIngredients(entry.id), hasLength(2));
  });
}
