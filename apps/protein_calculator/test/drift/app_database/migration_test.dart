// dart format width=80
// ignore_for_file: unused_local_variable, unused_import
import 'package:drift/drift.dart';
import 'package:drift_dev/api/migrations_native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:protein_calculator/core/database/app_database.dart';

import 'generated/schema.dart';

import 'generated/schema_v1.dart' as v1;
import 'generated/schema_v12.dart' as v12;
import 'generated/schema_v13.dart' as v13;
import 'generated/schema_v14.dart' as v14;
import 'generated/schema_v15.dart' as v15;
import 'generated/schema_v16.dart' as v16;
import 'generated/schema_v17.dart' as v17;
import 'generated/schema_v18.dart' as v18;
import 'generated/schema_v19.dart' as v19;
import 'generated/schema_v2.dart' as v2;
import 'generated/schema_v20.dart' as v20;
import 'generated/schema_v3.dart' as v3;
import 'generated/schema_v4.dart' as v4;
import 'generated/schema_v7.dart' as v7;
import 'generated/schema_v8.dart' as v8;
import 'generated/schema_v9.dart' as v9;

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  late SchemaVerifier verifier;

  setUpAll(() {
    verifier = SchemaVerifier(GeneratedHelper());
  });

  group('simple database migrations', () {
    // These simple tests verify all possible schema updates with a simple (no
    // data) migration. This is a quick way to ensure that written database
    // migrations properly alter the schema.
    const versions = GeneratedHelper.versions;
    for (final (i, fromVersion) in versions.indexed) {
      group('from $fromVersion', () {
        for (final toVersion in versions.skip(i + 1)) {
          test('to $toVersion', () async {
            final schema = await verifier.schemaAt(fromVersion);
            final db = AppDatabase(schema.newConnection());
            await verifier.migrateAndValidate(db, toVersion);
            await db.close();
          });
        }
      });
    }
  });

  test('migration from v1 to v2 does not corrupt data', () async {
    final oldEntriesData = [
      const v1.EntriesData(
        id: 1,
        name: 'Skyr',
        mode: 'perQuantity',
        proteinGrams: 15,
        consumedGrams: 150,
        proteinPerReference: 10,
        referenceGrams: 100,
        createdAt: 1790000000,
        dayKey: 20261001,
      ),
    ];
    final expectedNewEntriesData = [
      const v2.EntriesData(
        id: 1,
        name: 'Skyr',
        mode: 'perQuantity',
        proteinGrams: 15,
        consumedGrams: 150,
        proteinPerReference: 10,
        referenceGrams: 100,
        createdAt: 1790000000,
        dayKey: 20261001,
      ),
    ];

    final oldProductsData = [
      const v1.ProductsData(
        id: 1,
        name: 'Whey',
        nameKey: 'whey',
        mode: 'direct',
        proteinGrams: 24,
        useCount: 3,
        lastUsedAt: 1790000000,
        createdAt: 1780000000,
      ),
    ];
    // Existing products are not favorite.
    final expectedNewProductsData = [
      const v2.ProductsData(
        id: 1,
        name: 'Whey',
        nameKey: 'whey',
        mode: 'direct',
        proteinGrams: 24,
        useCount: 3,
        lastUsedAt: 1790000000,
        createdAt: 1780000000,
        isFavorite: 0,
      ),
    ];

    final oldAppSettingsData = [
      const v1.AppSettingsData(
        id: 1,
        dailyGoalGrams: 140,
        productSort: 'mostUsed',
      ),
    ];
    // Crash reports stay off until the user agrees.
    final expectedNewAppSettingsData = [
      const v2.AppSettingsData(
        id: 1,
        dailyGoalGrams: 140,
        productSort: 'mostUsed',
        crashReports: 0,
      ),
    ];

    await verifier.testWithDataIntegrity(
      oldVersion: 1,
      newVersion: 2,
      createOld: v1.DatabaseAtV1.new,
      createNew: v2.DatabaseAtV2.new,
      openTestedDatabase: AppDatabase.new,
      createItems: (batch, oldDb) {
        batch.insertAll(oldDb.entries, oldEntriesData);
        batch.insertAll(oldDb.products, oldProductsData);
        batch.insertAll(oldDb.appSettings, oldAppSettingsData);
      },
      validateItems: (newDb) async {
        expect(await newDb.select(newDb.entries).get(), expectedNewEntriesData);
        expect(
          await newDb.select(newDb.products).get(),
          expectedNewProductsData,
        );
        expect(
          await newDb.select(newDb.appSettings).get(),
          expectedNewAppSettingsData,
        );
      },
    );
  });

  test('migration from v2 to v3 sets the part of the day of entries', () async {
    // Times in seconds since the epoch, as stored; parts of the day follow
    // the local time of the test machine.
    int at(DateTime time) => time.millisecondsSinceEpoch ~/ 1000;
    v2.EntriesData entry(int id, DateTime time) => v2.EntriesData(
      id: id,
      mode: 'direct',
      proteinGrams: 20,
      createdAt: at(time),
      dayKey: 20261001,
    );
    final times = {
      1: DateTime(2026, 10, 1, 8),
      2: DateTime(2026, 10, 1, 13),
      3: DateTime(2026, 10, 1, 20),
      4: DateTime(2026, 10, 2, 1, 30),
    };
    const slots = {1: 'morning', 2: 'afternoon', 3: 'evening', 4: 'evening'};

    await verifier.testWithDataIntegrity(
      oldVersion: 2,
      newVersion: 3,
      createOld: v2.DatabaseAtV2.new,
      createNew: v3.DatabaseAtV3.new,
      openTestedDatabase: AppDatabase.new,
      createItems: (batch, oldDb) {
        batch.insertAll(oldDb.entries, [
          for (final MapEntry(key: id, value: time) in times.entries)
            entry(id, time),
        ]);
      },
      validateItems: (newDb) async {
        expect(await newDb.select(newDb.entries).get(), [
          for (final MapEntry(key: id, value: time) in times.entries)
            v3.EntriesData(
              id: id,
              mode: 'direct',
              proteinGrams: 20,
              createdAt: at(time),
              dayKey: 20261001,
              slot: slots[id]!,
            ),
        ]);
      },
    );
  });

  test('migration from v3 to v4 links entries and counts uses', () async {
    v3.EntriesData entry(int id, String? name, int createdAt) => v3.EntriesData(
      id: id,
      name: name,
      mode: 'direct',
      proteinGrams: 20,
      createdAt: createdAt,
      dayKey: 20261001,
      slot: 'morning',
    );
    // Counts left wrong by the previous versions.
    const product = v3.ProductsData(
      id: 1,
      name: 'Pâté',
      nameKey: 'pate',
      mode: 'direct',
      proteinGrams: 10,
      useCount: 5,
      lastUsedAt: 1790000500,
      createdAt: 1780000000,
      isFavorite: 0,
    );

    await verifier.testWithDataIntegrity(
      oldVersion: 3,
      newVersion: 4,
      createOld: v3.DatabaseAtV3.new,
      createNew: v4.DatabaseAtV4.new,
      openTestedDatabase: AppDatabase.new,
      createItems: (batch, oldDb) {
        batch
          ..insertAll(oldDb.entries, [
            entry(1, 'Pâté', 1790000000),
            entry(2, ' PATE ', 1790000100),
            entry(3, 'Skyr', 1790000200),
            entry(4, null, 1790000300),
          ])
          ..insert(oldDb.products, product);
      },
      validateItems: (newDb) async {
        expect(
          (await newDb.select(newDb.entries).get()).map((e) => e.nameKey),
          ['pate', 'pate', 'skyr', null],
        );
        final counted = await newDb.select(newDb.products).getSingle();
        expect(counted.useCount, 2);
        expect(counted.lastUsedAt, 1790000100);
      },
    );
  });

  test('migration from v2 to v4, the version of the first testers', () async {
    final morning = DateTime(2026, 10, 1, 8).millisecondsSinceEpoch ~/ 1000;
    final evening = DateTime(2026, 10, 1, 20).millisecondsSinceEpoch ~/ 1000;

    await verifier.testWithDataIntegrity(
      oldVersion: 2,
      newVersion: 4,
      createOld: v2.DatabaseAtV2.new,
      createNew: v4.DatabaseAtV4.new,
      openTestedDatabase: AppDatabase.new,
      createItems: (batch, oldDb) {
        batch
          ..insertAll(oldDb.entries, [
            v2.EntriesData(
              id: 1,
              name: 'Œufs',
              mode: 'direct',
              proteinGrams: 12,
              createdAt: morning,
              dayKey: 20261001,
            ),
            v2.EntriesData(
              id: 2,
              mode: 'direct',
              proteinGrams: 30,
              createdAt: evening,
              dayKey: 20261001,
            ),
          ])
          ..insert(
            oldDb.products,
            const v2.ProductsData(
              id: 1,
              name: 'Oeufs',
              nameKey: 'oeufs',
              mode: 'direct',
              proteinGrams: 12,
              useCount: 0,
              createdAt: 1780000000,
              isFavorite: 0,
            ),
          );
      },
      validateItems: (newDb) async {
        final entries = await newDb.select(newDb.entries).get();
        expect(entries.map((e) => (e.slot, e.nameKey)), [
          ('morning', 'oeufs'),
          ('evening', null),
        ]);
        final product = await newDb.select(newDb.products).getSingle();
        expect(product.useCount, 1);
        expect(product.lastUsedAt, morning);
      },
    );
  });

  test('migration from v4, the version of 1.0.0, to v7', () async {
    await verifier.testWithDataIntegrity(
      oldVersion: 4,
      newVersion: 7,
      createOld: v4.DatabaseAtV4.new,
      createNew: v7.DatabaseAtV7.new,
      openTestedDatabase: AppDatabase.new,
      createItems: (batch, oldDb) {
        v4.EntriesData entry(int id, int dayKey) => v4.EntriesData(
          id: id,
          name: 'Skyr',
          nameKey: 'skyr',
          mode: 'direct',
          proteinGrams: 20,
          createdAt: 1790000000 + id,
          dayKey: dayKey,
          slot: 'morning',
        );
        batch
          ..insertAll(oldDb.entries, [entry(1, 20260920), entry(2, 20260915)])
          ..insert(
            oldDb.products,
            const v4.ProductsData(
              id: 1,
              name: 'Skyr',
              nameKey: 'skyr',
              mode: 'direct',
              proteinGrams: 20,
              useCount: 2,
              createdAt: 1780000000,
              isFavorite: 1,
            ),
          )
          ..insert(
            oldDb.appSettings,
            const v4.AppSettingsData(
              id: 1,
              dailyGoalGrams: 140,
              productSort: 'mostUsed',
              crashReports: 1,
            ),
          );
      },
      validateItems: (newDb) async {
        // The goal counts from the first day with entries.
        final goal = await newDb.select(newDb.goalChanges).getSingle();
        expect(goal.dayKey, 20260915);
        expect(goal.grams, 140);

        final product = await newDb.select(newDb.products).getSingle();
        expect(product.routine, 'none');
        expect(product.routineMinutes, null);
        expect(product.isFavorite, 1);

        final settings = await newDb.select(newDb.appSettings).getSingle();
        expect(settings.dailyGoalGrams, 140);
        expect(settings.productSort, 'mostUsed');
        expect(settings.crashReports, 1);
        expect(settings.historyView, 'list');
        expect(settings.dayStartHour, 3);

        expect(await newDb.select(newDb.entries).get(), hasLength(2));
      },
    );
  });

  test(
    'migration from v7 to v8 keeps the entries, none from the watch',
    () async {
      await verifier.testWithDataIntegrity(
        oldVersion: 7,
        newVersion: 8,
        createOld: v7.DatabaseAtV7.new,
        createNew: v8.DatabaseAtV8.new,
        openTestedDatabase: AppDatabase.new,
        createItems: (batch, oldDb) {
          batch.insert(
            oldDb.entries,
            const v7.EntriesData(
              id: 1,
              name: 'Skyr',
              nameKey: 'skyr',
              mode: 'direct',
              proteinGrams: 20,
              createdAt: 1790000000,
              dayKey: 20260921,
              slot: 'morning',
            ),
          );
        },
        validateItems: (newDb) async {
          final entry = await newDb.select(newDb.entries).getSingle();
          expect(entry.name, 'Skyr');
          expect(entry.proteinGrams, 20);
          expect(entry.fromWatch, 0);
          expect(await newDb.select(newDb.watchRequests).get(), isEmpty);
        },
      );
    },
  );

  test(
    'migration from v8 to v9 keeps the settings, reminders turned off',
    () async {
      await verifier.testWithDataIntegrity(
        oldVersion: 8,
        newVersion: 9,
        createOld: v8.DatabaseAtV8.new,
        createNew: v9.DatabaseAtV9.new,
        openTestedDatabase: AppDatabase.new,
        createItems: (batch, oldDb) {
          batch.insert(
            oldDb.appSettings,
            const v8.AppSettingsData(
              id: 1,
              dailyGoalGrams: 140,
              productSort: 'mostUsed',
              dayStartHour: 5,
              historyView: 'calendar',
              crashReports: 1,
            ),
          );
        },
        validateItems: (newDb) async {
          final settings = await newDb.select(newDb.appSettings).getSingle();
          expect(settings.dailyGoalGrams, 140);
          expect(settings.productSort, 'mostUsed');
          expect(settings.dayStartHour, 5);
          expect(settings.historyView, 'calendar');
          expect(settings.crashReports, 1);
          expect(settings.slotReminders, 0);
        },
      );
    },
  );

  test('migration from v9, the version of 1.2.0, to v12 keeps the data, '
      'in grams and without barcodes', () async {
    await verifier.testWithDataIntegrity(
      oldVersion: 9,
      newVersion: 12,
      createOld: v9.DatabaseAtV9.new,
      createNew: v12.DatabaseAtV12.new,
      openTestedDatabase: AppDatabase.new,
      createItems: (batch, oldDb) {
        batch
          ..insert(
            oldDb.entries,
            const v9.EntriesData(
              id: 1,
              name: 'Skyr',
              nameKey: 'skyr',
              mode: 'perQuantity',
              proteinGrams: 15,
              consumedGrams: 150,
              proteinPerReference: 10,
              referenceGrams: 100,
              createdAt: 1790000000,
              dayKey: 20260921,
              slot: 'morning',
              fromWatch: 0,
            ),
          )
          ..insert(
            oldDb.products,
            const v9.ProductsData(
              id: 1,
              name: 'Skyr',
              nameKey: 'skyr',
              mode: 'perQuantity',
              consumedGrams: 150,
              proteinPerReference: 10,
              referenceGrams: 100,
              useCount: 1,
              createdAt: 1790000000,
              isFavorite: 1,
              routine: 'none',
            ),
          );
      },
      validateItems: (newDb) async {
        final entry = await newDb.select(newDb.entries).getSingle();
        expect(entry.consumedGrams, 150);
        expect(entry.unit, 'grams');
        final product = await newDb.select(newDb.products).getSingle();
        expect(product.name, 'Skyr');
        expect(product.unit, 'grams');
        expect(product.barcode, equals(null));
        expect(await newDb.select(newDb.scannedProducts).get(), isEmpty);
        final settings = await newDb.select(newDb.appSettings).getSingle();
        expect(settings.savedProductsCollapsed, 0);
        expect(settings.recentScansCollapsed, 0);
        expect(settings.scanNoticeSeen, 0);
      },
    );
  });

  test('migration from v12, the version of 1.3.0, to v13 keeps the data, '
      'without creatine', () async {
    await verifier.testWithDataIntegrity(
      oldVersion: 12,
      newVersion: 13,
      createOld: v12.DatabaseAtV12.new,
      createNew: v13.DatabaseAtV13.new,
      openTestedDatabase: AppDatabase.new,
      createItems: (batch, oldDb) {
        batch
          ..insert(
            oldDb.entries,
            const v12.EntriesData(
              id: 1,
              name: 'Skyr',
              nameKey: 'skyr',
              mode: 'direct',
              proteinGrams: 15,
              createdAt: 1790000000,
              dayKey: 20260921,
              slot: 'morning',
              fromWatch: 0,
              unit: 'grams',
            ),
          )
          ..insert(
            oldDb.products,
            const v12.ProductsData(
              id: 1,
              name: 'Skyr',
              nameKey: 'skyr',
              mode: 'direct',
              proteinGrams: 15,
              useCount: 1,
              createdAt: 1790000000,
              isFavorite: 0,
              routine: 'none',
              unit: 'grams',
            ),
          );
      },
      validateItems: (newDb) async {
        final entry = await newDb.select(newDb.entries).getSingle();
        expect(entry.proteinGrams, 15);
        expect(entry.creatineDoses, 0);
        expect(entry.creatineDoseGrams, equals(null));
        final product = await newDb.select(newDb.products).getSingle();
        expect(product.creatineDoses, 0);
        final settings = await newDb.select(newDb.appSettings).getSingle();
        expect(settings.creatineEnabled, 0);
        expect(settings.creatineDoseGrams, equals(null));
      },
    );
  });

  test('migration from v13 to v14 keeps the data', () async {
    await verifier.testWithDataIntegrity(
      oldVersion: 13,
      newVersion: 14,
      createOld: v13.DatabaseAtV13.new,
      createNew: v14.DatabaseAtV14.new,
      openTestedDatabase: AppDatabase.new,
      createItems: (batch, oldDb) {
        batch
          ..insert(
            oldDb.entries,
            const v13.EntriesData(
              id: 1,
              name: 'Skyr',
              nameKey: 'skyr',
              mode: 'direct',
              proteinGrams: 15,
              createdAt: 1790000000,
              dayKey: 20260921,
              slot: 'morning',
              fromWatch: 0,
              unit: 'grams',
              creatineDoses: 1,
              creatineDoseGrams: 5,
            ),
          )
          ..insert(
            oldDb.products,
            const v13.ProductsData(
              id: 1,
              name: 'Skyr',
              nameKey: 'skyr',
              mode: 'direct',
              proteinGrams: 15,
              useCount: 1,
              createdAt: 1790000000,
              isFavorite: 0,
              routine: 'none',
              unit: 'grams',
              creatineDoses: 0,
            ),
          );
      },
      validateItems: (newDb) async {
        final entry = await newDb.select(newDb.entries).getSingle();
        expect(entry.proteinGrams, 15);
        expect(entry.creatineDoses, 1);
        expect(entry.creatineDoseGrams, 5);
        final product = await newDb.select(newDb.products).getSingle();
        expect(product.name, 'Skyr');
        expect(await newDb.select(newDb.hevySessions).get(), isEmpty);
        final settings = await newDb.select(newDb.appSettings).getSingle();
        expect(settings.hevyImportedAt, equals(null));
      },
    );
  });

  test('migration from v14, the version of 1.6.0, to v15 turns the Christmas '
      'theme on', () async {
    await verifier.testWithDataIntegrity(
      oldVersion: 14,
      newVersion: 15,
      createOld: v14.DatabaseAtV14.new,
      createNew: v15.DatabaseAtV15.new,
      openTestedDatabase: AppDatabase.new,
      createItems: (batch, oldDb) {
        batch.insert(
          oldDb.appSettings,
          const v14.AppSettingsData(
            id: 1,
            dailyGoalGrams: 140,
            productSort: 'mostUsed',
            dayStartHour: 3,
            historyView: 'list',
            crashReports: 0,
            slotReminders: 1,
            savedProductsCollapsed: 0,
            recentScansCollapsed: 0,
            scanNoticeSeen: 1,
            creatineEnabled: 0,
          ),
        );
      },
      validateItems: (newDb) async {
        final settings = await newDb.select(newDb.appSettings).getSingle();
        expect(settings.dailyGoalGrams, 140);
        expect(settings.slotReminders, 1);
        expect(settings.christmasTheme, 1);
      },
    );
  });

  test('migration from v15, the version of 1.6.2, to v16 keeps the data, '
      'without portions', () async {
    await verifier.testWithDataIntegrity(
      oldVersion: 15,
      newVersion: 16,
      createOld: v15.DatabaseAtV15.new,
      createNew: v16.DatabaseAtV16.new,
      openTestedDatabase: AppDatabase.new,
      createItems: (batch, oldDb) {
        batch.insert(
          oldDb.entries,
          const v15.EntriesData(
            id: 1,
            name: 'Lentilles',
            nameKey: 'lentilles',
            mode: 'perQuantity',
            proteinGrams: 18,
            consumedGrams: 200,
            proteinPerReference: 9,
            referenceGrams: 100,
            createdAt: 1790000000,
            dayKey: 20260921,
            slot: 'evening',
            fromWatch: 0,
            unit: 'grams',
            creatineDoses: 0,
          ),
        );
      },
      validateItems: (newDb) async {
        final entry = await newDb.select(newDb.entries).getSingle();
        expect(entry.proteinGrams, 18);
        expect(entry.consumedGrams, 200);
        expect(entry.portionLabel, equals(null));
        expect(entry.portionGrams, equals(null));
      },
    );
  });

  test('migration from v16 to v17 keeps the products, none a recipe', () async {
    await verifier.testWithDataIntegrity(
      oldVersion: 16,
      newVersion: 17,
      createOld: v16.DatabaseAtV16.new,
      createNew: v17.DatabaseAtV17.new,
      openTestedDatabase: AppDatabase.new,
      createItems: (batch, oldDb) {
        batch.insert(
          oldDb.products,
          const v16.ProductsData(
            id: 1,
            name: 'Skyr',
            nameKey: 'skyr',
            mode: 'direct',
            proteinGrams: 15,
            useCount: 0,
            createdAt: 1790000000,
            isFavorite: 0,
            routine: 'none',
            unit: 'grams',
            creatineDoses: 0,
          ),
        );
      },
      validateItems: (newDb) async {
        final product = await newDb.select(newDb.products).getSingle();
        expect(product.kind, 'product');
        expect(product.recipeParts, equals(null));
        expect(await newDb.select(newDb.recipeIngredients).get(), isEmpty);
      },
    );
  });

  test('migration from v17 to v18 keeps the settings, no recap '
      'done', () async {
    await verifier.testWithDataIntegrity(
      oldVersion: 17,
      newVersion: 18,
      createOld: v17.DatabaseAtV17.new,
      createNew: v18.DatabaseAtV18.new,
      openTestedDatabase: AppDatabase.new,
      createItems: (batch, oldDb) {
        batch.insert(
          oldDb.appSettings,
          const v17.AppSettingsData(
            id: 1,
            dailyGoalGrams: 140,
            productSort: 'mostUsed',
            dayStartHour: 3,
            historyView: 'list',
            crashReports: 0,
            slotReminders: 1,
            savedProductsCollapsed: 0,
            recentScansCollapsed: 0,
            savedRecipesCollapsed: 1,
            scanNoticeSeen: 1,
            creatineEnabled: 0,
            christmasTheme: 0,
          ),
        );
      },
      validateItems: (newDb) async {
        final settings = await newDb.select(newDb.appSettings).getSingle();
        expect(settings.dailyGoalGrams, 140);
        expect(settings.christmasTheme, 0);
        expect(settings.monthRecapDone, equals(null));
      },
    );
  });

  test('migration from v18 to v19 keeps the entries, none made from a '
      'recipe', () async {
    await verifier.testWithDataIntegrity(
      oldVersion: 18,
      newVersion: 19,
      createOld: v18.DatabaseAtV18.new,
      createNew: v19.DatabaseAtV19.new,
      openTestedDatabase: AppDatabase.new,
      createItems: (batch, oldDb) {
        batch.insert(
          oldDb.entries,
          const v18.EntriesData(
            id: 1,
            name: 'Gratin',
            nameKey: 'gratin',
            mode: 'perQuantity',
            proteinGrams: 25,
            consumedGrams: 250,
            proteinPerReference: 25,
            referenceGrams: 250,
            createdAt: 1790000000,
            dayKey: 20260921,
            slot: 'afternoon',
            fromWatch: 0,
            unit: 'grams',
            creatineDoses: 0,
            portionGrams: 250,
          ),
        );
      },
      validateItems: (newDb) async {
        final entry = await newDb.select(newDb.entries).getSingle();
        expect(entry.proteinGrams, 25);
        expect(entry.portionGrams, 250);
        expect(entry.recipeParts, equals(null));
        expect(entry.recipeCookedGrams, equals(null));
        expect(entry.recipeEatenParts, equals(null));
        expect(await newDb.select(newDb.entryIngredients).get(), isEmpty);
      },
    );
  });
  test('migration from v19, the version of 1.7.0, to v20 counts the drinks '
      'in milliliters, and no creatine in the recipes', () async {
    v19.RecipeIngredientsData ingredient(
      int id,
      int recipeId,
      String unit, {
      bool direct = false,
    }) => v19.RecipeIngredientsData(
      id: id,
      recipeId: recipeId,
      position: id,
      source: 'free',
      name: 'Ingredient $id',
      mode: direct ? 'direct' : 'perQuantity',
      proteinGrams: direct ? 24 : null,
      count: 1,
      consumedGrams: direct ? null : 250,
      proteinPerReference: direct ? null : 3.4,
      referenceGrams: direct ? null : 100,
      unit: unit,
      fromCiqual: 0,
    );
    v19.ProductsData recipe(int id, String name) => v19.ProductsData(
      id: id,
      name: name,
      nameKey: name.toLowerCase(),
      mode: 'perQuantity',
      proteinGrams: null,
      consumedGrams: 500,
      proteinPerReference: 32.5,
      referenceGrams: 500,
      useCount: 0,
      createdAt: 1790000000,
      isFavorite: 0,
      routine: 'none',
      unit: 'grams',
      creatineDoses: 0,
      kind: 'recipe',
      recipeParts: 1,
    );
    v19.EntriesData entry(int id, {int? recipeParts}) => v19.EntriesData(
      id: id,
      name: 'Shake',
      nameKey: 'shake',
      mode: 'perQuantity',
      proteinGrams: 32.5,
      consumedGrams: 500,
      proteinPerReference: 32.5,
      referenceGrams: 500,
      createdAt: 1790000000,
      dayKey: 20261211,
      slot: 'morning',
      fromWatch: 0,
      unit: 'grams',
      creatineDoses: 0,
      recipeParts: recipeParts,
      recipeEatenParts: recipeParts,
    );
    await verifier.testWithDataIntegrity(
      oldVersion: 19,
      newVersion: 20,
      createOld: v19.DatabaseAtV19.new,
      createNew: v20.DatabaseAtV20.new,
      openTestedDatabase: AppDatabase.new,
      createItems: (batch, oldDb) {
        batch.insertAll(oldDb.products, [
          recipe(1, 'Shake'),
          recipe(2, 'Porridge'),
        ]);
        batch.insertAll(oldDb.recipeIngredients, [
          ingredient(1, 1, 'milliliters'),
          ingredient(2, 1, 'grams', direct: true),
          ingredient(3, 2, 'milliliters'),
          ingredient(4, 2, 'grams'),
        ]);
        batch.insertAll(oldDb.entries, [entry(1, recipeParts: 1), entry(2)]);
        batch.insert(
          oldDb.entryIngredients,
          v19.EntryIngredientsData(
            id: 1,
            entryId: 1,
            position: 0,
            source: 'free',
            name: 'Milk',
            mode: 'perQuantity',
            count: 1,
            consumedGrams: 500,
            proteinPerReference: 3.4,
            referenceGrams: 100,
            unit: 'milliliters',
            fromCiqual: 0,
          ),
        );
      },
      validateItems: (newDb) async {
        final products = await (newDb.select(
          newDb.products,
        )..orderBy([(p) => OrderingTerm.asc(p.id)])).get();
        expect(products.map((p) => p.unit), ['milliliters', 'grams']);
        expect(products.map((p) => p.consumedGrams), [500, 500]);
        final entries = await (newDb.select(
          newDb.entries,
        )..orderBy([(e) => OrderingTerm.asc(e.id)])).get();
        expect(entries.map((e) => e.unit), ['milliliters', 'grams']);
        expect(entries.map((e) => e.recipeCreatineDoses), [0, 0]);
      },
    );
  });
}
