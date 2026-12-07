import 'package:barcode_scanner/scan_page.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:protein_calculator/core/app_settings.dart';
import 'package:protein_calculator/core/database/app_database.dart';
import 'package:protein_calculator/core/home_shell.dart';
import 'package:protein_calculator/features/entry_form/entry_form_page.dart';
import 'package:protein_calculator/features/entry_form/entry_form_state.dart';
import 'package:protein_calculator/features/history/day_detail_page.dart';
import 'package:protein_calculator/features/history/history_page.dart';
import 'package:protein_calculator/features/menu/info_pages.dart';
import 'package:protein_calculator/features/menu/menu_page.dart';
import 'package:protein_calculator/features/onboarding/onboarding_page.dart';
import 'package:protein_calculator/features/products/products_page.dart';
import 'package:protein_calculator/features/recipes/recipe_form_state.dart';
import 'package:protein_calculator/features/recipes/recipe_page.dart';
import 'package:protein_calculator/features/stats/stats_page.dart';
import 'package:protein_calculator/features/today/today_page.dart';

abstract final class AppRoutes {
  static const onboarding = '/onboarding';
  static const today = '/today';
  static const history = '/history';
  static const products = '/products';
  static const stats = '/stats';
  static const menu = '/menu';
  static const newEntry = '/entries/new';

  /// New entry prefilled with a product.
  static String newEntryFrom(int productId) => '$newEntry?productId=$productId';

  /// New entry prefilled with what Open Food Facts said of the product
  /// scanned with [barcode].
  static String newEntryFromScan(String barcode) =>
      '$newEntry?barcode=$barcode';

  static String editEntry(int entryId) => '/entries/$entryId';

  /// The entry [entryId], made from a recipe, edited as a recipe.
  static String editRecipeEntry(int entryId) => '/entries/$entryId/recipe';

  /// Where [entry] is edited: as a recipe when made from one.
  static String openEntry(Entry entry) => entry.recipeParts != null
      ? editRecipeEntry(entry.id)
      : editEntry(entry.id);

  static String historyDay(int dayKey) => '$history/$dayKey';

  static const dataPrivacy = '$menu/data';
  static const about = '$menu/about';

  static const newProduct = '/products/new';

  /// New product prefilled with what Open Food Facts said of the product
  /// scanned with [barcode].
  static String newProductFromScan(String barcode) =>
      '$newProduct?barcode=$barcode';

  /// New product prefilled with the values of the product [productId].
  static String copyProduct(int productId) => '$newProduct?copyOf=$productId';

  static String editProduct(int productId) => '$products/$productId';

  static const newRecipe = '/recipes/new';

  /// A new recipe made from a copy of the recipe [recipeId].
  static String copyRecipe(int recipeId) => '$newRecipe?copyOf=$recipeId';

  /// A new recipe whose parts are added to the day, saved only if chosen.
  static const newRecipeForDay = '$newRecipe?forDay=true';

  static String editRecipe(int recipeId) => '/recipes/$recipeId';

  /// Camera reading a barcode, giving it back to the page that opened it.
  static const scan = '/scan';
}

/// First page shown: the first launch screen until a daily goal is saved.
/// Overridden in `main` once the settings are read.
final initialLocationProvider = Provider<String>((ref) => AppRoutes.today);

final routerProvider = Provider<GoRouter>((ref) {
  final router = GoRouter(
    initialLocation: ref.watch(initialLocationProvider),
    // An unknown address, only possible on the web, opens the today tab.
    onException: (context, state, router) => router.go(AppRoutes.today),
    routes: [
      GoRoute(
        path: AppRoutes.onboarding,
        builder: (context, state) => const OnboardingPage(),
      ),
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) =>
            HomeShell(navigationShell: navigationShell),
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: AppRoutes.today,
                builder: (context, state) => const TodayPage(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: AppRoutes.products,
                builder: (context, state) => const ProductsPage(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: AppRoutes.history,
                builder: (context, state) => const HistoryPage(),
                routes: [
                  GoRoute(
                    path: ':dayKey',
                    redirect: (context, state) =>
                        _id(state, 'dayKey') == null ? AppRoutes.history : null,
                    builder: (context, state) =>
                        DayDetailPage(dayKey: _id(state, 'dayKey')!),
                  ),
                ],
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: AppRoutes.stats,
                builder: (context, state) => const StatsPage(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: AppRoutes.menu,
                builder: (context, state) => const MenuPage(),
                routes: [
                  GoRoute(
                    path: 'data',
                    builder: (context, state) => const DataPrivacyPage(),
                  ),
                  GoRoute(
                    path: 'about',
                    builder: (context, state) => const AboutPage(),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
      // Full screen, above the tab bar.
      GoRoute(
        path: AppRoutes.newEntry,
        builder: (context, state) => EntryFormPage(
          args: NewEntryArgs(
            productId: int.tryParse(
              state.uri.queryParameters['productId'] ?? '',
            ),
            barcode: state.uri.queryParameters['barcode'],
          ),
        ),
      ),
      GoRoute(
        path: AppRoutes.scan,
        builder: (context, state) => ScanPage(onOpenSettings: openAppSettings),
      ),
      GoRoute(
        path: AppRoutes.newProduct,
        builder: (context, state) => EntryFormPage(
          args: NewProductArgs(
            barcode: state.uri.queryParameters['barcode'],
            copyOf: int.tryParse(state.uri.queryParameters['copyOf'] ?? ''),
          ),
        ),
      ),
      GoRoute(
        path: AppRoutes.newRecipe,
        builder: (context, state) => RecipePage(
          args: NewRecipeArgs(
            copyOf: int.tryParse(state.uri.queryParameters['copyOf'] ?? ''),
            forDay: state.uri.queryParameters['forDay'] == 'true',
          ),
        ),
      ),
      GoRoute(
        path: '/recipes/:id',
        redirect: (context, state) =>
            _id(state, 'id') == null ? AppRoutes.products : null,
        builder: (context, state) =>
            RecipePage(args: EditRecipeArgs(_id(state, 'id')!)),
      ),
      GoRoute(
        path: '/products/:id',
        redirect: (context, state) =>
            _id(state, 'id') == null ? AppRoutes.products : null,
        builder: (context, state) =>
            EntryFormPage(args: EditProductArgs(_id(state, 'id')!)),
      ),
      GoRoute(
        path: '/entries/:id',
        redirect: (context, state) =>
            _id(state, 'id') == null ? AppRoutes.today : null,
        builder: (context, state) =>
            EntryFormPage(args: EditEntryArgs(_id(state, 'id')!)),
      ),
      GoRoute(
        path: '/entries/:id/recipe',
        redirect: (context, state) =>
            _id(state, 'id') == null ? AppRoutes.today : null,
        builder: (context, state) =>
            RecipePage(args: EditRecipeEntryArgs(_id(state, 'id')!)),
      ),
    ],
  );
  ref.onDispose(router.dispose);
  return router;
});

/// Number in the path parameter [name], or null if it is not one: the
/// routes redirect then, rather than fail.
int? _id(GoRouterState state, String name) =>
    int.tryParse(state.pathParameters[name] ?? '');
