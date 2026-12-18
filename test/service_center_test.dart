import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:pcbuilder/app.dart';
import 'package:pcbuilder/models/pc_build.dart';
import 'package:pcbuilder/models/service_request.dart';
import 'package:pcbuilder/models/user_account.dart';
import 'package:pcbuilder/providers/auth_provider.dart';
import 'package:pcbuilder/providers/service_provider.dart';
import 'package:pcbuilder/routes/app_router.dart';
import 'package:pcbuilder/services/api_service.dart';
import 'package:pcbuilder/services/service_center_api.dart';
import 'package:pcbuilder/services/storage_service.dart';
import 'package:pcbuilder/utils/constants.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// A 1×1 PNG, served as the courier's photo.
const _pixel = 'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGAhKmMIQAAAABJRU5ErkJggg==';

/// Sending a saved build to the service center and following its status.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final catalog = File('api/products.json').readAsBytesSync();
  final products = ApiService.parseProducts(utf8.decode(catalog));
  final pcBuild = PcBuild(
    id: 'b1',
    name: 'Study PC',
    components: {
      for (final id in ['cpu_001', 'mb_001'])
        products.firstWhere((p) => p.id == id).category: products.firstWhere((p) => p.id == id),
    },
  );

  late StorageService storage;
  late List<http.Request> sent;
  late List<Map<String, dynamic>> orders;
  var offline = false;
  http.Response? Function(http.Request)? onRequest;

  http.Response json(Object? body, [int code = 200]) => http.Response.bytes(utf8.encode(jsonEncode(body)), code);
  Map<String, dynamic> session(String token) => {'access_token': token, 'refresh_token': 'r-$token'};
  Map<String, dynamic> order(String id, String status) => {
    'id': id,
    'order_number': 1001,
    'build_id': 'b1',
    'computer_name': 'Study PC',
    'status': status,
    'component_cost': 190000,
    'service_cost': 15000,
    'total_cost': 205000,
    'created_at': '2026-12-15T10:00:00Z',
  };

  Future<http.Response> handle(http.Request r) async {
    sent.add(r);
    if (offline) throw http.ClientException('offline');
    final custom = onRequest?.call(r);
    if (custom != null) return custom;
    final path = r.url.path;
    if (path.endsWith('/token') || path.endsWith('/signup')) return json(session('t1'));
    if (path.endsWith('/create_service_request')) {
      final body = jsonDecode(r.body) as Map;
      final id = body['p_id'] as String;
      if (!orders.any((o) => o['id'] == id)) {
        orders.add({
          ...order(id, 'pending'),
          'delivery_method': body['p_delivery_method'],
          'delivery_address': body['p_delivery_address'],
          'delivery_time': body['p_delivery_time'],
          if (body['p_delivery_method'] == 'delivery') ...{'delivery_fee': 3000, 'service_cost': 18000},
        });
      }
      return json(orders.firstWhere((o) => o['id'] == id));
    }
    if (path.endsWith('/service_orders')) return json(orders);
    if (path.contains('/storage/v1/object/authenticated/evidence/')) {
      return http.Response.bytes(base64Decode(_pixel), 200, headers: {'content-type': 'image/png'});
    }
    if (path.endsWith('/order_status_history')) {
      return json([
        {'to_status': 'pending', 'created_at': '2026-12-15T10:00:00Z', 'note': null},
      ]);
    }
    if (path.endsWith('/pc_passports')) {
      final match = r.url.query.contains('PCP-7F3A-09BC-D41E') || r.url.query.contains('order_id=eq.done');
      return json([
        if (match)
          {
            'id': 'p1',
            'passport_code': 'PCP-7F3A-09BC-D41E',
            'computer_name': 'Study PC',
            'technician_name': 'Technician',
            'assembly_date': '2026-12-15',
            'components': [
              {'category': 'CPU', 'name': 'Ryzen 5', 'serial_number': 'SN1'},
            ],
            'test_results': [
              {'name': 'CPU load', 'status': 'passed', 'measured_value': '62', 'unit': '°C', 'is_sample': true},
            ],
          },
      ]);
    }
    return json([]);
  }

  ServiceCenterApi api({bool configured = true}) => ServiceCenterApi(
    storage: storage,
    client: MockClient(handle),
    baseUrl: configured ? 'https://service.test' : '',
    apiKey: configured ? 'anon' : '',
  );

  setUp(() async {
    sent = [];
    orders = [];
    offline = false;
    onRequest = null;
    SharedPreferences.setMockInitialValues({
      StorageKeys.savedBuilds: jsonEncode([pcBuild.toJson()]),
    });
    FlutterSecureStorage.setMockInitialValues({});
    storage = await StorageService.create();
  });

  test('a build is sent as shared product ids, without prices', () async {
    final provider = ServiceProvider(api: api());
    await provider.signIn('a@b.kz', 'secret1');
    final request = await provider.send('id-1', pcBuild, phone: '', notes: 'Quiet');
    expect(request.totalCost, 205000);
    expect(provider.openRequestFor('b1')?.id, 'id-1');
    final body = jsonDecode(sent.last.body) as Map;
    expect(body['p_build_id'], 'b1');
    expect(body['p_components'], [
      {'product_id': 'cpu_001', 'quantity': 1},
      {'product_id': 'mb_001', 'quantity': 1},
    ]);
    expect(sent.last.headers['Authorization'], 'Bearer t1');
  });

  test('delivery sends the address and the time, pickup sends neither', () async {
    final provider = ServiceProvider(api: api());
    await provider.signIn('a@b.kz', 'secret1');
    await provider.send('id-1', pcBuild, phone: '+7 700', notes: '');
    expect((jsonDecode(sent.last.body) as Map)['p_delivery_method'], 'pickup');
    expect((jsonDecode(sent.last.body) as Map).containsKey('p_delivery_address'), isFalse);

    final request = await provider.send(
      'id-2',
      pcBuild,
      phone: '+7 700',
      notes: '',
      deliveryAddress: ' Abay Ave 10, flat 5 ',
      deliveryTime: 'Evening, 18:00–21:00',
    );
    final body = jsonDecode(sent.last.body) as Map;
    expect(body['p_delivery_method'], 'delivery');
    expect(body['p_delivery_address'], 'Abay Ave 10, flat 5');
    expect(request.isDelivery, isTrue);
    expect(request.deliveryFee, 3000);
    expect(request.statusLabel, 'Waiting for a technician');
    expect(ServiceRequest.fromJson({...orders.last, 'status': 'ready'}).statusLabel, 'Ready, waiting for the courier');
    expect(ServiceRequest.fromJson({...orders.last, 'status': 'completed'}).statusLabel, 'Delivered');
  });

  test('sending again after a lost connection creates no duplicate', () async {
    final provider = ServiceProvider(api: api());
    await provider.signIn('a@b.kz', 'secret1');
    await provider.send('id-1', pcBuild, phone: '', notes: '');
    await provider.send('id-1', pcBuild, phone: '', notes: '');
    expect(provider.requests, hasLength(1));
  });

  test('tokens are kept in secure storage, the password is not', () async {
    await ServiceProvider(api: api()).signIn('a@b.kz', 'secret1');
    final secure = await const FlutterSecureStorage().readAll();
    expect(secure[StorageKeys.serviceSession], contains('t1'));
    expect('$secure', isNot(contains('secret1')));
    final restarted = ServiceProvider(api: api());
    await restarted.init();
    expect(restarted.isSignedIn, isTrue);
    await restarted.signOut();
    expect(await const FlutterSecureStorage().readAll(), isEmpty);
  });

  test('an expired token is renewed once for parallel requests', () async {
    final service = api();
    await service.signIn('a@b.kz', 'secret1');
    var renewals = 0;
    onRequest = (r) {
      if (r.url.query.contains('refresh_token')) {
        renewals++;
        return json(session('t2'));
      }
      return r.headers['Authorization'] == 'Bearer t2' ? null : json({'message': 'expired'}, 401);
    };
    await Future.wait([service.fetchRequests(), service.fetchHistory('x')]);
    expect(renewals, 1);
  });

  test('sign up that needs an email confirmation does not sign in', () async {
    onRequest = (_) => json({'id': 'u1', 'email': 'a@b.kz'});
    final provider = ServiceProvider(api: api());
    expect(await provider.signUp('Name', 'a@b.kz', 'secret1'), isFalse);
    expect(provider.isSignedIn, isFalse);
  });

  test('offline keeps the last known status and shows the error', () async {
    orders = [order('id-1', 'testing')];
    final provider = ServiceProvider(api: api());
    await provider.signIn('a@b.kz', 'secret1');
    offline = true;
    await provider.refresh();
    expect(provider.requests.single.status, RequestStatus.testing);
    expect(provider.error, isNotNull);
  });

  group('screens', () {
    Future<void> pump(WidgetTester tester, {bool configured = true, bool signedIn = true}) async {
      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1;
      tester.platformDispatcher.textScaleFactorTestValue = 1.3;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      final service = api(configured: configured);
      if (signedIn && configured) await service.signIn('a@b.kz', 'secret1');
      await tester.pumpWidget(
        PcBuilderApp(
          storage: storage,
          auth: AuthProvider(
            storage: storage,
            account: UserAccount.create(name: 'Student', email: 'student@mail.kz', password: 'secret1'),
            loggedIn: true,
          ),
          api: ApiService(
            baseUrl: 'https://example.test/api/products.json',
            client: MockClient((_) async => http.Response.bytes(catalog, 200)),
          ),
          initialTheme: ThemeMode.dark,
          serviceApi: service,
        ),
      );
      await tester.pumpAndSettle();
    }

    GoRouter router(WidgetTester tester) => GoRouter.of(tester.element(find.byType(Scaffold).last));
    Future<void> close(WidgetTester tester) => tester.pumpWidget(const SizedBox());

    testWidgets('the feature is hidden without a server address', (tester) async {
      await pump(tester, configured: false);
      router(tester).push(AppRoutes.savedBuild('b1'));
      await tester.pumpAndSettle();
      expect(find.text('Request assembly'), findsNothing);
      router(tester).push(AppRoutes.settings);
      await tester.pumpAndSettle();
      expect(find.text('Assembly requests'), findsNothing);
      expect(sent, isEmpty);
      await close(tester);
    });

    testWidgets('from a saved build to a sent request', (tester) async {
      await pump(tester, signedIn: false);
      router(tester).push(AppRoutes.savedBuild('b1'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Request assembly'));
      await tester.pumpAndSettle();
      expect(find.text('Create a service account'), findsOneWidget);
      await tester.enterText(find.byType(TextFormField).last, 'secret1');
      await tester.ensureVisible(find.text('Create account'));
      await tester.tap(find.text('Create account'));
      await tester.pumpAndSettle();
      await tester.dragUntilVisible(find.text('Send request'), find.byType(ListView).last, const Offset(0, -200));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Send request'));
      await tester.pumpAndSettle();
      expect(orders, hasLength(1));
      expect(find.text('Waiting for a technician'), findsWidgets);
      expect(tester.takeException(), isNull);

      // PCService moves the order on; the page updates by itself.
      orders.first['status'] = 'assembling';
      await tester.pump(const Duration(seconds: 21));
      await tester.pumpAndSettle();
      expect(find.text('Assembling'), findsWidgets);
      await close(tester);
    });

    testWidgets('delivery: address, the courier on the way, the photo', (tester) async {
      await pump(tester);
      router(tester).push(AppRoutes.requestAssembly('b1'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Delivery'));
      await tester.tap(find.text('Delivery'));
      await tester.pumpAndSettle();
      await tester.dragUntilVisible(find.text('Send request'), find.byType(ListView).last, const Offset(0, -200));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Send request'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Enter the delivery address'), findsOneWidget);
      expect(orders, isEmpty);

      await tester.enterText(find.widgetWithText(TextField, 'Address'), 'Abay Ave 10, flat 5');
      await tester.enterText(find.widgetWithText(TextField, 'Phone for the courier'), '+7 700 000 0000');
      await tester.dragUntilVisible(find.text('Send request'), find.byType(ListView).last, const Offset(0, -200));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Send request'));
      await tester.pumpAndSettle();
      expect(orders.single['delivery_address'], 'Abay Ave 10, flat 5');
      expect(find.text('Abay Ave 10, flat 5'), findsOneWidget);

      orders.first['status'] = 'delivering';
      await tester.pump(const Duration(seconds: 21));
      await tester.pumpAndSettle();
      expect(find.text('On the way to you'), findsWidgets);
      expect(find.textContaining('courier is on the way'), findsOneWidget);

      orders.first
        ..['status'] = 'completed'
        ..['delivery_photo'] = '${orders.first['id']}/delivery-1.jpg';
      await tester.pump(const Duration(seconds: 21));
      await tester.pumpAndSettle();
      expect(find.text('Delivered'), findsWidgets);
      expect(find.bySemanticsLabel('Photo of the delivered computer'), findsOneWidget);
      expect(sent.where((r) => r.url.path.endsWith('/delivery-1.jpg')), hasLength(1));
      expect(tester.takeException(), isNull);
      await close(tester);
    });

    testWidgets('the passport link opens, an unknown one is explained', (tester) async {
      await pump(tester);
      router(tester).go('/service/passport/PCP-7F3A-09BC-D41E');
      await tester.pumpAndSettle();
      expect(find.text('PCP-7F3A-09BC-D41E'), findsOneWidget);
      expect(find.textContaining('sample data'), findsOneWidget);
      router(tester).go('/passport/PCP-0000-0000-0000');
      await tester.pumpAndSettle();
      expect(find.text('Passport not available'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await close(tester);
    });
  });
}
