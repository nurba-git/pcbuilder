import 'package:flutter/foundation.dart';

import '../services/storage_service.dart';

/// Optional private-profile PIN that protects the Saved Builds screen.
///
/// The PIN is stored ONLY in flutter_secure_storage (Android Keystore /
/// iOS Keychain), never in shared_preferences.
class SecurityProvider extends ChangeNotifier {
  SecurityProvider({required StorageService storage}) : _storage = storage;

  final StorageService _storage;

  bool _hasPin = false;
  bool _unlocked = false;

  bool get hasPin => _hasPin;

  /// Unlocked for the current app session (locks again after restart).
  bool get isUnlocked => !_hasPin || _unlocked;

  Future<void> init() async {
    _hasPin = await _storage.hasPin();
    notifyListeners();
  }

  static bool isValidPin(String pin) => RegExp(r'^\d{4}$').hasMatch(pin);

  Future<void> setPin(String pin) async {
    if (!isValidPin(pin)) throw ArgumentError('PIN must be 4 digits');
    await _storage.savePin(pin);
    _hasPin = true;
    _unlocked = true;
    notifyListeners();
  }

  Future<bool> unlock(String pin) async {
    final ok = await _storage.verifyPin(pin);
    if (ok) {
      _unlocked = true;
      notifyListeners();
    }
    return ok;
  }

  Future<void> removePin() async {
    await _storage.deletePin();
    _hasPin = false;
    _unlocked = false;
    notifyListeners();
  }

  void lock() {
    _unlocked = false;
    notifyListeners();
  }
}
