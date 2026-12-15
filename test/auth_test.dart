import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:pcbuilder/app.dart';
import 'package:pcbuilder/providers/auth_provider.dart';
import 'package:pcbuilder/routes/app_router.dart';
import 'package:pcbuilder/screens/auth_screen.dart';
import 'package:pcbuilder/screens/home_screen.dart';
import 'package:pcbuilder/screens/product_details_screen.dart';
import 'package:pcbuilder/services/api_service.dart';
import 'package:pcbuilder/services/storage_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  final catalogJson = File('api/products.json').readAsBytesSync();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});
  });

  group('AuthProvider', () {
    test('account and session survive a restart; the password is not stored', () async {
      final storage = await StorageService.create();
      final auth = await AuthProvider.load(storage);
      expect(auth.isLoggedIn, isFalse);

      await auth.register(name: ' Student ', email: 'Student@Mail.kz', password: 'secret1');
      final stored = await const FlutterSecureStorage().readAll();
      expect(stored.values.join(), isNot(contains('secret1')));

      final restarted = await AuthProvider.load(await StorageService.create());
      expect(restarted.isLoggedIn, isTrue);
      expect(restarted.account!.name, 'Student');
      expect(restarted.account!.email, 'student@mail.kz');
    });

    test('log in accepts only the right email and password', () async {
      final auth = await AuthProvider.load(await StorageService.create());
      await auth.register(name: 'Student', email: 'a@mail.kz', password: 'secret1');
      await auth.logout();
      expect((await AuthProvider.load(await StorageService.create())).isLoggedIn, isFalse);

      expect(await auth.login(email: 'a@mail.kz', password: 'wrong12'), isFalse);
      expect(await auth.login(email: 'b@mail.kz', password: 'secret1'), isFalse);
      expect(auth.isLoggedIn, isFalse);
      expect(await auth.login(email: ' A@mail.kz ', password: 'secret1'), isTrue);
      expect(auth.isLoggedIn, isTrue);
    });

    test('form validation', () {
      expect(AuthProvider.validateName(' '), isNotNull);
      expect(AuthProvider.validateEmail('not-an-email'), isNotNull);
      expect(AuthProvider.validateEmail('a@mail.kz'), isNull);
      expect(AuthProvider.validatePassword('12345'), isNotNull);
      expect(AuthProvider.validatePassword('123456'), isNull);
    });
  });

  group('Registration screen', () {
    Future<void> pumpApp(WidgetTester tester, {Size size = const Size(390, 844), double textScale = 1}) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      tester.platformDispatcher.textScaleFactorTestValue = textScale;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      final storage = await StorageService.create();
      await tester.pumpWidget(
        PcBuilderApp(
          storage: storage,
          auth: await AuthProvider.load(storage),
          api: ApiService(
            baseUrl: 'https://example.test/api/products.json',
            client: MockClient((_) async => http.Response.bytes(catalogJson, 200)),
          ),
          initialTheme: ThemeMode.dark,
        ),
      );
      await tester.pumpAndSettle();
    }

    Future<void> submit(WidgetTester tester, String button) async {
      final finder = find.widgetWithText(FilledButton, button);
      await tester.ensureVisible(finder);
      await tester.tap(finder);
      await tester.pumpAndSettle();
    }

    Future<void> register(WidgetTester tester) async {
      final fields = find.byType(TextFormField);
      await tester.enterText(fields.at(0), 'Student');
      await tester.enterText(fields.at(1), 'student@mail.kz');
      await tester.enterText(fields.at(2), 'secret1');
      await submit(tester, 'Create account');
    }

    testWidgets('first launch asks to register, then opens Home', (tester) async {
      await pumpApp(tester);
      expect(find.byType(AuthScreen), findsOneWidget);
      expect(find.byType(HomeScreen), findsNothing);

      await submit(tester, 'Create account');
      expect(find.text('Enter a valid email'), findsOneWidget);

      await register(tester);
      expect(find.byType(AuthScreen), findsNothing);
      expect(find.byType(HomeScreen), findsOneWidget);
    });

    testWidgets('log out returns to Log in; wrong password is rejected', (tester) async {
      await pumpApp(tester);
      await register(tester);
      GoRouter.of(tester.element(find.byType(HomeScreen))).push(AppRoutes.settings);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Log out'));
      await tester.pumpAndSettle();
      expect(find.byType(AuthScreen), findsOneWidget);

      final fields = find.byType(TextFormField);
      expect(fields, findsNWidgets(2));
      await tester.enterText(fields.at(0), 'student@mail.kz');
      await tester.enterText(fields.at(1), 'wrong12');
      await submit(tester, 'Log in');
      expect(find.text('Wrong email or password'), findsOneWidget);

      await tester.enterText(fields.at(1), 'secret1');
      await submit(tester, 'Log in');
      expect(find.byType(HomeScreen), findsOneWidget);
      expect(find.byType(AuthScreen), findsNothing);
    });

    testWidgets('a deep link opens its product after registration', (tester) async {
      await pumpApp(tester);
      GoRouter.of(tester.element(find.byType(AuthScreen))).go('/store/product/cpu_001');
      await tester.pumpAndSettle();
      expect(find.byType(AuthScreen), findsOneWidget);

      await register(tester);
      expect(find.byType(ProductDetailsScreen), findsOneWidget);
      expect(find.text('AMD Ryzen 5 7600'), findsWidgets);
    });

    testWidgets('fits a small phone with large text', (tester) async {
      await pumpApp(tester, size: const Size(320, 568), textScale: 1.3);
      await submit(tester, 'Create account');
      expect(tester.takeException(), isNull);
    });
  });
}
