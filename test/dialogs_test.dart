import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pcbuilder/providers/auth_provider.dart';
import 'package:pcbuilder/providers/build_provider.dart';
import 'package:pcbuilder/providers/language_provider.dart';
import 'package:pcbuilder/providers/product_provider.dart';
import 'package:pcbuilder/providers/security_provider.dart';
import 'package:pcbuilder/providers/service_provider.dart';
import 'package:pcbuilder/providers/theme_provider.dart';
import 'package:pcbuilder/screens/my_build_screen.dart';
import 'package:pcbuilder/screens/settings_screen.dart';
import 'package:pcbuilder/services/api_service.dart';
import 'package:pcbuilder/services/service_center_api.dart';
import 'package:pcbuilder/services/storage_service.dart';
import 'package:pcbuilder/themes/app_theme.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Regression: text dialogs must survive their closing animation while the
/// keyboard hides (the text controller must not be disposed too early).
void main() {
  Future<void> pumpHost(WidgetTester tester, {void Function(BuildContext)? onOpen, Widget? home}) async {
    SharedPreferences.setMockInitialValues({});
    final storage = await StorageService.create();
    tester.view.physicalSize = const Size(400, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider(create: (_) => AuthProvider(storage: storage)),
          ChangeNotifierProvider(create: (_) => BuildProvider(storage: storage)),
          ChangeNotifierProvider(create: (_) => SecurityProvider(storage: storage)),
          ChangeNotifierProvider(
            create: (_) => ServiceProvider(api: ServiceCenterApi(storage: storage)),
          ),
          ChangeNotifierProvider(
            create: (_) => ThemeProvider(storage: storage, initialMode: ThemeMode.dark),
          ),
          ChangeNotifierProvider(create: (_) => LanguageProvider(storage: storage)),
          ChangeNotifierProvider(
            create: (_) => ProductProvider(api: ApiService(), storage: storage),
          ),
        ],
        child: MaterialApp(
          theme: AppTheme.dark,
          home:
              home ??
              Scaffold(
                body: Builder(
                  builder: (context) => TextButton(onPressed: () => onOpen!(context), child: const Text('open')),
                ),
              ),
        ),
      ),
    );
  }

  /// Closes the dialog with the keyboard open, then hides the keyboard
  /// during the exit animation, as a real phone does.
  Future<void> closeWithKeyboard(WidgetTester tester, String button) async {
    tester.view.viewInsets = const FakeViewPadding(bottom: 300);
    await tester.pumpAndSettle();
    await tester.tap(find.text(button).last);
    await tester.pump();
    for (final inset in [200.0, 100.0, 0.0]) {
      tester.view.viewInsets = FakeViewPadding(bottom: inset);
      await tester.pump(const Duration(milliseconds: 30));
    }
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  }

  testWidgets('build name dialog closes cleanly', (tester) async {
    String? result;
    await pumpHost(
      tester,
      onOpen: (c) async => result = await showNameDialog(c, title: 'Name', initial: 'PC'),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    await closeWithKeyboard(tester, 'Save');
    expect(result, 'PC');
  });

  testWidgets('budget dialog closes cleanly', (tester) async {
    await pumpHost(tester, onOpen: showBudgetDialog);
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '500000');
    await closeWithKeyboard(tester, 'Apply');
  });

  testWidgets('PIN dialog closes cleanly', (tester) async {
    await pumpHost(tester, home: const SettingsScreen());
    await tester.scrollUntilVisible(find.byType(Switch), 200, scrollable: find.byType(Scrollable).first);
    await tester.tap(find.byType(Switch));
    await tester.pumpAndSettle();
    await closeWithKeyboard(tester, 'Cancel');
  });
}
