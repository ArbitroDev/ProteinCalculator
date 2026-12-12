import 'package:drift/drift.dart';
import 'package:food_data/product_name.dart';
import 'package:protein_calculator/core/database/app_database.dart';
import 'package:protein_calculator/core/database/entries_dao.dart';
import 'package:protein_calculator/core/database/products_dao.dart';
import 'package:protein_calculator/core/database/protein_amounts.dart';
import 'package:protein_calculator/core/database/tables.dart';
import 'package:protein_calculator/core/domain/portions.dart';
import 'package:protein_calculator/core/domain/product_kind.dart';
import 'package:protein_calculator/core/domain/protein_amount.dart';
import 'package:protein_calculator/core/domain/recipe_calc.dart';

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

  /// Copy of [recipe] for an entry of [amount] made from it: the parts of it
  /// [amount] is, or a weight of it when [amount] is of its protein content
  /// for another weight. Null when [amount] is not of this recipe, or when
  /// [recipe] is not one.
  Future<EntryRecipe?> entryRecipeOf(
    Product recipe,
    ProteinAmount amount,
  ) async {
    if (recipe.kind != ProductKind.recipe) return null;
    final rows = await getIngredients(recipe.id);
    if (rows.isEmpty) return null;
    final totals = computeRecipe(
      [for (final row in rows) row.values],
      parts: recipe.recipeParts ?? 1,
      cookedGrams: recipe.recipeCookedGrams,
    );
    int? eaten;
    for (var parts = 1; parts <= maxPortions; parts++) {
      if (recipeEntryAmount(totals, parts) == amount) {
        eaten = parts;
        break;
      }
    }
    if (eaten == null) {
      final part = recipeAmount(totals);
      final byWeight =
          amount is PerQuantityAmount &&
          part is PerQuantityAmount &&
          amount.proteinPerReference == part.proteinPerReference &&
          amount.referenceGrams == part.referenceGrams &&
          amount.unit == part.unit;
      if (!byWeight) return null;
    }
    return EntryRecipe(
      parts: totals.parts,
      cookedGrams: recipe.recipeCookedGrams,
      eatenParts: eaten,
      creatineDoses: recipe.creatineDoses,
      ingredients: [for (final row in rows) entryIngredientOf(row)],
    );
  }

  /// Saves the recipe [id], or a new one when null, with the [amount] and
  /// the [creatineDoses] of one of its [parts] and its [ingredients], which
  /// replace the former ones. Returns its id, or null if the recipe [id] no longer exists,
  /// deleted meanwhile: then nothing is saved.
  ///
  /// Throws [DuplicateProductNameException] if the name is already used.
  Future<int?> saveRecipe({
    int? id,
    required String name,
    required int parts,
    double? cookedGrams,
    required ProteinAmount amount,
    int creatineDoses = 0,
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
        creatineDoses: Value(creatineDoses),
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

/// Values of [row] as an ingredient of an entry, see [EntryRecipe].
EntryIngredientsCompanion entryIngredientOf(IngredientRow row) =>
    EntryIngredientsCompanion.insert(
      entryId: 0,
      position: row.position,
      source: row.source,
      name: row.name,
      mode: row.mode,
      proteinGrams: Value(row.proteinGrams),
      count: Value(row.count),
      consumedGrams: Value(row.consumedGrams),
      proteinPerReference: Value(row.proteinPerReference),
      referenceGrams: Value(row.referenceGrams),
      unit: Value(row.unit),
      portionLabel: Value(row.portionLabel),
      portionGrams: Value(row.portionGrams),
      fromCiqual: Value(row.fromCiqual),
    );

/// [ingredient], of a recipe, as an ingredient of the entry [entryId], or
/// of the entry it is saved with.
EntryIngredientsCompanion entryIngredientFrom(
  RecipeIngredientsCompanion ingredient, {
  int? entryId,
}) => EntryIngredientsCompanion(
  entryId: entryId == null ? const Value.absent() : Value(entryId),
  position: ingredient.position,
  source: ingredient.source,
  name: ingredient.name,
  mode: ingredient.mode,
  proteinGrams: ingredient.proteinGrams,
  count: ingredient.count,
  consumedGrams: ingredient.consumedGrams,
  proteinPerReference: ingredient.proteinPerReference,
  referenceGrams: ingredient.referenceGrams,
  unit: ingredient.unit,
  portionLabel: ingredient.portionLabel,
  portionGrams: ingredient.portionGrams,
  fromCiqual: ingredient.fromCiqual,
);
