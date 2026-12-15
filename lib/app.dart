import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import 'providers/auth_provider.dart';
import 'providers/build_provider.dart';
import 'providers/favorites_provider.dart';
import 'providers/product_provider.dart';
import 'providers/saved_builds_provider.dart';
import 'providers/security_provider.dart';
import 'providers/theme_provider.dart';
import 'routes/app_router.dart';
import 'services/api_service.dart';
import 'services/storage_service.dart';
import 'themes/app_theme.dart';
import 'utils/constants.dart';

/// Root widget: registers all providers and the router.
class PcBuilderApp extends StatefulWidget {
  const PcBuilderApp({
    super.key,
    required this.storage,
    required this.auth,
    required this.api,
    required this.initialTheme,
  });

  final StorageService storage;

  /// Loaded in main(), before the first frame.
  final AuthProvider auth;
  final ApiService api;
  final ThemeMode initialTheme;

  @override
  State<PcBuilderApp> createState() => _PcBuilderAppState();
}

class _PcBuilderAppState extends State<PcBuilderApp> {
  // Created once so hot reload / rebuilds keep the navigation stack.
  late final GoRouter _router = createRouter(widget.auth);

  // Providers are created once here (not in build) so the catalog listener
  // below can connect them.
  late final ThemeProvider _theme;
  late final ProductProvider _products;
  late final BuildProvider _build;
  late final SavedBuildsProvider _saved;
  late final FavoritesProvider _favorites;
  late final SecurityProvider _security;
  int _syncedVersion = 0;

  @override
  void initState() {
    super.initState();
    final storage = widget.storage;
    _theme = ThemeProvider(storage: storage, initialMode: widget.initialTheme);
    _build = BuildProvider(storage: storage);
    _saved = SavedBuildsProvider(storage: storage);
    _favorites = FavoritesProvider(storage: storage);
    _security = SecurityProvider(storage: storage)..init();
    _products = ProductProvider(api: widget.api, storage: storage);
    // Assign first: init() notifies listeners right away.
    _products.addListener(_syncStoredProducts);
    _products.init();
  }

  /// When fresh catalog data arrives, products stored in My Build, saved
  /// builds and favorites get the latest photo, price and specs.
  void _syncStoredProducts() {
    if (_products.catalogVersion == _syncedVersion) return;
    _syncedVersion = _products.catalogVersion;
    final latest = {for (final p in _products.products) p.id: p};
    _build.syncWithCatalog(latest);
    _saved.syncWithCatalog(latest);
    _favorites.syncWithCatalog(latest);
  }

  @override
  void dispose() {
    _products.removeListener(_syncStoredProducts);
    for (final p in [_theme, _products, _build, _saved, _favorites, _security]) {
      p.dispose();
    }
    _router.dispose();
    widget.auth.dispose();
    widget.api.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider.value(value: widget.auth),
        ChangeNotifierProvider.value(value: _theme),
        ChangeNotifierProvider.value(value: _products),
        ChangeNotifierProvider.value(value: _build),
        ChangeNotifierProvider.value(value: _saved),
        ChangeNotifierProvider.value(value: _favorites),
        ChangeNotifierProvider.value(value: _security),
      ],
      child: Builder(
        builder: (context) {
          // watch: rebuild the whole app when the theme changes.
          final themeMode = context.watch<ThemeProvider>().mode;
          return MaterialApp.router(
            title: AppInfo.name,
            debugShowCheckedModeBanner: false,
            theme: AppTheme.light,
            darkTheme: AppTheme.dark,
            themeMode: themeMode,
            routerConfig: _router,
          );
        },
      ),
    );
  }
}
