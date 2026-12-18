import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import 'l10n/tr.dart';
import 'providers/auth_provider.dart';
import 'providers/build_provider.dart';
import 'providers/favorites_provider.dart';
import 'providers/language_provider.dart';
import 'providers/product_provider.dart';
import 'providers/saved_builds_provider.dart';
import 'providers/security_provider.dart';
import 'providers/service_provider.dart';
import 'providers/theme_provider.dart';
import 'routes/app_router.dart';
import 'services/api_service.dart';
import 'services/service_center_api.dart';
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
    this.serviceApi,
  });

  final StorageService storage;

  /// Loaded in main(), before the first frame.
  final AuthProvider auth;
  final ApiService api;
  final ThemeMode initialTheme;

  /// Replaced in tests; by default it uses the address from [ServiceConfig].
  final ServiceCenterApi? serviceApi;

  @override
  State<PcBuilderApp> createState() => _PcBuilderAppState();
}

class _PcBuilderAppState extends State<PcBuilderApp> {
  // Created once so hot reload / rebuilds keep the navigation stack.
  late final GoRouter _router = createRouter(widget.auth);

  // Providers are created once here (not in build) so the catalog listener
  // below can connect them.
  late final ThemeProvider _theme;
  late final LanguageProvider _language;
  late final ProductProvider _products;
  late final BuildProvider _build;
  late final SavedBuildsProvider _saved;
  late final FavoritesProvider _favorites;
  late final SecurityProvider _security;
  late final ServiceProvider _service;
  int _syncedVersion = 0;

  @override
  void initState() {
    super.initState();
    final storage = widget.storage;
    _theme = ThemeProvider(storage: storage, initialMode: widget.initialTheme);
    _language = LanguageProvider(storage: storage);
    _build = BuildProvider(storage: storage);
    _saved = SavedBuildsProvider(storage: storage);
    _favorites = FavoritesProvider(storage: storage);
    _security = SecurityProvider(storage: storage)..init();
    _service = ServiceProvider(api: widget.serviceApi ?? ServiceCenterApi(storage: storage))..init();
    _products = ProductProvider(api: widget.api, storage: storage);
    // Assign first: init() notifies listeners right away.
    _products.addListener(_syncStoredProducts);
    _products.init();
    _language.addListener(() {
      currentLanguage = _language.language;
      _build.retranslate();
    });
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
    for (final p in [_theme, _language, _products, _build, _saved, _favorites, _security, _service]) {
      p.dispose();
    }
    _router.dispose();
    widget.auth.dispose();
    widget.api.dispose();
    _service.api.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider.value(value: widget.auth),
        ChangeNotifierProvider.value(value: _theme),
        ChangeNotifierProvider.value(value: _language),
        ChangeNotifierProvider.value(value: _products),
        ChangeNotifierProvider.value(value: _build),
        ChangeNotifierProvider.value(value: _saved),
        ChangeNotifierProvider.value(value: _favorites),
        ChangeNotifierProvider.value(value: _security),
        ChangeNotifierProvider.value(value: _service),
      ],
      child: Builder(
        builder: (context) {
          // watch: rebuild the whole app when the theme changes.
          final themeMode = context.watch<ThemeProvider>().mode;
          final language = context.watch<LanguageProvider>().language;
          currentLanguage = language;
          return MaterialApp.router(
            title: AppInfo.name,
            debugShowCheckedModeBanner: false,
            theme: AppTheme.light,
            darkTheme: AppTheme.dark,
            themeMode: themeMode,
            locale: language.locale,
            supportedLocales: [for (final l in AppLanguage.values) l.locale],
            localizationsDelegates: GlobalMaterialLocalizations.delegates,
            // A new key builds every page again, so all texts change at once.
            builder: (context, child) => KeyedSubtree(key: ValueKey(language), child: child!),
            routerConfig: _router,
          );
        },
      ),
    );
  }
}
