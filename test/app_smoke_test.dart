import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:pcbuilder/app.dart';
import 'package:pcbuilder/l10n/tr.dart';
import 'package:pcbuilder/models/user_account.dart';
import 'package:pcbuilder/providers/auth_provider.dart';
import 'package:pcbuilder/providers/build_provider.dart';
import 'package:pcbuilder/providers/product_provider.dart';
import 'package:pcbuilder/routes/app_router.dart';
import 'package:pcbuilder/screens/home_screen.dart';
import 'package:pcbuilder/services/api_service.dart';
import 'package:pcbuilder/services/storage_service.dart';
import 'package:pcbuilder/utils/constants.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Cold start, tab navigation and every secondary screen on small and large
/// screens (with large text). Any RenderFlex overflow or exception fails.
void main() {
  final catalogJson = File('api/products.json').readAsBytesSync();
  final account = UserAccount.create(name: 'Student', email: 'student@mail.kz', password: 'secret1');

  /// These tests start with a logged-in user; see auth_test.dart for registration.
  AuthProvider loggedIn(StorageService storage) => AuthProvider(storage: storage, account: account, loggedIn: true);

  Future<void> pumpApp(
    WidgetTester tester,
    Size size, {
    double textScale = 1,
    ThemeMode theme = ThemeMode.dark,
    String? language,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = textScale;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

    SharedPreferences.setMockInitialValues({StorageKeys.language: ?language});
    final storage = await StorageService.create();
    final api = ApiService(
      baseUrl: 'https://example.test/api/products.json',
      client: MockClient((_) async => http.Response.bytes(catalogJson, 200)),
    );
    await tester.pumpWidget(PcBuilderApp(storage: storage, auth: loggedIn(storage), api: api, initialTheme: theme));
    await tester.pumpAndSettle();
  }

  BuildContext ctx(WidgetTester tester) => tester.element(find.byType(HomeScreen));

  /// Fills My Build with a known compatible, over-budget configuration.
  void fillBuild(WidgetTester tester) {
    final context = ctx(tester);
    final products = context.read<ProductProvider>();
    final build = context.read<BuildProvider>();
    for (final id in ['cpu_003', 'mb_002', 'ram_005', 'st_003', 'gpu_005', 'psu_005', 'case_001', 'cool_002']) {
      build.addComponent(products.findById(id)!);
    }
    build.setBudget(700000);
  }

  for (final (size, scale) in const [(Size(320, 568), 1.3), (Size(390, 844), 1.0), (Size(820, 1180), 1.0)]) {
    testWidgets('tabs at ${size.width.toInt()}x${size.height.toInt()} text x$scale', (tester) async {
      await pumpApp(tester, size, textScale: scale);
      expect(find.text('PCBuilder'), findsWidgets);

      for (final tab in ['Catalog', 'My Build', 'Saved', 'Home']) {
        await tester.tap(find.text(tab).last);
        await tester.pumpAndSettle();
      }
      expect(tester.takeException(), isNull);
    });
  }

  for (final (theme, language, size) in const [
    (ThemeMode.dark, null, Size(360, 740)),
    (ThemeMode.light, null, Size(360, 740)),
    (ThemeMode.dark, 'ru', Size(320, 640)),
    (ThemeMode.light, 'kk', Size(320, 640)),
  ]) {
    testWidgets('secondary screens render without errors (${theme.name}, ${language ?? 'en'})', (tester) async {
      await pumpApp(tester, size, textScale: 1.2, theme: theme, language: language);
      fillBuild(tester);
      await tester.pumpAndSettle();

      final router = GoRouter.of(ctx(tester));
      for (final route in [
        AppRoutes.myBuild,
        AppRoutes.product('gpu_005'),
        AppRoutes.smartBuilder,
        AppRoutes.gameBuilder,
        AppRoutes.optimize,
        AppRoutes.compare,
        AppRoutes.favorites,
        AppRoutes.settings,
      ]) {
        router.push(route);
        // Some screens start work in a background isolate.
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 1500)));
        await tester.pump(const Duration(milliseconds: 300));
        await tester.pump(const Duration(milliseconds: 300));
        expect(tester.takeException(), isNull, reason: route);
        if (router.canPop()) router.pop();
        await tester.pump(const Duration(milliseconds: 400));
      }
    });
  }

  testWidgets('the language changes at once, also in compatibility messages', (tester) async {
    await pumpApp(tester, const Size(400, 900));
    fillBuild(tester);
    await tester.pumpAndSettle();
    GoRouter.of(ctx(tester)).push(AppRoutes.settings);
    await tester.pumpAndSettle();

    await tester.tap(find.byType(DropdownButtonFormField<AppLanguage?>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Русский').last);
    await tester.pumpAndSettle();
    expect(find.text('Настройки'), findsOneWidget);
    expect(currentLanguage, AppLanguage.ru);

    final build = tester.element(find.byType(Scaffold).last).read<BuildProvider>();
    // Titles are translated on screen; descriptions with numbers are made again.
    expect(build.results.first.description, contains('используют'));
    expect(translate(build.results.first.title, AppLanguage.ru), 'Сокет совпадает');
    currentLanguage = AppLanguage.en;
  });

  testWidgets('adding a component updates the My Build badge', (tester) async {
    await pumpApp(tester, const Size(400, 900));
    await tester.tap(find.text('Catalog').last);
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Add to Build').first);
    await tester.pumpAndSettle();

    // Badge on the My Build tab shows "1".
    expect(find.descendant(of: find.byType(Badge), matching: find.text('1')), findsWidgets);
  });

  testWidgets('catalog shows a spinner while loading, then the products', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final storage = await StorageService.create();
    final response = Completer<http.Response>();
    final api = ApiService(
      baseUrl: 'https://example.test/api/products.json',
      client: MockClient((_) => response.future),
    );
    await tester.pumpWidget(
      PcBuilderApp(storage: storage, auth: loggedIn(storage), api: api, initialTheme: ThemeMode.light),
    );
    await tester.pump();
    await tester.tap(find.text('Catalog').last);
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byType(CircularProgressIndicator), findsWidgets);

    response.complete(http.Response.bytes(catalogJson, 200));
    await tester.pumpAndSettle();
    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(find.byTooltip('Add to Build'), findsWidgets);
  });
}
