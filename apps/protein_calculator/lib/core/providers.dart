import 'dart:async';

import 'package:collection/collection.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:food_data/open_food_facts.dart';
import 'package:http/http.dart' as http;
import 'package:package_info_plus/package_info_plus.dart';
import 'package:protein_calculator/core/background_changes.dart';
import 'package:protein_calculator/core/database/app_database.dart';
import 'package:protein_calculator/core/database/entries_dao.dart';
import 'package:protein_calculator/core/domain/app_day.dart';
import 'package:protein_calculator/core/domain/christmas.dart';
import 'package:protein_calculator/core/domain/creatine.dart';
import 'package:protein_calculator/core/domain/day_progress.dart';
import 'package:protein_calculator/core/domain/history_view.dart';
import 'package:protein_calculator/core/domain/product_sort.dart';
import 'package:protein_calculator/core/food_facts/product_lookup.dart';

/// The app database, opened in `main` before the first frame.
final databaseProvider = Provider<AppDatabase>(
  (ref) => throw UnimplementedError('Override databaseProvider in main.'),
);

/// Reads the data again, while the app runs, each time code run apart from
/// it changes the data: the buttons of the notifications, the requests of
/// the watch.
final backgroundChangesProvider = Provider<void>((ref) {
  final db = ref.watch(databaseProvider);
  ref.onDispose(
    listenToBackgroundChanges(
      () => db.markTablesUpdated([db.entries, db.products, db.watchRequests]),
    ),
  );
});

/// Current time; overridden in tests.
final clockProvider = Provider<DateTime Function()>((ref) => DateTime.now);

/// Hour the app day starts, chosen in the menu, see `appDayStartHour`.
final dayStartHourProvider = StreamProvider<int>(
  (ref) => ref.watch(databaseProvider).settingsDao.watchDayStartHour(),
);

/// Key of the current app day. Emits again when the next app day starts,
/// when the app comes back to the foreground and when the start hour
/// changes, so the today screen switches day on its own.
final currentDayKeyProvider = StreamProvider<int>((ref) {
  final now = ref.watch(clockProvider);
  ref.watch(dayStartHourProvider);
  final controller = StreamController<int>();
  Timer? timer;

  void emit() {
    final time = now();
    controller.add(dayKeyOf(time));
    timer?.cancel();
    timer = Timer(nextDayStart(time).difference(time), emit);
  }

  final lifecycle = AppLifecycleListener(onResume: emit);
  emit();

  ref.onDispose(() {
    timer?.cancel();
    lifecycle.dispose();
    unawaited(controller.close());
  });
  return controller.stream.distinct();
});

/// Daily protein goal in grams; null until the first launch is completed.
final dailyGoalProvider = StreamProvider<double?>(
  (ref) => ref.watch(databaseProvider).settingsDao.watchDailyGoal(),
);

/// Daily goals over time as `(dayKey, grams)`, oldest first, see `goalOn`.
final goalChangesProvider = StreamProvider<List<({int dayKey, double grams})>>(
  (ref) => ref
      .watch(databaseProvider)
      .settingsDao
      .watchGoalChanges()
      .map(
        (changes) => [
          for (final change in changes)
            (dayKey: change.dayKey, grams: change.grams),
        ],
      ),
);

/// Goal of one app day: the one it had, which may differ from the current
/// one. Null until the first launch is completed.
final dayGoalProvider = Provider.family<double?, int>(
  (ref, dayKey) => goalOfDay(
    dayKey,
    ref.watch(goalChangesProvider).value ?? const [],
    ref.watch(dailyGoalProvider).value,
  ),
);

/// App days having entries that reach the goal they had, see
/// `reachedDayKeys`; empty until the data they come from is read.
final reachedDaysProvider = Provider<Set<int>>(
  (ref) => reachedDayKeys(
    {
      for (final day
          in ref.watch(historyProvider).value ?? const <DaySummary>[])
        day.dayKey: day.proteinGrams,
    },
    ref.watch(goalChangesProvider).value ?? const [],
    ref.watch(dailyGoalProvider).value,
  ),
);

/// Entries of one app day, in the order they were added.
final dayEntriesProvider = StreamProvider.family<List<Entry>, int>(
  (ref, dayKey) =>
      ref.watch(databaseProvider).entriesDao.watchDayEntries(dayKey),
);

/// Saved products, in alphabetical order.
final productsProvider = StreamProvider<List<Product>>(
  (ref) => ref
      .watch(databaseProvider)
      .productsDao
      .watchAll(ProductSort.alphabetical),
);

/// The favorite product, added in one tap from the today screen.
final favoriteProductProvider = Provider<Product?>(
  (ref) => ref
      .watch(productsProvider)
      .value
      ?.firstWhereOrNull((product) => product.isFavorite),
);

/// Days having at least one entry, most recent first.
final historyProvider = StreamProvider<List<DaySummary>>(
  (ref) => ref.watch(databaseProvider).entriesDao.watchHistory(),
);

/// When the Hevy workouts were last imported; null while there are none,
/// which leaves the Hevy marks off the history.
final hevyImportedAtProvider = StreamProvider<DateTime?>(
  (ref) => ref.watch(databaseProvider).hevyDao.watchImportedAt(),
);

/// App days having at least one Hevy workout, shown or not, see
/// `shownHevyDaysProvider`.
final hevySessionDaysProvider = StreamProvider<Set<int>>(
  (ref) => ref.watch(databaseProvider).hevyDao.watchSessionDays(),
);

/// First app day of the app, see `firstAppDayKey`; null until the data it
/// comes from is read.
final firstAppDayKeyProvider = Provider<int?>((ref) {
  final todayKey = ref.watch(currentDayKeyProvider).value;
  final goals = ref.watch(goalChangesProvider).value;
  final days = ref.watch(historyProvider).value;
  if (todayKey == null || goals == null || days == null) return null;
  return firstAppDayKey(
    todayKey: todayKey,
    firstGoalDayKey: goals.isEmpty ? null : goals.first.dayKey,
    entryDayKeys: days.map((day) => day.dayKey),
  );
});

/// App days with a Hevy workout that the history shows: those from the first
/// app day to today, like the days the calendar colors. Empty until the data
/// they come from is read.
final shownHevyDaysProvider = Provider<Set<int>>((ref) {
  final first = ref.watch(firstAppDayKeyProvider);
  final todayKey = ref.watch(currentDayKeyProvider).value;
  final days = ref.watch(hevySessionDaysProvider).value;
  if (first == null || todayKey == null || days == null) return const {};
  return {
    for (final day in days)
      if (day >= first && day <= todayKey) day,
  };
});

/// Hevy workouts of one app day, in the order they started.
final daySessionsProvider = StreamProvider.family<List<HevySession>, int>(
  (ref, dayKey) => ref.watch(databaseProvider).hevyDao.watchDaySessions(dayKey),
);

/// Whether the user agreed to send crash reports, see `setCrashReporting`.
final crashReportsProvider = StreamProvider<bool>(
  (ref) => ref.watch(databaseProvider).settingsDao.watchCrashReports(),
);

/// Whether creatine is tracked, and the grams of one dose.
final creatineSettingsProvider = StreamProvider<CreatineSettings>(
  (ref) => ref.watch(databaseProvider).settingsDao.watchCreatine(),
);

/// Whether the reminders of the parts of the day left empty are on, see
/// `SlotReminder`.
final slotRemindersProvider = StreamProvider<bool>(
  (ref) => ref.watch(databaseProvider).settingsDao.watchSlotReminders(),
);

/// Whether the user leaves the Christmas theme on.
final christmasThemeProvider = StreamProvider<bool>(
  (ref) => ref.watch(databaseProvider).settingsDao.watchChristmasTheme(),
);

/// Month whose recap Today no longer offers, see
/// `AppSettings.monthRecapDone`.
final monthRecapDoneProvider = StreamProvider<int?>(
  (ref) => ref.watch(databaseProvider).settingsDao.watchMonthRecapDone(),
);

/// The Christmas theme setting as read before the first frame, see
/// `startApp`; null when it was not.
final initialChristmasThemeProvider = Provider<bool?>((ref) => null);

/// Whether the app is dressed for Christmas now: the theme is on and today
/// is in the season, see `isChristmasSeason`. While they load, the setting
/// read at launch and the day of the clock, so that the first frame is
/// already dressed.
final christmasActiveProvider = Provider<bool>((ref) {
  final on =
      ref.watch(christmasThemeProvider).value ??
      ref.watch(initialChristmasThemeProvider) ??
      false;
  final today =
      ref.watch(currentDayKeyProvider).value ??
      dayKeyOf(ref.watch(clockProvider)());
  return on && isChristmasSeason(today);
});

/// Sort order chosen in the products tab, remembered between launches.
final productSortProvider = StreamProvider<ProductSort>(
  (ref) => ref.watch(databaseProvider).settingsDao.watchProductSort(),
);

/// How the history tab shows the days, remembered between launches.
final historyViewProvider = StreamProvider<HistoryView>(
  (ref) => ref.watch(databaseProvider).settingsDao.watchHistoryView(),
);

/// Saved products in the order chosen in the products tab.
final sortedProductsProvider = StreamProvider<List<Product>>((ref) {
  final sort = ref.watch(productSortProvider).value ?? ProductSort.alphabetical;
  return ref.watch(databaseProvider).productsDao.watchAll(sort);
});

/// Recent scans, latest first, see `ScansDao.watchRecent`.
final recentScansProvider = StreamProvider<List<ScannedProduct>>(
  (ref) => ref.watch(databaseProvider).scansDao.watchRecent(),
);

/// Whether the products tab folds its saved products, and its recent scans.
final savedProductsCollapsedProvider = StreamProvider<bool>(
  (ref) =>
      ref.watch(databaseProvider).settingsDao.watchSavedProductsCollapsed(),
);
final savedRecipesCollapsedProvider = StreamProvider<bool>(
  (ref) => ref.watch(databaseProvider).settingsDao.watchSavedRecipesCollapsed(),
);
final recentScansCollapsedProvider = StreamProvider<bool>(
  (ref) => ref.watch(databaseProvider).settingsDao.watchRecentScansCollapsed(),
);

/// Version of the app, read from the package.
final appVersionProvider = FutureProvider<String>(
  (ref) async => (await PackageInfo.fromPlatform()).version,
);

/// Open Food Facts, asked about the products scanned.
final openFoodFactsProvider = Provider<OpenFoodFacts>((ref) {
  final client = http.Client();
  ref.onDispose(client.close);
  return OpenFoodFacts(
    client,
    appName: 'ProteinCalculator',
    appVersion: ref.watch(appVersionProvider.future),
  );
});

/// Finds the product of a barcode, on the phone first.
final productLookupProvider = Provider<ProductLookupService>(
  (ref) => ProductLookupService(
    ref.watch(databaseProvider),
    ref.watch(openFoodFactsProvider),
    ref.watch(clockProvider),
  ),
);
