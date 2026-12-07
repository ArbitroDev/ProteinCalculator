import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:food_data/common_foods.dart';
import 'package:food_data/product_name.dart';
import 'package:protein_calculator/core/database/app_database.dart';
import 'package:protein_calculator/core/database/protein_amounts.dart';
import 'package:protein_calculator/core/domain/product_kind.dart';
import 'package:protein_calculator/core/domain/protein_amount.dart';
import 'package:protein_calculator/core/foods/common_foods_provider.dart';
import 'package:protein_calculator/core/providers.dart';

/// Most suggestions shown under the name field.
const maxSuggestions = 6;

/// A suggestion under the name field: a product of the user, or a common
/// food.
sealed class Suggestion {
  const Suggestion();
}

final class ProductSuggestion extends Suggestion {
  const ProductSuggestion(this.product);

  final Product product;
}

final class FoodSuggestion extends Suggestion {
  const FoodSuggestion(this.food);

  final CommonFood food;
}

/// Whether [product] can be an ingredient of a recipe: not a recipe, nor a
/// product of creatine alone, whose protein of zero an ingredient refuses.
bool isIngredient(Product product) =>
    product.kind != ProductKind.recipe &&
    product.amount != const DirectAmount(0);

/// Products, then common foods, whose name contains [query], names starting
/// with it first; then the most used products, and the foods by name. A food
/// with the name of a product is left out: the product of the user wins.
/// Without [includeRecipes], for the ingredients of a recipe, only the
/// products that can be one, see [isIngredient].
List<Suggestion> matchSuggestions({
  required String query,
  required List<Product> products,
  required List<CommonFood> foods,
  required String languageCode,
  bool includeRecipes = true,
}) {
  final key = productNameKey(query);
  if (key.isEmpty) return const [];
  if (!includeRecipes) {
    products = products.where(isIngredient).toList();
  }
  int prefixFirst(String a, String b) =>
      (a.startsWith(key) ? 0 : 1) - (b.startsWith(key) ? 0 : 1);

  final matchingProducts =
      products.where((p) => p.nameKey.contains(key)).toList()..sort((a, b) {
        final prefix = prefixFirst(a.nameKey, b.nameKey);
        if (prefix != 0) return prefix;
        final uses = b.useCount.compareTo(a.useCount);
        return uses != 0 ? uses : a.nameKey.compareTo(b.nameKey);
      });
  final productKeys = {for (final p in products) p.nameKey};
  final matchingFoods =
      [
            for (final food in foods)
              (key: productNameKey(food.name(languageCode)), food: food),
          ]
          .where((f) => f.key.contains(key) && !productKeys.contains(f.key))
          .toList()
        ..sort((a, b) {
          final prefix = prefixFirst(a.key, b.key);
          return prefix != 0 ? prefix : a.key.compareTo(b.key);
        });
  return [
    for (final p in matchingProducts) ProductSuggestion(p),
    for (final f in matchingFoods) FoodSuggestion(f.food),
  ].take(maxSuggestions).toList();
}

/// Suggestions for the name typed, see [matchSuggestions].
final entrySuggestionsProvider = Provider.autoDispose
    .family<List<Suggestion>, ({String query, String languageCode})>(
      (ref, args) => matchSuggestions(
        query: args.query,
        products: ref.watch(productsProvider).value ?? const [],
        foods: ref.watch(commonFoodsProvider).value ?? const [],
        languageCode: args.languageCode,
      ),
    );
