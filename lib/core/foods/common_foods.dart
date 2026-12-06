import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:protein_calculator/core/domain/quantity_unit.dart';

/// Asset listing the common foods offered in the suggestions of the entry
/// form, with the protein of the Ciqual table of the Anses.
const commonFoodsAsset = 'assets/foods/common_foods.json';

/// A food offered without being saved as a product: protein per 100 g from
/// the Ciqual table, and a typical portion.
class CommonFood {
  const CommonFood({
    required this.ciqualCode,
    required this.family,
    required this.nameFr,
    required this.nameEn,
    required this.proteinPer100,
    required this.portionFr,
    required this.portionEn,
    required this.portionGrams,
    this.unit = QuantityUnit.grams,
  });

  /// Code of the food in the Ciqual table, to check its value.
  final int ciqualCode;

  /// Family of the food, such as `eggs` or `dairy`.
  final String family;
  final String nameFr;
  final String nameEn;

  /// Grams of protein per 100 g, or per 100 ml for drinks: Ciqual gives
  /// them per 100 g, which differs little for milk or a soy drink.
  final double proteinPer100;

  /// Typical portion, such as "1 œuf moyen", and its quantity in [unit]:
  /// estimates of the app, not Ciqual values.
  final String portionFr;
  final String portionEn;
  final double portionGrams;

  /// Unit of the quantities: grams, or milliliters for drinks.
  final QuantityUnit unit;

  /// Name in the language of [languageCode], English unless French.
  String name(String languageCode) => languageCode == 'fr' ? nameFr : nameEn;

  /// Portion in the language of [languageCode], English unless French.
  String portion(String languageCode) =>
      languageCode == 'fr' ? portionFr : portionEn;
}

/// Common foods of [json], the content of [commonFoodsAsset]. Throws a
/// [FormatException] when a field is missing or of another type.
///
/// A food weighed with its bones or shell keeps the code of the food without
/// them, and tells in `edible` the share of it eaten: its protein is the one
/// of the Ciqual table times this share.
List<CommonFood> parseCommonFoods(String json) {
  final decoded = jsonDecode(json);
  if (decoded is! List) throw const FormatException('Not a list of foods');
  return [
    for (final item in decoded)
      switch (item) {
        {
          'ciqual': final int code,
          'family': final String family,
          'name': {'fr': final String nameFr, 'en': final String nameEn},
          'protein': final num protein,
          'portion': {
            'fr': final String portionFr,
            'en': final String portionEn,
            'grams': final num grams,
          },
        }
            when protein > 0 && grams > 0 && _unit(item['unit']) != null =>
          CommonFood(
            ciqualCode: code,
            family: family,
            nameFr: nameFr,
            nameEn: nameEn,
            proteinPer100: protein.toDouble(),
            portionFr: portionFr,
            portionEn: portionEn,
            portionGrams: grams.toDouble(),
            unit: _unit(item['unit'])!,
          ),
        _ => throw FormatException('Invalid food', item),
      },
  ];
}

/// Unit of a food: grams when absent, milliliters for `ml`; null otherwise.
QuantityUnit? _unit(Object? value) => switch (value) {
  null => QuantityUnit.grams,
  'ml' => QuantityUnit.milliliters,
  _ => null,
};

/// The common foods, read once from [commonFoodsAsset].
final commonFoodsProvider = FutureProvider<List<CommonFood>>(
  (ref) async =>
      parseCommonFoods(await rootBundle.loadString(commonFoodsAsset)),
);
