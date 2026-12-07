// Renders the Google Play screenshots of the app, in French and English.
//
// Not part of the test suite: run it on demand with
//   flutter test tool/store_screenshots --update-goldens
// The images land in tool/store_screenshots/<language>/.
import 'dart:async';
import 'dart:convert';

import 'package:drift/drift.dart' show Value;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:protein_calculator/core/database/app_database.dart';
import 'package:protein_calculator/core/domain/app_day.dart';
import 'package:protein_calculator/core/domain/entry_mode.dart';
import 'package:protein_calculator/core/domain/history_view.dart';
import 'package:protein_calculator/core/domain/product_sort.dart';
import 'package:protein_calculator/core/domain/protein_amount.dart';
import 'package:protein_calculator/core/domain/recipe_calc.dart';
import 'package:protein_calculator/core/router.dart';
import 'package:protein_calculator/core/theme.dart';
import 'package:protein_calculator/features/share/share_choices.dart';

import '../../test/helpers.dart';

/// Thursday 22 October 2026, 7:40 p.m.: the three parts of the day are
/// filled, and the month shows three weeks in the calendar.
final _today = DateTime(2026, 10, 22);
final _now = _today.add(const Duration(hours: 19, minutes: 40));

/// Loads every font of the app and its packages, so text and icons render
/// as on a phone instead of the blocks of the test font.
Future<void> _loadFonts() async {
  final manifest =
      jsonDecode(await rootBundle.loadString('FontManifest.json')) as List;
  for (final family in manifest.cast<Map<String, dynamic>>()) {
    final loader = FontLoader(family['family'] as String);
    for (final font in (family['fonts'] as List).cast<Map<String, dynamic>>()) {
      loader.addFont(rootBundle.load(font['asset'] as String));
    }
    await loader.load();
  }
}

class _Texts {
  const _Texts({
    required this.locale,
    required this.products,
    required this.entries,
    required this.earlierDays,
    required this.newFood,
    required this.workouts,
    required this.recipe,
    required this.recipeIngredients,
  });

  final Locale locale;

  /// Name, protein per 100 g, portion; the first one is the favorite.
  final List<(String, double, double)> products;

  /// Name, protein, hour, minute, on the current day.
  final List<(String, double, int, int)> entries;

  /// Names used on the previous days.
  final List<String> earlierDays;

  /// Name of a food with the values of the second product, typed in the
  /// entry form: not a product yet, it can be saved as one.
  final String newFood;

  /// Titles of the Hevy workouts, in turn.
  final List<String> workouts;

  /// Name of the recipe, made of two parts.
  final String recipe;

  /// Name, source, grams, protein per 100 g of the ingredients of the recipe.
  final List<(String, IngredientSource, double, double)> recipeIngredients;
}

const _french = _Texts(
  locale: Locale('fr', 'FR'),
  products: [
    ('Skyr nature', 10, 150),
    ('Blanc de poulet', 26, 120),
    ('Whey vanille', 78, 30),
    ('Œufs', 12.5, 120),
    ('Lentilles cuites', 9, 200),
  ],
  entries: [
    ('Œufs', 15, 8, 10),
    ('Skyr nature', 15, 10, 30),
    ('Blanc de poulet', 31.2, 12, 45),
    ('Whey vanille', 23.4, 17, 15),
    ('Lentilles cuites', 18, 19, 20),
  ],
  earlierDays: ['Skyr nature', 'Blanc de poulet', 'Whey vanille', 'Œufs'],
  newFood: 'Thon au naturel',
  workouts: ['Haut du corps', 'Jambes', 'Full body'],
  recipe: 'Bowl poulet riz',
  recipeIngredients: [
    ('Blanc de poulet', IngredientSource.product, 150, 26),
    ('Riz basmati cuit', IngredientSource.food, 200, 2.8),
    ('Brocoli cuit', IngredientSource.food, 150, 2.8),
  ],
);

const _english = _Texts(
  locale: Locale('en', 'US'),
  products: [
    ('Plain skyr', 10, 150),
    ('Chicken breast', 26, 120),
    ('Vanilla whey', 78, 30),
    ('Eggs', 12.5, 120),
    ('Cooked lentils', 9, 200),
  ],
  entries: [
    ('Eggs', 15, 8, 10),
    ('Plain skyr', 15, 10, 30),
    ('Chicken breast', 31.2, 12, 45),
    ('Vanilla whey', 23.4, 17, 15),
    ('Cooked lentils', 18, 19, 20),
  ],
  earlierDays: ['Plain skyr', 'Chicken breast', 'Vanilla whey', 'Eggs'],
  newFood: 'Canned tuna',
  workouts: ['Upper body', 'Legs', 'Full body'],
  recipe: 'Chicken rice bowl',
  recipeIngredients: [
    ('Chicken breast', IngredientSource.product, 150, 26),
    ('Cooked basmati rice', IngredientSource.food, 200, 2.8),
    ('Cooked broccoli', IngredientSource.food, 150, 2.8),
  ],
);

Future<AppDatabase> _seed(_Texts texts) async {
  final db = openTestDatabase();
  await db.settingsDao.setDailyGoal(140);
  // The skyr and the whey were scanned, and the whey holds a creatine dose:
  // the products show their marks.
  for (final (index, (name, per, portion)) in texts.products.indexed) {
    await db.productsDao.insertProduct(
      name: name,
      amount: PerQuantityAmount(
        consumedGrams: portion,
        proteinPerReference: per,
        referenceGrams: 100,
      ),
      createdAt: _now.subtract(const Duration(days: 20)),
      barcode: switch (index) {
        0 => '4006381333931',
        2 => '5901234123457',
        _ => null,
      },
      creatineDoses: index == 2 ? 1 : 0,
    );
  }
  // A recipe of two parts, made of a saved product and two common foods.
  final ingredients = [
    for (final (name, source, grams, per) in texts.recipeIngredients)
      RecipeIngredientsCompanion.insert(
        recipeId: 0,
        position: 0,
        source: source,
        name: name,
        mode: EntryMode.perQuantity,
        consumedGrams: Value(grams),
        proteinPerReference: Value(per),
        referenceGrams: const Value(100),
      ),
  ];
  final recipeTotals = computeRecipe([
    for (final (_, _, grams, per) in texts.recipeIngredients)
      IngredientValues.perQuantity(
        consumedGrams: grams,
        proteinPerReference: per,
        referenceGrams: 100,
      ),
  ], parts: 2);
  await db.recipesDao.saveRecipe(
    name: texts.recipe,
    parts: 2,
    amount: recipeAmount(recipeTotals),
    ingredients: ingredients,
    now: _now.subtract(const Duration(days: 10)),
  );
  final favorite = (await db.productsDao.watchAll(_sortAz).first).firstWhere(
    (product) => product.name == texts.products.first.$1,
  );
  await db.productsDao.setFavorite(favorite.id, favorite: true);

  Future<void> add(String name, double grams, DateTime at) => db.entriesDao
      .insertEntry(name: name, amount: DirectAmount(grams), createdAt: at);

  // Creatine tracked, a dose taken each morning but a few.
  await db.settingsDao.setCreatineEnabled(true);
  Future<void> creatine(DateTime date) => db.entriesDao.addCreatineDose(
    createdAt: date.add(const Duration(hours: 8, minutes: 5)),
  );

  await creatine(_today);
  for (final (name, grams, hour, minute) in texts.entries) {
    await add(name, grams, _today.add(Duration(hours: hour, minutes: minute)));
  }
  // Earlier days, around the goal, a few of them forgotten: the calendar
  // shows every kind of day, and the last six days reached the goal, a
  // streak the statistics tell.
  const totals = [146, 152, 143, 158, 141, 147, 64, 131, 118, 97, 155, 88];
  for (var day = 1; day <= 52; day++) {
    if (day % 9 == 0) continue;
    final date = DateTime(_today.year, _today.month, _today.day - day);
    final total = totals[day % totals.length];
    final names = texts.earlierDays;
    if (day % 4 != 0) await creatine(date);
    await add(names[0], total * 0.25, date.add(const Duration(hours: 8)));
    await add(names[1], total * 0.35, date.add(const Duration(hours: 13)));
    await add(names[2], total * 0.2, date.add(const Duration(hours: 17)));
    await add(names[3], total * 0.2, date.add(const Duration(hours: 20)));
  }

  // Hevy workouts three mornings a week, today too: the calendar, the day,
  // the statistics and the share tiles show them.
  final sessions = <HevySessionsCompanion>[];
  for (var day = 0; day <= 52; day++) {
    final date = DateTime(_today.year, _today.month, _today.day - day);
    if (!{
      DateTime.monday,
      DateTime.wednesday,
      DateTime.thursday,
    }.contains(date.weekday)) {
      continue;
    }
    final start = date.add(const Duration(hours: 7));
    sessions.add(
      HevySessionsCompanion.insert(
        title: texts.workouts[sessions.length % texts.workouts.length],
        startedAt: start,
        endedAt: Value(start.add(Duration(minutes: 55 + day % 4 * 10))),
        dayKey: dayKeyOf(start),
      ),
    );
  }
  await db.hevyDao.replaceSessions(sessions, importedAt: _now);
  return db;
}

const _sortAz = ProductSort.alphabetical;

void main() {
  setUpAll(_loadFonts);
  // No "debug" banner, as in the published app.
  setUp(() => WidgetsApp.debugAllowBannerOverride = false);
  tearDown(() => WidgetsApp.debugAllowBannerOverride = true);

  for (final (texts, folder) in [(_french, 'fr'), (_english, 'en')]) {
    for (final dark in [true, false]) {
      final theme = dark ? 'dark' : 'light';

      testWidgets('$folder $theme', (tester) async {
        // No accelerometer here: the shaker simply stays still.
        final messenger =
            TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
        for (final channel in [
          'dev.fluttercommunity.plus/sensors/method',
          'dev.fluttercommunity.plus/sensors/accelerometer',
        ]) {
          messenger.setMockMethodCallHandler(
            MethodChannel(channel),
            (_) async => null,
          );
        }
        // A 1080 x 1920 phone screen (9:16).
        tester.view.physicalSize = const Size(1080, 1920);
        tester.view.devicePixelRatio = 3;
        tester.platformDispatcher.platformBrightnessTestValue = dark
            ? Brightness.dark
            : Brightness.light;
        addTearDown(tester.view.reset);
        addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);

        final db = await tester.runAsync(() => _seed(texts));
        // Never a special theme, such as the Christmas one, whatever the
        // date: the store and the README show the app as it is all year.
        await pumpApp(
          tester,
          db!,
          now: _now,
          locales: [texts.locale],
          christmas: false,
        );
        await tester.pumpAndSettle(const Duration(seconds: 2));

        Future<void> shoot(String name) async {
          await tester.pumpAndSettle(const Duration(seconds: 2));
          expect(
            AppColors.of(tester.element(find.byType(Navigator).first)).accent,
            ProteinColors.brandAccent,
            reason: 'the store images show the usual theme only',
          );
          await expectLater(
            find.byType(MaterialApp),
            matchesGoldenFile('$folder/$theme-$name.png'),
          );
        }

        GoRouter router() =>
            GoRouter.of(tester.element(find.byType(Navigator).first));

        await shoot('1-today');

        router().go(AppRoutes.stats);
        await shoot('2-stats');

        router().go(AppRoutes.historyDay(20261022));
        await shoot('3-day');

        await tester.runAsync(
          () => db.settingsDao.setHistoryView(HistoryView.calendar),
        );
        router().go(AppRoutes.history);
        await tester.pumpAndSettle();
        // The title of the month clear of the initials of the days.
        await tester.drag(
          find.byWidgetPredicate(
            (widget) =>
                widget is Scrollable &&
                widget.axisDirection == AxisDirection.up,
          ),
          const Offset(0, 32),
        );
        await shoot('4-calendar');

        // The shaker of today, ready to share.
        router().go(AppRoutes.today);
        await tester.pumpAndSettle();
        await tester.tap(find.byType(ShareButton));
        await shoot('5-share');
        Navigator.of(
          tester.element(find.byType(BottomSheet)),
          rootNavigator: true,
        ).pop();
        await tester.pumpAndSettle();

        router().go(AppRoutes.products);
        await shoot('6-products');

        unawaited(router().push(AppRoutes.scan));
        await shoot('7-scan');
        router().pop();
        await tester.pumpAndSettle();

        final products = await tester.runAsync(
          () => db.productsDao.watchAll(_sortAz).first,
        );
        final chicken = products!.firstWhere(
          (product) => product.name == texts.products[1].$1,
        );
        // Filled from a product, under the name of a new food.
        unawaited(router().push(AppRoutes.newEntryFrom(chicken.id)));
        await tester.pumpAndSettle();
        await tester.enterText(find.byType(TextField).first, texts.newFood);
        FocusManager.instance.primaryFocus?.unfocus();
        await shoot('8-entry');

        await disposeApp(tester, db);
      });
    }
  }
}
