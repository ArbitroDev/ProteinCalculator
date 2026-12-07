import 'package:flutter_test/flutter_test.dart';
import 'package:protein_calculator/core/database/app_database.dart';
import 'package:protein_calculator/core/domain/protein_amount.dart';
import 'package:protein_calculator/core/foods/common_foods.dart';
import 'package:protein_calculator/features/entry_form/suggestions.dart';

import '../../helpers.dart';

CommonFood food(String fr, String en) => CommonFood(
  ciqualCode: fr.hashCode,
  family: 'other',
  nameFr: fr,
  nameEn: en,
  proteinPer100: 10,
  portionFr: '1 portion',
  portionEn: '1 serving',
  portionGrams: 100,
);

void main() {
  late AppDatabase db;
  final foods = [
    food('Œuf', 'Egg'),
    food('Œuf dur', 'Hard-boiled egg'),
    food('Blanc d\'œuf (cuit)', 'Egg white (cooked)'),
    food('Bœuf haché', 'Minced beef'),
    food('Lait demi-écrémé', 'Semi-skimmed milk'),
    food('Yaourt nature', 'Plain yogurt'),
    food('Yaourt nature 0 %', 'Plain fat-free yogurt'),
    food('Yaourt à la grecque nature', 'Plain Greek-style yogurt'),
  ];

  setUp(() {
    db = openTestDatabase();
    addTearDown(db.close);
  });

  Future<List<Product>> products(List<String> names) async {
    for (final name in names) {
      await db.productsDao.insertProduct(
        name: name,
        amount: const DirectAmount(10),
        createdAt: DateTime(2026, 10, 1),
      );
    }
    return db.select(db.products).get();
  }

  List<String> names(List<Suggestion> suggestions, String language) => [
    for (final s in suggestions)
      switch (s) {
        ProductSuggestion(:final product) => 'product ${product.name}',
        FoodSuggestion(:final food) => food.name(language),
      },
  ];

  test(
    'products come before foods, names starting with the text first',
    () async {
      final suggestions = matchSuggestions(
        query: 'oeuf',
        products: await products(['Œufs bio']),
        foods: foods,
        languageCode: 'fr',
      );

      expect(names(suggestions, 'fr'), [
        'product Œufs bio',
        'Œuf',
        'Œuf dur',
        'Blanc d\'œuf (cuit)',
        'Bœuf haché',
      ]);
    },
  );

  test('oeuf finds Œuf, accents and capitals ignored', () {
    final suggestions = matchSuggestions(
      query: 'OEUF D',
      products: const [],
      foods: foods,
      languageCode: 'fr',
    );

    expect(names(suggestions, 'fr'), ['Œuf dur']);
  });

  test('a product hides the food of the same name', () async {
    final suggestions = matchSuggestions(
      query: 'oeuf',
      products: await products(['oeuf']),
      foods: foods,
      languageCode: 'fr',
    );

    expect(names(suggestions, 'fr'), [
      'product oeuf',
      'Œuf dur',
      'Blanc d\'œuf (cuit)',
      'Bœuf haché',
    ]);
  });

  test('at most six suggestions', () async {
    final suggestions = matchSuggestions(
      query: 'a',
      products: await products(['Avoine', 'Amandes']),
      foods: foods,
      languageCode: 'fr',
    );

    expect(suggestions, hasLength(maxSuggestions));
    expect(suggestions.take(2), everyElement(isA<ProductSuggestion>()));
  });

  test('English names in English', () {
    final suggestions = matchSuggestions(
      query: 'egg',
      products: const [],
      foods: foods,
      languageCode: 'en',
    );

    expect(names(suggestions, 'en'), [
      'Egg',
      'Egg white (cooked)',
      'Hard-boiled egg',
    ]);
  });

  test('nothing for an empty text', () {
    expect(
      matchSuggestions(
        query: '  ',
        products: const [],
        foods: foods,
        languageCode: 'fr',
      ),
      isEmpty,
    );
  });

  test('the ingredients of a recipe are never recipes', () async {
    await db.recipesDao.saveRecipe(
      name: 'Omelette',
      parts: 1,
      amount: const DirectAmount(20),
      ingredients: const [],
      now: DateTime(2026, 10, 1),
    );
    final all = await db.select(db.products).get();

    expect(
      matchSuggestions(
        query: 'omel',
        products: all,
        foods: foods,
        languageCode: 'fr',
      ),
      hasLength(1),
    );
    expect(
      matchSuggestions(
        query: 'omel',
        products: all,
        foods: foods,
        languageCode: 'fr',
        includeRecipes: false,
      ),
      isEmpty,
    );
  });

  test('the ingredients of a recipe leave out creatine alone', () async {
    await db.productsDao.insertProduct(
      name: 'Créatine',
      amount: const DirectAmount(0),
      createdAt: DateTime(2026, 10, 1),
      creatineDoses: 1,
    );
    final all = await products(['Crème']);

    final suggestions = matchSuggestions(
      query: 'cr',
      products: all,
      foods: const [],
      languageCode: 'fr',
      includeRecipes: false,
    );

    expect(names(suggestions, 'fr'), ['product Crème']);
  });
}
