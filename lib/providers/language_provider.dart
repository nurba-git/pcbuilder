import 'package:flutter/widgets.dart';

import '../l10n/tr.dart';
import '../services/storage_service.dart';

/// English, Russian or Kazakh. Until the user chooses, the app follows the
/// language of the phone.
class LanguageProvider extends ChangeNotifier {
  LanguageProvider({required StorageService storage})
    : _storage = storage,
      _choice = AppLanguage.parse(storage.loadLanguage());

  final StorageService _storage;
  AppLanguage? _choice;

  /// Null means "as the phone".
  AppLanguage? get choice => _choice;

  AppLanguage get language => _choice ?? AppLanguage.ofDevice(WidgetsBinding.instance.platformDispatcher.locale);

  void choose(AppLanguage? language) {
    if (language == _choice) return;
    _choice = language;
    notifyListeners();
    _storage.saveLanguage(language?.name);
  }
}
