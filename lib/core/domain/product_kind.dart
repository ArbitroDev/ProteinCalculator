/// What a saved product is.
enum ProductKind {
  /// A food, typed or scanned.
  product,

  /// A dish or a meal made of ingredients, see `RecipeIngredients`, whose
  /// values are those of one part.
  recipe,
}
