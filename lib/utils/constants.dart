import 'package:flutter/material.dart';

/// App-wide constants: brand palette, API configuration and storage keys.
///
/// Screens should not read these directly for surfaces or text: use
/// `Theme.of(context).colorScheme` and `context.tokens` (see app_theme.dart)
/// so light and dark themes stay consistent.
class AppColors {
  AppColors._();

  // ---- Light theme
  static const Color lightBackground = Color(0xFFF6F7F9);
  static const Color lightSurface = Color(0xFFFFFFFF);
  static const Color lightSurfaceAlt = Color(0xFFEEF0F3);
  static const Color lightText = Color(0xFF111827);
  static const Color lightTextSecondary = Color(0xFF667085);
  static const Color lightBorder = Color(0xFFE4E7EC);
  static const Color lightAccent = Color(0xFF315CF5);

  // ---- Dark theme
  static const Color darkBackground = Color(0xFF101114);
  static const Color darkSurface = Color(0xFF181A1F);
  static const Color darkSurfaceAlt = Color(0xFF202329);
  static const Color darkText = Color(0xFFF4F5F7);
  static const Color darkTextSecondary = Color(0xFF969CA6);
  static const Color darkBorder = Color(0xFF2B2E35);
  static const Color darkAccent = Color(0xFF6485FF);

  // ---- Semantic colors: only for real statuses (compatibility, budget).
  static const Color success = Color(0xFF16A34A);
  static const Color warning = Color(0xFFD97706);
  static const Color error = Color(0xFFDC2626);
}

class ApiConfig {
  ApiConfig._();

  /// URL of the cloud-hosted component catalog (a JSON array of products).
  ///
  /// By default it points to `api/products.json` in this project's public
  /// GitHub repository, served by GitHub's CDN. It can be overridden without
  /// changing code:
  ///   flutter run --dart-define=API_URL=https://example.com/products.json
  static const String githubUser = 'nurba-git';
  static const String githubRepo = 'pcbuilder';

  static const String productsUrl = String.fromEnvironment(
    'API_URL',
    defaultValue: 'https://raw.githubusercontent.com/$githubUser/$githubRepo/main/api/products.json',
  );

  /// Optional public "anon" key, only needed when the catalog is served by
  /// Supabase REST (`/rest/v1/products`). It is a public key protected by
  /// row-level security, never a private service key.
  static const String supabaseAnonKey = String.fromEnvironment('SUPABASE_ANON_KEY');

  static const Duration timeout = Duration(seconds: 10);
}

/// Connection to the service center (the technicians' app PCService).
///
/// Both values are passed at build time:
///   flutter run --dart-define-from-file=config/service_dev.json
/// Without them the assembly request feature is hidden. The key is the
/// public "anon" key of Supabase; a service-role key must never be used.
class ServiceConfig {
  ServiceConfig._();

  static const String url = String.fromEnvironment('SERVICE_URL');
  static const String key = String.fromEnvironment('SERVICE_KEY');
}

class StorageKeys {
  StorageKeys._();

  static const String themeMode = 'theme_mode';
  static const String language = 'language';
  static const String favorites = 'favorites';
  static const String currentBuild = 'current_build';
  static const String savedBuilds = 'saved_builds';
  static const String budget = 'budget';
  static const String cachedCatalog = 'cached_catalog';
  static const String cachedCatalogTime = 'cached_catalog_time';
  static const String profilePin = 'profile_pin'; // secure storage only
  static const String account = 'account'; // secure storage only
  static const String loggedIn = 'logged_in';
  static const String serviceSession = 'service_session'; // secure storage only
}

class AppInfo {
  AppInfo._();

  static const String name = 'PCBuilder';
  static const String tagline = 'Smart PC Building Assistant';
  static const String version = '1.0.0';
  static const String developer = 'Nurbakyt Sagidulla';
  static const String university = 'Narxoz University';
  static const String deepLinkScheme = 'narxoz';
}

/// Budget presets offered in the Smart Builder (KZT).
const List<double> kBudgetPresets = [250000, 350000, 500000, 750000, 1000000];

/// Search debounce delay (bonus requirement: 300–500 ms).
const Duration kSearchDebounce = Duration(milliseconds: 400);
