import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:protein_calculator/core/database/app_database.dart';
import 'package:protein_calculator/core/domain/protein_amount.dart';
import 'package:protein_calculator/features/share/share_sheet.dart';

import '../../helpers.dart';

void main() {
  late AppDatabase db;
  late List<String> shared;

  setUp(() async {
    db = openTestDatabase();
    shared = [];
    await db.settingsDao.setDailyGoal(100, now: DateTime(2026, 11, 2, 9));
  });

  Future<void> addEntry(double grams, DateTime at) =>
      db.entriesDao.insertEntry(amount: DirectAmount(grams), createdAt: at);

  Future<void> open(WidgetTester tester, DateTime now) async {
    tester.view
      ..physicalSize = const Size(1236, 2400)
      ..devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await pumpApp(
      tester,
      db,
      now: now,
      overrides: [
        shareImageProvider.overrideWithValue(
          (Uint8List png, String fileName, Rect? origin) async =>
              shared.add(fileName),
        ),
      ],
    );
  }

  final card = find.text('Your November recap is ready');

  /// The image is made in real time, where the shaker of today listens to
  /// the accelerometer: there is none in tests.
  void mockSensors() {
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    const methods = MethodChannel('dev.fluttercommunity.plus/sensors/method');
    const events = EventChannel(
      'dev.fluttercommunity.plus/sensors/accelerometer',
    );
    messenger
      ..setMockMethodCallHandler(methods, (_) async => null)
      ..setMockStreamHandler(
        events,
        MockStreamHandler.inline(onListen: (_, _) {}),
      );
    addTearDown(() {
      messenger
        ..setMockMethodCallHandler(methods, null)
        ..setMockStreamHandler(events, null);
    });
  }

  testWidgets('offers the recap of the month just ended, and shares it', (
    tester,
  ) async {
    mockSensors();
    await addEntry(120, DateTime(2026, 11, 2, 8));
    await addEntry(40, DateTime(2026, 11, 3, 8));
    await open(tester, DateTime(2026, 12, 3, 9));

    expect(card, findsOneWidget);
    expect(find.text('1 day at the goal out of 29'), findsOneWidget);

    await tester.tap(find.widgetWithText(FilledButton, 'Share'));
    await tester.pumpAndSettle();
    // Its statistics first, then its calendar.
    expect(find.text('Month'), findsOneWidget);
    expect(find.text('Calendar'), findsOneWidget);

    await tester.runAsync(() async {
      await tester.tap(find.text('Share the image'));
      for (var i = 0; i < 50 && shared.isEmpty; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 20));
      }
    });
    await tester.pumpAndSettle();
    expect(shared, ['protein-month-20261101.png']);

    await tester.tapAt(const Offset(200, 40));
    await tester.pumpAndSettle();
    expect(card, findsNothing);
    await disposeApp(tester, db);
  });

  testWidgets('shows over every tab, and can be swiped away', (tester) async {
    await addEntry(120, DateTime(2026, 11, 2, 8));
    await open(tester, DateTime(2026, 12, 3, 9));

    await tester.tap(find.byTooltip('History'));
    await tester.pumpAndSettle();
    expect(card, findsOneWidget);

    await tester.drag(card, const Offset(600, 0));
    await tester.pumpAndSettle();
    expect(card, findsNothing);
    expect(
      (await db.select(db.appSettings).getSingle()).monthRecapDone,
      202611,
    );
    await disposeApp(tester, db);
  });

  testWidgets('hidden, it is not offered again this month', (tester) async {
    await addEntry(120, DateTime(2026, 11, 2, 8));
    await open(tester, DateTime(2026, 12, 3, 9));

    await tester.tap(find.byTooltip('Hide the recap'));
    await tester.pumpAndSettle();

    expect(card, findsNothing);
    expect(
      (await db.select(db.appSettings).getSingle()).monthRecapDone,
      202611,
    );
    await disposeApp(tester, db);
  });

  testWidgets('not after the 10th, nor for a month without entries', (
    tester,
  ) async {
    await addEntry(120, DateTime(2026, 11, 2, 8));
    await open(tester, DateTime(2026, 12, 11, 9));
    expect(card, findsNothing);
    await disposeApp(tester, db);

    db = openTestDatabase();
    await db.settingsDao.setDailyGoal(100, now: DateTime(2026, 11, 2, 9));
    await open(tester, DateTime(2026, 12, 3, 9));
    expect(card, findsNothing);
    await disposeApp(tester, db);
  });
}
