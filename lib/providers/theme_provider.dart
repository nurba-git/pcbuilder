import 'package:flutter/material.dart';

import '../services/storage_service.dart';

/// Dark / light theme. The saved value is read in main() BEFORE runApp(),
/// so the first frame already has the right theme (no flash).
class ThemeProvider extends ChangeNotifier {
  ThemeProvider({required StorageService storage, required ThemeMode initialMode})
    : _storage = storage,
      _mode = initialMode;

  final StorageService _storage;
  ThemeMode _mode;

  ThemeMode get mode => _mode;
  bool get isDark => _mode == ThemeMode.dark;

  void setMode(ThemeMode mode) {
    if (mode == _mode) return;
    _mode = mode;
    _storage.saveThemeMode(mode);
    notifyListeners();
  }

  void toggle() => setMode(isDark ? ThemeMode.light : ThemeMode.dark);
}
