import 'package:collection/collection.dart';
import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';
import 'package:food_data/product_name.dart';
import 'package:food_data/quantity_unit.dart';
import 'package:protein_calculator/core/database/app_database.steps.dart';
import 'package:protein_calculator/core/database/database_file.dart';
import 'package:protein_calculator/core/database/entries_dao.dart';
import 'package:protein_calculator/core/database/hevy_dao.dart';
import 'package:protein_calculator/core/database/products_dao.dart';
import 'package:protein_calculator/core/database/recipes_dao.dart';
import 'package:protein_calculator/core/database/scans_dao.dart';
import 'package:protein_calculator/core/database/settings_dao.dart';
import 'package:protein_calculator/core/database/tables.dart';
import 'package:protein_calculator/core/database/watch_dao.dart';
import 'package:protein_calculator/core/domain/app_day.dart';
import 'package:protein_calculator/core/domain/daily_routine.dart';
import 'package:protein_calculator/core/domain/day_slot.dart';
import 'package:protein_calculator/core/domain/entry_mode.dart';
import 'package:protein_calculator/core/domain/history_view.dart';
import 'package:protein_calculator/core/domain/product_kind.dart';
import 'package:protein_calculator/core/domain/product_sort.dart';
import 'package:protein_calculator/core/domain/recipe_calc.dart';

part 'app_database.g.dart';

@DriftDatabase(
  tables: [
    Entries,
    Products,
    AppSettings,
    GoalChanges,
    WatchRequests,
    ScannedProducts,
    HevySessions,
    RecipeIngredients,
    EntryIngredients,
  ],
  daos: [
    EntriesDao,
    ProductsDao,
    SettingsDao,
    WatchDao,
    ScansDao,
    HevyDao,
    RecipesDao,
  ],
)
class AppDatabase extends _$AppDatabase {
  AppDatabase(super.executor);

  /// Opens the database stored on the device.
  factory AppDatabase.open() => AppDatabase(
    driftDatabase(
      name: 'protein_calculator',
      // The path drift_flutter uses by default, given explicitly so the file
      // can be set aside when it cannot be opened.
      native: DriftNativeOptions(
        databasePath: databasePath,
        // The buttons of the notifications and the requests of the watch
        // write to the data apart from the app: one waits for the other
        // rather than failing.
        setup: (db) => db.execute('PRAGMA busy_timeout = 5000'),
      ),
      web: DriftWebOptions(
        sqlite3Wasm: Uri.parse('sqlite3.wasm'),
        driftWorker: Uri.parse('drift_worker.js'),
      ),
    ),
  );

  @override
  int get schemaVersion => 20;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (m) => m.createAll(),
    onUpgrade: stepByStep(
      from1To2: (m, schema) async {
        await m.addColumn(schema.appSettings, schema.appSettings.crashReports);
        await m.addColumn(schema.products, schema.products.isFavorite);
      },
      from2To3: (m, schema) async {
        await m.addColumn(schema.entries, schema.entries.slot);
        await _fillSlots();
      },
      from3To4: (m, schema) async {
        await m.addColumn(schema.entries, schema.entries.nameKey);
        await m.create(schema.entriesNameKey);
        await _fillNameKeys();
        await refreshUses();
      },
      from4To5: (m, schema) async {
        await m.addColumn(schema.products, schema.products.routine);
        await m.addColumn(schema.products, schema.products.routineMinutes);
        await m.addColumn(schema.products, schema.products.routineCheckedAt);
      },
      from5To6: (m, schema) async {
        await m.create(schema.goalChanges);
        await _fillGoalChanges();
        await m.addColumn(schema.appSettings, schema.appSettings.historyView);
      },
      from6To7: (m, schema) async {
        await m.addColumn(schema.appSettings, schema.appSettings.dayStartHour);
      },
      from7To8: (m, schema) async {
        await m.create(schema.watchRequests);
        await m.addColumn(schema.entries, schema.entries.fromWatch);
      },
      from8To9: (m, schema) async {
        await m.addColumn(schema.appSettings, schema.appSettings.slotReminders);
      },
      from9To10: (m, schema) async {
        await m.addColumn(schema.entries, schema.entries.unit);
        await m.addColumn(schema.products, schema.products.unit);
      },
      from10To11: (m, schema) async {
        await m.addColumn(schema.products, schema.products.barcode);
        await m.create(schema.productsBarcode);
        await m.create(schema.scannedProducts);
        await m.addColumn(
          schema.appSettings,
          schema.appSettings.savedProductsCollapsed,
        );
        await m.addColumn(
          schema.appSettings,
          schema.appSettings.recentScansCollapsed,
        );
      },
      from11To12: (m, schema) async {
        await m.addColumn(
          schema.appSettings,
          schema.appSettings.scanNoticeSeen,
        );
      },
      from12To13: (m, schema) async {
        await m.addColumn(schema.entries, schema.entries.creatineDoses);
        await m.addColumn(schema.entries, schema.entries.creatineDoseGrams);
        await m.addColumn(schema.products, schema.products.creatineDoses);
        await m.addColumn(
          schema.appSettings,
          schema.appSettings.creatineEnabled,
        );
        await m.addColumn(
          schema.appSettings,
          schema.appSettings.creatineDoseGrams,
        );
      },
      from13To14: (m, schema) async {
        await m.create(schema.hevySessions);
        await m.addColumn(
          schema.appSettings,
          schema.appSettings.hevyImportedAt,
        );
      },
      from14To15: (m, schema) async {
        await m.addColumn(
          schema.appSettings,
          schema.appSettings.christmasTheme,
        );
      },
      from15To16: (m, schema) async {
        await m.addColumn(schema.entries, schema.entries.portionLabel);
        await m.addColumn(schema.entries, schema.entries.portionGrams);
      },
      from16To17: (m, schema) async {
        await m.addColumn(schema.products, schema.products.kind);
        await m.addColumn(schema.products, schema.products.recipeParts);
        await m.addColumn(schema.products, schema.products.recipeCookedGrams);
        await m.createTable(schema.recipeIngredients);
        await m.addColumn(
          schema.appSettings,
          schema.appSettings.savedRecipesCollapsed,
        );
      },
      from17To18: (m, schema) async {
        await m.addColumn(
          schema.appSettings,
          schema.appSettings.monthRecapDone,
        );
      },
      from18To19: (m, schema) async {
        await m.addColumn(schema.entries, schema.entries.recipeParts);
        await m.addColumn(schema.entries, schema.entries.recipeCookedGrams);
        await m.addColumn(schema.entries, schema.entries.recipeEatenParts);
        await m.createTable(schema.entryIngredients);
        await m.create(schema.entryIngredientsEntryId);
      },
      from19To20: (m, schema) async {
        await m.addColumn(schema.entries, schema.entries.recipeCreatineDoses);
        await countDrinksInMilliliters();
      },
    ),
    beforeOpen: (details) async {
      await into(appSettings).insert(
        AppSettingsCompanion.insert(id: const Value(SettingsDao.rowId)),
        mode: InsertMode.insertOrIgnore,
      );
      // Days and parts of the day follow the start hour chosen by the user.
      // Only once the schema is current: the migration tests open the
      // database at earlier versions, without the column.
      if (details.versionNow == schemaVersion) {
        appDayStartHour = await settingsDao.getDayStartHour();
      }
    },
  );

  /// Counts in milliliters the recipes, and the entries made from one, whose
  /// ingredients with a quantity are all in milliliters, as [recipeUnit]
  /// now does: they were counted in grams, by the version 1.7.0 and its
  /// backups.
  Future<void> countDrinksInMilliliters() async {
    const ml = "'milliliters'";
    const perQuantity = "'perQuantity'";
    await customStatement('''
      UPDATE products SET unit = $ml
      WHERE kind = 'recipe' AND mode = $perQuantity
        AND EXISTS (SELECT 1 FROM recipe_ingredients i
          WHERE i.recipe_id = products.id AND i.mode = $perQuantity)
        AND NOT EXISTS (SELECT 1 FROM recipe_ingredients i
          WHERE i.recipe_id = products.id AND i.mode = $perQuantity
            AND i.unit <> $ml)
    ''');
    await customStatement('''
      UPDATE entries SET unit = $ml
      WHERE recipe_parts IS NOT NULL AND mode = $perQuantity
        AND EXISTS (SELECT 1 FROM entry_ingredients i
          WHERE i.entry_id = entries.id AND i.mode = $perQuantity)
        AND NOT EXISTS (SELECT 1 FROM entry_ingredients i
          WHERE i.entry_id = entries.id AND i.mode = $perQuantity
            AND i.unit <> $ml)
    ''');
  }

  /// Sets the part of the day of every entry from the local time it was
  /// added, as it was shown until it was stored. Done in Dart: SQLite time
  /// zone support is unreliable on the web.
  Future<void> _fillSlots() async {
    final rows = await customSelect('SELECT id, created_at FROM entries').get();
    final ids = <DaySlot, List<int>>{};
    for (final row in rows) {
      final createdAt = DateTime.fromMillisecondsSinceEpoch(
        row.read<int>('created_at') * 1000,
      );
      ids.putIfAbsent(DaySlot.of(createdAt), () => []).add(row.read<int>('id'));
    }
    for (final MapEntry(key: slot, value: slotIds) in ids.entries) {
      // By batches, under the limit of SQLite on query variables.
      for (final batch in slotIds.slices(500)) {
        await customUpdate(
          'UPDATE entries SET slot = ? '
          'WHERE id IN (${List.filled(batch.length, '?').join(', ')})',
          variables: [
            Variable.withString(slot.name),
            for (final id in batch) Variable.withInt(id),
          ],
          updates: {entries},
        );
      }
    }
  }

  /// Starts the history of goals with the current goal, from the first day
  /// with entries: the earlier goals were not kept.
  Future<void> _fillGoalChanges() => customStatement(
    'INSERT INTO goal_changes (day_key, grams) '
    'SELECT COALESCE((SELECT MIN(day_key) FROM entries), ?), '
    'daily_goal_grams FROM app_settings '
    'WHERE id = ${SettingsDao.rowId} AND daily_goal_grams IS NOT NULL',
    [dayKeyOf(DateTime.now())],
  );

  /// Sets the normalized name of every entry having a name. Done in Dart:
  /// the normalization folds accents, which SQLite cannot do.
  Future<void> _fillNameKeys() async {
    final rows = await customSelect(
      'SELECT id, name FROM entries WHERE name IS NOT NULL',
    ).get();
    for (final row in rows) {
      await customUpdate(
        'UPDATE entries SET name_key = ? WHERE id = ?',
        variables: [
          Variable(entryNameKey(row.read<String>('name'))),
          Variable.withInt(row.read<int>('id')),
        ],
        updates: {entries},
      );
    }
  }

  /// Computes again, from the entries, how many times products were used
  /// and when last: those named [nameKey] only, or all of them.
  Future<void> refreshUses([String? nameKey]) => customUpdate(
    'UPDATE products SET '
    'use_count = (SELECT COUNT(*) FROM entries e '
    'WHERE e.name_key = products.name_key), '
    'last_used_at = (SELECT MAX(e.created_at) FROM entries e '
    'WHERE e.name_key = products.name_key)'
    '${nameKey == null ? '' : ' WHERE name_key = ?'}',
    variables: [if (nameKey != null) Variable.withString(nameKey)],
    updates: {products},
  );
}

/// Normalized name of an entry, linking it to the product of the same name,
/// or null without a name.
String? entryNameKey(String? name) {
  if (name == null) return null;
  final key = productNameKey(name);
  return key.isEmpty ? null : key;
}
