import 'package:flutter/foundation.dart';

import '../models/user_account.dart';
import '../services/storage_service.dart';

/// Registration, log in and log out.
///
/// The account lives in flutter_secure_storage on this device (the project
/// has no account server). GoRouter listens to this provider and shows the
/// registration screen while nobody is logged in.
class AuthProvider extends ChangeNotifier {
  AuthProvider({required StorageService storage, UserAccount? account, bool loggedIn = false})
    : _storage = storage,
      _account = account,
      _loggedIn = loggedIn;

  /// Reads the saved account before runApp(), so the first screen is right.
  static Future<AuthProvider> load(StorageService storage) async =>
      AuthProvider(storage: storage, account: await storage.loadAccount(), loggedIn: storage.loadLoggedIn());

  final StorageService _storage;
  UserAccount? _account;
  bool _loggedIn;

  UserAccount? get account => _account;
  bool get hasAccount => _account != null;
  bool get isLoggedIn => _loggedIn && _account != null;

  Future<void> register({required String name, required String email, required String password}) async {
    final account = UserAccount.create(name: name, email: email, password: password);
    await _storage.saveAccount(account);
    await _storage.saveLoggedIn(true);
    _account = account;
    _loggedIn = true;
    notifyListeners();
  }

  /// Returns false when the email or password is wrong.
  Future<bool> login({required String email, required String password}) async {
    final account = _account;
    if (account == null || !account.matches(email, password)) return false;
    await _storage.saveLoggedIn(true);
    _loggedIn = true;
    notifyListeners();
    return true;
  }

  Future<void> logout() async {
    await _storage.saveLoggedIn(false);
    _loggedIn = false;
    notifyListeners();
  }

  // -------------------------------------------------- Form validation
  static String? validateName(String? value) =>
      (value ?? '').trim().length < 2 ? 'Enter your name (at least 2 characters)' : null;

  static String? validateEmail(String? value) =>
      RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]{2,}$').hasMatch((value ?? '').trim()) ? null : 'Enter a valid email';

  static String? validatePassword(String? value) =>
      (value ?? '').length < 6 ? 'Password must be at least 6 characters' : null;
}
