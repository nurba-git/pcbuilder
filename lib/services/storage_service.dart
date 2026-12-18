import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/pc_build.dart';
import '../models/product.dart';
import '../models/user_account.dart';
import '../utils/constants.dart';

/// Single place for all local persistence.
///
/// * shared_preferences + jsonEncode/jsonDecode for regular app data.
/// * flutter_secure_storage (Android Keystore / iOS Keychain) for the
///   account and the private profile PIN.
class StorageService {
  StorageService(this._prefs, {FlutterSecureStorage? secureStorage})
    : _secure = secureStorage ?? const FlutterSecureStorage();

  final SharedPreferences _prefs;
  final FlutterSecureStorage _secure;

  static Future<StorageService> create() async {
    final prefs = await SharedPreferences.getInstance();
    return StorageService(prefs);
  }

  // ------------------------------------------------------------- Theme
  ThemeMode loadThemeMode() {
    switch (_prefs.getString(StorageKeys.themeMode)) {
      case 'light':
        return ThemeMode.light;
      case 'system':
        return ThemeMode.system;
      default:
        return ThemeMode.dark; // PCBuilder is dark-first.
    }
  }

  Future<void> saveThemeMode(ThemeMode mode) => _prefs.setString(StorageKeys.themeMode, mode.name);

  // ------------------------------------------------------------ Language
  /// "en", "ru", "kk", or null when the app follows the phone.
  String? loadLanguage() => _prefs.getString(StorageKeys.language);

  Future<void> saveLanguage(String? code) =>
      code == null ? _prefs.remove(StorageKeys.language) : _prefs.setString(StorageKeys.language, code);

  // --------------------------------------------------------- Favorites
  List<Product> loadFavorites() => _decodeList(StorageKeys.favorites, Product.fromJson);

  Future<void> saveFavorites(List<Product> items) =>
      _prefs.setString(StorageKeys.favorites, jsonEncode(items.map((p) => p.toJson()).toList()));

  // ------------------------------------------------------ Current build
  PcBuild? loadCurrentBuild() {
    final raw = _prefs.getString(StorageKeys.currentBuild);
    if (raw == null) return null;
    try {
      return PcBuild.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    } catch (_) {
      return null; // Corrupted data: start with an empty build.
    }
  }

  Future<void> saveCurrentBuild(PcBuild build) =>
      _prefs.setString(StorageKeys.currentBuild, jsonEncode(build.toJson()));

  // -------------------------------------------------------- Saved builds
  List<PcBuild> loadSavedBuilds() => _decodeList(StorageKeys.savedBuilds, PcBuild.fromJson);

  Future<void> saveSavedBuilds(List<PcBuild> builds) =>
      _prefs.setString(StorageKeys.savedBuilds, jsonEncode(builds.map((b) => b.toJson()).toList()));

  // -------------------------------------------------------------- Budget
  double? loadBudget() => _prefs.getDouble(StorageKeys.budget);

  Future<void> saveBudget(double? budget) =>
      budget == null ? _prefs.remove(StorageKeys.budget) : _prefs.setDouble(StorageKeys.budget, budget);

  // ------------------------------------------------------ Catalog cache
  List<Product> loadCachedCatalog() => _decodeList(StorageKeys.cachedCatalog, Product.fromJson);

  DateTime? loadCatalogCacheTime() {
    final ms = _prefs.getInt(StorageKeys.cachedCatalogTime);
    return ms == null ? null : DateTime.fromMillisecondsSinceEpoch(ms);
  }

  Future<void> saveCatalogCache(List<Product> products) async {
    await _prefs.setString(StorageKeys.cachedCatalog, jsonEncode(products.map((p) => p.toJson()).toList()));
    await _prefs.setInt(StorageKeys.cachedCatalogTime, DateTime.now().millisecondsSinceEpoch);
  }

  Future<void> clearCatalogCache() async {
    await _prefs.remove(StorageKeys.cachedCatalog);
    await _prefs.remove(StorageKeys.cachedCatalogTime);
  }

  // -------------------------------------------- Account (secure storage)
  Future<UserAccount?> loadAccount() async {
    try {
      final raw = await _secure.read(key: StorageKeys.account);
      return raw == null ? null : UserAccount.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    } catch (_) {
      return null; // Unreadable data: ask the user to register again.
    }
  }

  Future<void> saveAccount(UserAccount account) =>
      _secure.write(key: StorageKeys.account, value: jsonEncode(account.toJson()));

  bool loadLoggedIn() => _prefs.getBool(StorageKeys.loggedIn) ?? false;

  Future<void> saveLoggedIn(bool value) => _prefs.setBool(StorageKeys.loggedIn, value);

  // ------------------------------- Service center tokens (secure storage)
  Future<Map<String, dynamic>?> loadServiceSession() async {
    try {
      final raw = await _secure.read(key: StorageKeys.serviceSession);
      return raw == null ? null : jsonDecode(raw) as Map<String, dynamic>;
    } catch (_) {
      return null; // Unreadable data: sign in again.
    }
  }

  Future<void> saveServiceSession(Map<String, dynamic>? session) => session == null
      ? _secure.delete(key: StorageKeys.serviceSession)
      : _secure.write(key: StorageKeys.serviceSession, value: jsonEncode(session));

  // ------------------------------------------------ Secure storage (PIN)
  Future<bool> hasPin() async {
    try {
      return (await _secure.read(key: StorageKeys.profilePin)) != null;
    } catch (_) {
      return false;
    }
  }

  Future<bool> verifyPin(String pin) async {
    try {
      return await _secure.read(key: StorageKeys.profilePin) == pin;
    } catch (_) {
      return false;
    }
  }

  Future<void> savePin(String pin) => _secure.write(key: StorageKeys.profilePin, value: pin);

  Future<void> deletePin() => _secure.delete(key: StorageKeys.profilePin);

  // -------------------------------------------------------------- Helpers
  List<T> _decodeList<T>(String key, T Function(Map<String, dynamic>) fromJson) {
    final raw = _prefs.getString(key);
    if (raw == null) return [];
    try {
      final list = jsonDecode(raw) as List;
      final result = <T>[];
      for (final item in list) {
        try {
          result.add(fromJson(Map<String, dynamic>.from(item as Map)));
        } catch (_) {
          // Skip a single corrupted entry.
        }
      }
      return result;
    } catch (_) {
      return [];
    }
  }
}
