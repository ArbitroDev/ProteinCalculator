import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:protein_calculator/core/domain/product_name.dart';
import 'package:protein_calculator/core/domain/quantity_unit.dart';
import 'package:protein_calculator/core/foods/common_foods.dart';

void main() {
  test('the bundled list parses', () {
    final foods = parseCommonFoods(File(commonFoodsAsset).readAsStringSync());

    expect(foods, hasLength(1159));
    // Foods weighed with their bones or shell share the code of the food
    // without them.
    expect(foods.map((f) => f.ciqualCode).toSet(), hasLength(1136));
    for (final food in foods) {
      expect(food.proteinPer100, greaterThan(0), reason: food.nameFr);
      expect(food.portionGrams, greaterThan(0), reason: food.nameFr);
      expect(isValidName(food.nameFr), isTrue, reason: food.nameFr);
      expect(isValidName(food.nameEn), isTrue, reason: food.nameEn);
      expect(isValidName(food.portionFr), isTrue, reason: food.portionFr);
      expect(isValidName(food.portionEn), isTrue, reason: food.portionEn);
    }
    for (final language in ['fr', 'en']) {
      final keys = foods.map((f) => productNameKey(f.name(language)));
      expect(keys.toSet(), hasLength(1159), reason: language);
    }
  });

  test('names and portions follow the language, English by default', () {
    final egg = parseCommonFoods(File(commonFoodsAsset).readAsStringSync())
        .first;

    expect(egg.name('fr'), 'Œuf');
    expect(egg.portion('fr'), '1 œuf moyen');
    expect(egg.name('en'), 'Egg');
    expect(egg.name('de'), 'Egg');
    expect(egg.portionGrams, 50);
    expect(egg.proteinPer100, 12.7);
  });

  test('drinks count in milliliters, by the glass', () {
    final foods = parseCommonFoods(File(commonFoodsAsset).readAsStringSync());
    final milk = foods.firstWhere((f) => f.nameFr == 'Lait demi-écrémé');

    expect(milk.unit, QuantityUnit.milliliters);
    expect(milk.portionGrams, 200);
    expect(
      foods.where((f) => f.unit == QuantityUnit.milliliters),
      hasLength(39),
    );
  });

  test('a missing field throws', () {
    final json = jsonEncode([
      {
        'ciqual': 1,
        'family': 'eggs',
        'name': {'fr': 'Œuf'},
        'protein': 12.7,
        'portion': {'fr': '1 œuf', 'en': '1 egg', 'grams': 50},
      },
    ]);

    expect(() => parseCommonFoods(json), throwsFormatException);
  });

  test('a protein of zero throws', () {
    final json = jsonEncode([
      {
        'ciqual': 1,
        'family': 'eggs',
        'name': {'fr': 'Œuf', 'en': 'Egg'},
        'protein': 0,
        'portion': {'fr': '1 œuf', 'en': '1 egg', 'grams': 50},
      },
    ]);

    expect(() => parseCommonFoods(json), throwsFormatException);
  });
}
