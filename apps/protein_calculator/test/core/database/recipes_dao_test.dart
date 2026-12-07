import 'dart:convert';

import 'package:drift/drift.dart' show Value;
import 'package:flutter_test/flutter_test.dart';
import 'package:protein_calculator/core/backup.dart';
import 'package:protein_calculator/core/database/app_database.dart';
import 'package:protein_calculator/core/database/products_dao.dart';
import 'package:protein_calculator/core/domain/entry_mode.dart';
import 'package:protein_calculator/core/domain/product_kind.dart';
import 'package:protein_calculator/core/domain/protein_amount.dart';
import 'package:protein_calculator/core/domain/recipe_calc.dart';

import '../../helpers.dart';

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

void main() {
  late AppDatabase db;

  setUp(() {
    db = openTestDatabase();
    addTearDown(db.close);
  });

  Future<int?> saveGratin({int? id, String name = 'Gratin', int parts = 4}) =>
      db.recipesDao.saveRecipe(
        id: id,
        name: name,
        parts: parts,
        amount: const PerQuantityAmount(
          consumedGrams: 250,
          proteinPerReference: 25,
          referenceGrams: 250,
        ),
        ingredients: [ingredient('Poulet', 500), ingredient('Pâtes', 500)],
        now: DateTime(2026, 10, 1),
      );

  test('saves a recipe as a product with its ingredients', () async {
    final id = (await saveGratin())!;

    final recipe = (await db.productsDao.getProduct(id))!;
    expect(recipe.kind, ProductKind.recipe);
    expect(recipe.recipeParts, 4);
    expect(recipe.creatineDoses, 0);
    final ingredients = await db.recipesDao.getIngredients(id);
    expect(ingredients.map((i) => i.name), ['Poulet', 'Pâtes']);
    expect(ingredients.map((i) => i.position), [0, 1]);
  });

  test('saving again replaces the ingredients', () async {
    final id = (await saveGratin())!;
    await db.recipesDao.saveRecipe(
      id: id,
      name: 'Gratin',
      parts: 2,
      amount: const DirectAmount(30),
      ingredients: [ingredient('Thon', 200)],
      now: DateTime(2026, 10, 2),
    );

    expect((await db.productsDao.getProduct(id))!.recipeParts, 2);
    final ingredients = await db.recipesDao.getIngredients(id);
    expect(ingredients.single.name, 'Thon');
  });

  test('a recipe cannot take the name of a product', () async {
    await db.productsDao.insertProduct(
      name: 'Gratin',
      amount: const DirectAmount(20),
      createdAt: DateTime(2026, 9, 1),
    );

    expect(saveGratin, throwsA(isA<DuplicateProductNameException>()));
  });

  test('deleting then restoring a recipe keeps its ingredients', () async {
    final id = (await saveGratin())!;

    final (deleted, ingredients) = (await db.productsDao.deleteProduct(id))!;
    expect(ingredients.map((i) => i.name), ['Poulet', 'Pâtes']);
    expect(await db.recipesDao.getIngredients(id), isEmpty);

    await db.productsDao.restoreProduct(deleted, ingredients: ingredients);
    expect((await db.recipesDao.getIngredients(id)).map((i) => i.name), [
      'Poulet',
      'Pâtes',
    ]);
  });

  test('saving a recipe deleted meanwhile saves nothing', () async {
    final id = (await saveGratin())!;
    await db.productsDao.deleteProduct(id);

    expect(await saveGratin(id: id), isNull);
    expect(await db.productsDao.getProduct(id), isNull);
    expect(await db.recipesDao.getIngredients(id), isEmpty);
  });

  test('saving a recipe never turns a product into a recipe', () async {
    final id = await db.productsDao.insertProduct(
      name: 'Skyr',
      amount: const DirectAmount(20),
      createdAt: DateTime(2026, 9, 1),
    );

    expect(await saveGratin(id: id), isNull);
    expect((await db.productsDao.getProduct(id))!.kind, ProductKind.product);
    expect(await db.recipesDao.getIngredients(id), isEmpty);
  });

  group('backup', () {
    test('keeps the recipes and their ingredients', () async {
      final id = (await saveGratin())!;
      final target = openTestDatabase();
      addTearDown(target.close);

      await restoreBackup(
        target,
        parseBackup(await exportBackup(db, DateTime(2026, 10, 1))),
      );

      final recipe = (await target.productsDao.getProduct(id))!;
      expect(recipe.kind, ProductKind.recipe);
      expect(recipe.recipeParts, 4);
      expect((await target.recipesDao.getIngredients(id)).map((i) => i.name), [
        'Poulet',
        'Pâtes',
      ]);
    });

    test('a backup of version 9 restores products only', () async {
      await db.productsDao.insertProduct(
        name: 'Skyr',
        amount: const DirectAmount(15),
        createdAt: DateTime(2026, 9, 1),
      );
      final json = jsonDecode(
        await exportBackup(db, DateTime(2026, 10, 1)),
      ) as Map<String, dynamic>;
      json['version'] = 9;
      for (final p in (json['products'] as List).cast<Map<String, dynamic>>()) {
        p
          ..remove('kind')
          ..remove('recipeParts')
          ..remove('recipeCookedGrams');
      }

      final backup = parseBackup(jsonEncode(json));

      expect(backup.products.single.kind.value, ProductKind.product);
      expect(backup.ingredients, isEmpty);
    });

    Future<Map<String, dynamic>> exported() async =>
        jsonDecode(await exportBackup(db, DateTime(2026, 10, 1)))
            as Map<String, dynamic>;

    Map<String, dynamic> productIn(Map<String, dynamic> json) =>
        (json['products'] as List).cast<Map<String, dynamic>>().single;

    test('keeps an ingredient without protein', () async {
      await db.recipesDao.saveRecipe(
        name: 'Vinaigrette',
        parts: 1,
        amount: const DirectAmount(1),
        ingredients: [
          ingredient('Moutarde', 10),
          ingredient('Huile', 30).copyWith(proteinPerReference: const Value(0)),
        ],
        now: DateTime(2026, 10, 1),
      );

      final backup = parseBackup(jsonEncode(await exported()));

      expect(backup.ingredients.last.proteinPerReference.value, 0);
    });

    test('refuses ingredients of a product', () async {
      await saveGratin();
      final json = await exported();
      productIn(json)['kind'] = ProductKind.product.name;
      productIn(json)['recipeParts'] = null;

      expect(
        () => parseBackup(jsonEncode(json)),
        throwsA(isA<InvalidBackupException>()),
      );
    });

    test('refuses a recipe without ingredients', () async {
      await saveGratin();
      final json = await exported();
      productIn(json)['ingredients'] = <Object>[];

      expect(
        () => parseBackup(jsonEncode(json)),
        throwsA(isA<InvalidBackupException>()),
      );
    });

    test('refuses ingredients at the same position', () async {
      await saveGratin();
      final json = await exported();
      for (final i
          in (productIn(json)['ingredients'] as List)
              .cast<Map<String, dynamic>>()) {
        i['position'] = 0;
      }

      expect(
        () => parseBackup(jsonEncode(json)),
        throwsA(isA<InvalidBackupException>()),
      );
    });

    test('refuses a recipe of 30 parts', () async {
      await saveGratin();
      final json = jsonDecode(
        await exportBackup(db, DateTime(2026, 10, 1)),
      ) as Map<String, dynamic>;
      (json['products'] as List)
              .cast<Map<String, dynamic>>()
              .single['recipeParts'] =
          30;

      expect(
        () => parseBackup(jsonEncode(json)),
        throwsA(isA<InvalidBackupException>()),
      );
    });
  });
}
