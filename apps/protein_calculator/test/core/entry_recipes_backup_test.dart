import 'dart:convert';

import 'package:drift/drift.dart' hide isNull;
import 'package:flutter_test/flutter_test.dart';
import 'package:protein_calculator/core/backup.dart';
import 'package:protein_calculator/core/database/app_database.dart';
import 'package:protein_calculator/core/database/entries_dao.dart';
import 'package:protein_calculator/core/database/recipes_dao.dart';
import 'package:protein_calculator/core/domain/entry_mode.dart';
import 'package:protein_calculator/core/domain/protein_amount.dart';
import 'package:protein_calculator/core/domain/recipe_calc.dart';

import 'database/test_database.dart';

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

List<Map<String, dynamic>> entries(Map<String, dynamic> json) =>
    (json['entries'] as List).cast<Map<String, dynamic>>();

void main() {
  late AppDatabase source;

  setUp(() async {
    source = openTestDatabase();
    // Two parts of a gratin of 4, and 450 g of it.
    await source.entriesDao.insertEntry(
      name: 'Gratin',
      amount: const PerQuantityAmount(
        consumedGrams: 500,
        proteinPerReference: 25,
        referenceGrams: 250,
      ),
      createdAt: DateTime(2026, 10, 1, 12),
      portionGrams: 250,
      recipe: EntryRecipe(
        parts: 4,
        cookedGrams: 1000,
        eatenParts: 2,
        creatineDoses: 1,
        ingredients: [
          entryIngredientFrom(ingredient('Poulet', 500)),
          entryIngredientFrom(ingredient('Pâtes', 500)),
        ],
      ),
    );
    await source.entriesDao.insertEntry(
      name: 'Gratin',
      amount: const PerQuantityAmount(
        consumedGrams: 450,
        proteinPerReference: 25,
        referenceGrams: 250,
      ),
      createdAt: DateTime(2026, 10, 1, 19),
      recipe: EntryRecipe(
        parts: 4,
        ingredients: [entryIngredientFrom(ingredient('Poulet', 1000))],
      ),
    );
  });

  Future<Map<String, dynamic>> exported() async =>
      jsonDecode(await exportBackup(source, DateTime(2026, 10, 2)))
          as Map<String, dynamic>;

  test('entries made from a recipe keep it through a backup', () async {
    final target = openTestDatabase();
    await restoreBackup(target, parseBackup(jsonEncode(await exported())));

    final restored = await (target.select(
      target.entries,
    )..orderBy([(e) => OrderingTerm.asc(e.createdAt)])).get();
    expect(restored.map((e) => e.recipeParts), [4, 4]);
    expect(restored.map((e) => e.recipeCookedGrams), [1000, null]);
    expect(restored.map((e) => e.recipeEatenParts), [2, null]);
    expect(restored.map((e) => e.recipeCreatineDoses), [1, 0]);
    final first = await target.entriesDao.getEntryIngredients(restored[0].id);
    expect(first.map((i) => (i.name, i.position)), [
      ('Poulet', 0),
      ('Pâtes', 1),
    ]);
    expect(
      await target.entriesDao.getEntryIngredients(restored[1].id),
      hasLength(1),
    );
  });

  test('restoring replaces the ingredients of the entries', () async {
    final target = openTestDatabase();
    await target.entriesDao.insertEntry(
      amount: const DirectAmount(10),
      createdAt: DateTime(2026, 9, 1),
      recipe: EntryRecipe(
        parts: 1,
        eatenParts: 1,
        ingredients: [entryIngredientFrom(ingredient('Tofu', 100))],
      ),
    );
    await restoreBackup(target, parseBackup(jsonEncode(await exported())));
    final names = (await target.select(target.entryIngredients).get()).map(
      (i) => i.name,
    );
    expect(names, unorderedEquals(['Poulet', 'Pâtes', 'Poulet']));
  });

  test('a backup made before entries kept their recipe is taken', () async {
    final json = await exported();
    json['version'] = 11;
    final backup = parseBackup(jsonEncode(json));
    expect(backup.entryIngredients, isEmpty);
    expect(backup.entries.map((e) => e.recipeParts.value), [null, null]);
  });

  test('a backup made before recipes held creatine has none in them', () async {
    final json = await exported();
    json['version'] = 12;
    for (final entry in entries(json)) {
      entry.remove('recipeCreatineDoses');
    }
    final backup = parseBackup(jsonEncode(json));
    expect(backup.entries.map((e) => e.recipeCreatineDoses.value), [0, 0]);
  });

  test('a drink of a backup of 1.7.0 is counted in milliliters', () async {
    final json = await exported();
    json['version'] = 12;
    final drink = entries(json).first;
    for (final i
        in (drink['ingredients'] as List).cast<Map<String, dynamic>>()) {
      i['unit'] = 'milliliters';
    }
    final target = openTestDatabase();
    await restoreBackup(target, parseBackup(jsonEncode(json)));
    final restored = await (target.select(
      target.entries,
    )..orderBy([(e) => OrderingTerm.asc(e.createdAt)])).get();
    expect(restored.map((e) => e.unit.name), ['milliliters', 'grams']);
  });

  group('refuses the recipe of an entry', () {
    Future<void> expectRefused(
      void Function(Map<String, dynamic> entry) change,
    ) async {
      final json = await exported();
      change(entries(json).first);
      expect(
        () => parseBackup(jsonEncode(json)),
        throwsA(isA<InvalidBackupException>()),
      );
    }

    test(
      'without ingredients',
      () => expectRefused((e) => e['ingredients'] = <Object>[]),
    );

    test(
      'with ingredients but no parts',
      () => expectRefused((e) {
        e['recipeParts'] = null;
        e['recipeCookedGrams'] = null;
        e['recipeEatenParts'] = null;
      }),
    );

    test(
      'with parts eaten but no parts',
      () => expectRefused((e) {
        e['recipeParts'] = null;
        e['ingredients'] = null;
      }),
    );

    test('out of range', () => expectRefused((e) => e['recipeParts'] = 0));

    test(
      'with too many creatine doses',
      () => expectRefused((e) => e['recipeCreatineDoses'] = 10),
    );

    test('with a weight eaten of a protein typed directly', () {
      return expectRefused((e) {
        e['mode'] = 'direct';
        e['proteinGrams'] = 50;
        e['consumedGrams'] = null;
        e['proteinPerReference'] = null;
        e['referenceGrams'] = null;
        e['portionGrams'] = null;
        e['recipeEatenParts'] = null;
      });
    });

    test(
      'with an invalid ingredient',
      () => expectRefused((e) {
        ((e['ingredients'] as List).first as Map<String, dynamic>)['name'] = '';
      }),
    );

    test(
      'with ingredients out of order',
      () => expectRefused((e) {
        ((e['ingredients'] as List).first as Map<String, dynamic>)['position'] =
            5;
      }),
    );
  });
}
