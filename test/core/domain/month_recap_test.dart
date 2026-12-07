import 'package:flutter_test/flutter_test.dart';
import 'package:protein_calculator/core/domain/month_recap.dart';

void main() {
  test('offers the month just ended from the 1st to the 10th', () {
    expect(
      monthRecapToOffer(20261201, firstAppDayKey: 20261005),
      DateTime(2026, 11),
    );
    expect(
      monthRecapToOffer(20261210, firstAppDayKey: 20261005),
      DateTime(2026, 11),
    );
    expect(monthRecapToOffer(20261211, firstAppDayKey: 20261005), isNull);
    // December, in January.
    expect(
      monthRecapToOffer(20270104, firstAppDayKey: 20261005),
      DateTime(2026, 12),
    );
  });

  test('not before the app was used, nor once done', () {
    expect(monthRecapToOffer(20261203, firstAppDayKey: 20261201), isNull);
    expect(
      monthRecapToOffer(20261203, firstAppDayKey: 20261130),
      DateTime(2026, 11),
    );
    expect(
      monthRecapToOffer(20261203, firstAppDayKey: 20261005, done: 202611),
      isNull,
    );
    // The recap of the month before does not hide this one.
    expect(
      monthRecapToOffer(20261203, firstAppDayKey: 20261005, done: 202610),
      DateTime(2026, 11),
    );
  });

  test('keys a month by its year and number', () {
    expect(monthKeyOf(DateTime(2026, 11)), 202611);
    expect(monthKeyOf(DateTime(2027)), 202701);
  });
}
