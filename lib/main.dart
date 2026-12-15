import 'package:flutter/material.dart';
import 'package:flutter_native_splash/flutter_native_splash.dart';

import 'app.dart';
import 'providers/auth_provider.dart';
import 'services/api_service.dart';
import 'services/storage_service.dart';

/// Entry point.
///
/// 1. ensureInitialized() lets us use plugins before runApp().
/// 2. The native splash stays visible while local data is loaded.
/// 3. The saved theme is read BEFORE runApp(), so the first frame is
///    already in the correct theme.
/// 4. The saved account is read too: without a logged-in user the app
///    starts on the registration screen.
Future<void> main() async {
  final binding = WidgetsFlutterBinding.ensureInitialized();
  FlutterNativeSplash.preserve(widgetsBinding: binding);

  final storage = await StorageService.create();
  final initialTheme = storage.loadThemeMode();
  final auth = await AuthProvider.load(storage);

  runApp(PcBuilderApp(storage: storage, auth: auth, api: ApiService(), initialTheme: initialTheme));

  FlutterNativeSplash.remove();
}
