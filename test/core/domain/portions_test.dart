import 'package:flutter_test/flutter_test.dart';
import 'package:protein_calculator/core/domain/portions.dart';

void main() {
  test('steps to the next whole number from a count typed in grams', () {
    expect(stepPortions(1.4, up: true), 2);
    expect(stepPortions(1.4, up: false), 1);
  });

  test('steps by one from a whole number', () {
    expect(stepPortions(2, up: true), 3);
    expect(stepPortions(2, up: false), 1);
  });

  test('tolerates the rounding of a count computed from grams', () {
    expect(stepPortions(3 - 1e-12, up: true), 4);
    expect(stepPortions(3 + 1e-12, up: false), 2);
  });

  test('stays between 1 and the most portions', () {
    expect(stepPortions(1, up: false), 1);
    expect(stepPortions(0.4, up: false), 1);
    expect(stepPortions(maxPortions.toDouble(), up: true), maxPortions);
  });

  test('the portions stay under the largest quantity of the forms', () {
    expect(maxPortionsOf(50), maxPortions);
    expect(maxPortionsOf(500), 19);
    expect(maxPortionsOf(600), 16);
    expect(maxPortionsOf(9999), 1);
  });
}
