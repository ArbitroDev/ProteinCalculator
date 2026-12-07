import 'package:food_data/food_facts.dart';
import 'package:protein_calculator/core/database/app_database.dart';

/// What Open Food Facts said of a product, as saved on the phone.
extension FoodFactsScan on FoodFacts {
  /// These values, as saved for [barcode].
  ScannedProduct toScan(
    String barcode, {
    required DateTime fetchedAt,
    required DateTime scannedAt,
  }) => ScannedProduct(
    barcode: barcode,
    name: name,
    brands: brands,
    proteinPer100: proteinPer100,
    servingQuantity: servingQuantity,
    unit: unit,
    fetchedAt: fetchedAt,
    scannedAt: scannedAt,
  );
}

extension ScannedProductFacts on ScannedProduct {
  /// What Open Food Facts said of this product.
  FoodFacts toFoodFacts() => FoodFacts(
    name: name,
    brands: brands,
    proteinPer100: proteinPer100,
    servingQuantity: servingQuantity,
    unit: unit,
  );
}
