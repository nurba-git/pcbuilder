import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../l10n/tr.dart';
import '../models/product.dart';
import '../models/user_preferences.dart';
import '../providers/auth_provider.dart';
import '../screens/auth_screen.dart';
import '../screens/budget_optimizer_screen.dart';
import '../screens/catalog_screen.dart';
import '../screens/compare_builds_screen.dart';
import '../screens/favorites_screen.dart';
import '../screens/game_builder_screen.dart';
import '../screens/home_screen.dart';
import '../screens/my_build_screen.dart';
import '../screens/product_details_screen.dart';
import '../screens/saved_build_details_screen.dart';
import '../screens/saved_builds_screen.dart';
import '../screens/service_screen.dart';
import '../screens/settings_screen.dart';
import '../screens/smart_builder_screen.dart';
import '../widgets/error_widget.dart';
import '../widgets/main_shell.dart';

/// Route paths in one place, so screens never hard-code strings.
class AppRoutes {
  AppRoutes._();

  /// Registration / log in, shown until the user is logged in.
  static const auth = '/auth';

  // Bottom navigation tabs.
  static const home = '/home';
  static const catalog = '/catalog';
  static const myBuild = '/build';
  static const savedBuilds = '/saved-builds';

  // Secondary screens.
  static const favorites = '/favorites';
  static const settings = '/settings';
  static const smartBuilder = '/smart-builder';
  static const gameBuilder = '/game-builder';
  static const optimize = '/optimize';
  static const compare = '/compare';
  static const serviceRequests = '/requests';

  static String product(String id) => '/product/${Uri.encodeComponent(id)}';
  static String savedBuild(String id) => '$savedBuilds/${Uri.encodeComponent(id)}';
  static String requestAssembly(String buildId) => '/request-assembly/${Uri.encodeComponent(buildId)}';
  static String serviceRequest(String id) => '$serviceRequests/${Uri.encodeComponent(id)}';
  static String passport(String code) => '/passport/${Uri.encodeComponent(code)}';
  static String catalogFor(ComponentCategory category) => '$catalog?category=${category.apiName}';
  static String compareBuilds(String a, [String? b]) => b == null ? '$compare?a=$a' : '$compare?a=$a&b=$b';
}

final GlobalKey<NavigatorState> _rootKey = GlobalKey<NavigatorState>(debugLabel: 'root');

GoRoute _page(String path, Widget Function(GoRouterState state) builder) =>
    GoRoute(parentNavigatorKey: _rootKey, path: path, builder: (context, state) => builder(state));

/// GoRouter configuration.
///
/// Deep links: `narxoz://store/product/cpu_001` arrives as the path
/// `/product/cpu_001` (host "store" is the URI authority) or, on some
/// platforms, as `/store/product/cpu_001`. Both open the details screen;
/// unknown IDs show a friendly "not found" state instead of crashing.
/// `narxoz://service/passport/<code>` (the passport link from PCService) opens the
/// Digital PC Passport in the same way.
///
/// Until the user is logged in, every page redirects to [AppRoutes.auth];
/// the requested page is kept in `from` and opened after registration.
GoRouter createRouter(AuthProvider auth) {
  return GoRouter(
    navigatorKey: _rootKey,
    initialLocation: AppRoutes.home,
    // Run redirect again after registration, log in and log out.
    refreshListenable: auth,
    redirect: (context, state) {
      final path = state.uri.path;
      if (path == '/' || path.isEmpty) return AppRoutes.home;
      // Normalise "/store/product/<id>" (deep link with host in the path).
      if (path.startsWith('/store/')) return path.substring('/store'.length);
      if (path.startsWith('/service/passport/')) return path.substring('/service'.length);

      final onAuthPage = path == AppRoutes.auth;
      if (!auth.isLoggedIn && !onAuthPage) {
        final page = Uri(path: path, query: state.uri.hasQuery ? state.uri.query : null).toString();
        return Uri(path: AppRoutes.auth, queryParameters: {'from': page}).toString();
      }
      if (auth.isLoggedIn && onAuthPage) return state.uri.queryParameters['from'] ?? AppRoutes.home;
      return null;
    },
    errorBuilder: (context, state) => Scaffold(
      appBar: AppBar(title: const TrText('Page not found')),
      body: AppErrorWidget(
        icon: Icons.link_off_rounded,
        title: 'Page not found',
        message: tr('The link "{0}" does not match any page.', [state.uri]),
        retryLabel: 'Go home',
        onRetry: () => context.go(AppRoutes.home),
      ),
    ),
    routes: [
      StatefulShellRoute.indexedStack(
        builder: (context, state, shell) => MainShell(navigationShell: shell),
        branches: [
          StatefulShellBranch(
            routes: [GoRoute(path: AppRoutes.home, builder: (context, state) => const HomeScreen())],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: AppRoutes.catalog,
                builder: (context, state) => CatalogScreen(
                  initialCategory: ComponentCategory.fromApi(state.uri.queryParameters['category']),
                  initialQuery: state.uri.queryParameters['q'],
                ),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [GoRoute(path: AppRoutes.myBuild, builder: (context, state) => const MyBuildScreen())],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: AppRoutes.savedBuilds,
                builder: (context, state) => const SavedBuildsScreen(),
                routes: [
                  GoRoute(
                    parentNavigatorKey: _rootKey,
                    path: ':id',
                    builder: (context, state) => SavedBuildDetailsScreen(buildId: state.pathParameters['id'] ?? ''),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
      _page(AppRoutes.auth, (state) => const AuthScreen()),
      _page(
        '/product/:id',
        (state) => ProductDetailsScreen(
          productId: state.pathParameters['id'] ?? '',
          heroTag: state.extra is String ? state.extra as String : null,
        ),
      ),
      _page(
        AppRoutes.smartBuilder,
        (state) => SmartBuilderScreen(
          initialPreferences: state.extra is UserPreferences ? state.extra as UserPreferences : null,
        ),
      ),
      _page(AppRoutes.gameBuilder, (state) => const GameBuilderScreen()),
      _page(AppRoutes.optimize, (state) => const BudgetOptimizerScreen()),
      _page(AppRoutes.favorites, (state) => const FavoritesScreen()),
      _page(AppRoutes.settings, (state) => const SettingsScreen()),
      _page(AppRoutes.serviceRequests, (state) => const ServiceRequestsScreen()),
      _page(
        '${AppRoutes.serviceRequests}/:id',
        (state) => ServiceRequestScreen(key: state.pageKey, requestId: state.pathParameters['id'] ?? ''),
      ),
      _page('/request-assembly/:id', (state) => RequestAssemblyScreen(buildId: state.pathParameters['id'] ?? '')),
      _page(
        '/passport/:code',
        (state) => PassportScreen(key: ValueKey(state.uri.path), code: state.pathParameters['code'] ?? ''),
      ),
      _page(
        AppRoutes.compare,
        (state) =>
            CompareBuildsScreen(firstId: state.uri.queryParameters['a'], secondId: state.uri.queryParameters['b']),
      ),
    ],
  );
}
