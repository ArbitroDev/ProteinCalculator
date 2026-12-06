import 'package:drift/drift.dart';
import 'package:protein_calculator/core/database/app_database.dart';
import 'package:protein_calculator/core/database/products_dao.dart';
import 'package:protein_calculator/core/database/protein_amounts.dart';
import 'package:protein_calculator/core/database/tables.dart';
import 'package:protein_calculator/core/domain/product_kind.dart';
import 'package:protein_calculator/core/domain/product_name.dart';
import 'package:protein_calculator/core/domain/protein_amount.dart';

part 'recipes_dao.g.dart';

/// Recipes: products of [ProductKind.recipe] and their ingredients.
@DriftAccessor(tables: [Products, RecipeIngredients])
class RecipesDao extends DatabaseAccessor<AppDatabase> with _$RecipesDaoMixin {
  RecipesDao(super.attachedDatabase);

  /// Ingredients of the recipe [recipeId], in their order.
  Future<List<RecipeIngredient>> getIngredients(int recipeId) =>
      (select(recipeIngredients)
            ..where((i) => i.recipeId.equals(recipeId))
            ..orderBy([(i) => OrderingTerm.asc(i.position)]))
          .get();

  /// Saves the recipe [id], or a new one when null, with the [amount] of
  /// one of its [parts] and its [ingredients], which replace the former
  /// ones. Returns its id, or null if the recipe [id] no longer exists,
  /// deleted meanwhile: then nothing is saved.
  ///
  /// Throws [DuplicateProductNameException] if the name is already used.
  Future<int?> saveRecipe({
    int? id,
    required String name,
    required int parts,
    double? cookedGrams,
    required ProteinAmount amount,
    required List<RecipeIngredientsCompanion> ingredients,
    required DateTime now,
  }) {
    final columns = amountColumns(amount);
    final products = attachedDatabase.productsDao;
    return transaction(() async {
      if (await products.isNameTaken(name, exceptId: id)) {
        throw DuplicateProductNameException(name);
      }
      final values = ProductsCompanion(
        name: Value(name.trim()),
        nameKey: Value(productNameKey(name)),
        mode: Value(columns.mode),
        proteinGrams: Value(columns.directGrams),
        consumedGrams: Value(columns.consumedGrams),
        proteinPerReference: Value(columns.proteinPerReference),
        referenceGrams: Value(columns.referenceGrams),
        unit: Value(columns.unit),
        kind: const Value(ProductKind.recipe),
        recipeParts: Value(parts),
        recipeCookedGrams: Value(cookedGrams),
      );
      if (id != null) {
        final updated =
            await (update(this.products)..where(
                  (p) =>
                      p.id.equals(id) & p.kind.equalsValue(ProductKind.recipe),
                ))
                .write(values);
        // Deleted meanwhile: nothing to save its ingredients with.
        if (updated == 0) return null;
      }
      final recipeId =
          id ??
          await into(this.products)
              .insert(values.copyWith(createdAt: Value(now)));
      await (delete(
        recipeIngredients,
      )..where((i) => i.recipeId.equals(recipeId))).go();
      for (final (position, ingredient) in ingredients.indexed) {
        await into(recipeIngredients).insert(
          ingredient.copyWith(
            id: const Value.absent(),
            recipeId: Value(recipeId),
            position: Value(position),
          ),
        );
      }
      // Entries made before with its name count as uses.
      await attachedDatabase.refreshUses(productNameKey(name));
      return recipeId;
    });
  }
}
