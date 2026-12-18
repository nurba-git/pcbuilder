import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:http/http.dart' as http;

import '../models/pc_build.dart';
import '../models/service_request.dart';
import '../utils/constants.dart';
import 'api_service.dart' show ApiException;
import 'storage_service.dart';

/// Connection to the service center: the Supabase project that PCBuilder
/// shares with the technicians' app PCService.
///
/// The customer signs in, sends a build and reads its status. Row Level
/// Security returns only this customer's rows.
class ServiceCenterApi {
  ServiceCenterApi({required StorageService storage, http.Client? client, String? baseUrl, String? apiKey})
    : _storage = storage,
      _client = client ?? http.Client(),
      _url = baseUrl ?? ServiceConfig.url,
      _key = apiKey ?? ServiceConfig.key;

  final StorageService _storage;
  final http.Client _client;
  final String _url;
  final String _key;

  Map<String, dynamic>? _session;
  Future<void>? _refreshing;

  /// False in builds without a server address: the feature is then hidden.
  bool get isConfigured => _url.isNotEmpty && _key.isNotEmpty;
  bool get isSignedIn => _session != null;

  // ----------------------------------------------------------- Account
  Future<void> restore() async => _session = await _storage.loadServiceSession();

  Future<void> signIn(String email, String password) async => _saveSession(
    await _send('POST', '/auth/v1/token?grant_type=password', body: {'email': email.trim(), 'password': password}),
  );

  /// Returns false when the address must be confirmed by email first.
  Future<bool> signUp(String name, String email, String password) async {
    final json = await _send(
      'POST',
      '/auth/v1/signup',
      body: {
        'email': email.trim(),
        'password': password,
        'data': {'full_name': name.trim()},
      },
    );
    if (json is! Map || json['access_token'] == null) return false;
    await _saveSession(json);
    return true;
  }

  Future<void> signOut() async {
    if (_session == null) return;
    try {
      await _authorized('POST', '/auth/v1/logout', body: const {});
    } on ApiException {
      // Offline: the local session is removed anyway.
    }
    _session = null;
    await _storage.saveServiceSession(null);
  }

  Future<void> _saveSession(Object? json) async {
    if (json is! Map || json['access_token'] is! String || json['refresh_token'] is! String) {
      throw const ApiException('The server returned an unexpected response.');
    }
    _session = {'access_token': json['access_token'], 'refresh_token': json['refresh_token']};
    await _storage.saveServiceSession(_session);
  }

  // ---------------------------------------------------------- Requests
  /// [id] is created on the phone. Sending the same id again returns the
  /// existing request, so a lost answer never creates a second order.
  Future<ServiceRequest> sendBuild({
    required String id,
    required PcBuild build,
    required String phone,
    required String notes,
    String? deliveryAddress,
    String? deliveryTime,
  }) async {
    final json = await _authorized(
      'POST',
      '/rest/v1/rpc/create_service_request',
      body: {
        'p_id': id,
        'p_computer_name': build.name,
        'p_components': ServiceRequest.componentsOf(build),
        'p_build_id': build.id,
        'p_phone': phone.trim(),
        'p_notes': notes.trim(),
        'p_delivery_method': deliveryAddress == null ? 'pickup' : 'delivery',
        'p_delivery_address': ?deliveryAddress?.trim(),
        'p_delivery_time': ?deliveryTime,
      },
    );
    return ServiceRequest.fromJson(Map<String, dynamic>.from(json as Map));
  }

  Future<List<ServiceRequest>> fetchRequests() =>
      _list('service_orders?select=*&order=created_at.desc', ServiceRequest.fromJson);

  Future<List<RequestEvent>> fetchHistory(String requestId) =>
      _list('order_status_history?select=*&order_id=eq.$requestId&order=id', RequestEvent.fromJson);

  /// The courier's photo of the delivered computer. The server shows it only
  /// to the customer of that order.
  Future<Uint8List> fetchDeliveryPhoto(String path) async {
    Future<http.Response> load() async {
      final request = http.Request('GET', Uri.parse('$_url/storage/v1/object/authenticated/evidence/$path'))
        ..headers.addAll({'apikey': _key, 'Authorization': 'Bearer ${_session?['access_token']}'});
      try {
        return await http.Response.fromStream(await _client.send(request)).timeout(ApiConfig.timeout);
      } on TimeoutException {
        throw const ApiException('The service center did not answer in time.');
      } on http.ClientException {
        throw const ApiException('No connection to the service center.');
      }
    }

    if (_session == null) throw const ApiException('Sign in to the service center first.', statusCode: 401);
    var response = await load();
    if (response.statusCode == 401 && _session != null) {
      await (_refreshing ??= _refresh().whenComplete(() => _refreshing = null));
      response = await load();
    }
    if (response.statusCode != 200) {
      throw ApiException('The photo is not available (HTTP ${response.statusCode}).', statusCode: response.statusCode);
    }
    return response.bodyBytes;
  }

  // --------------------------------------------------------- Passports
  Future<DigitalPassport?> fetchPassport({String? code, String? orderId}) async {
    final filter = code != null ? 'passport_code=eq.${Uri.encodeQueryComponent(code)}' : 'order_id=eq.$orderId';
    return (await _list('pc_passports?select=*&$filter', DigitalPassport.fromJson)).firstOrNull;
  }

  Future<PassportExtras> fetchPassportExtras(String passportId) async => passportExtras(
    await _authorized('GET', '/rest/v1/warranties?select=*&passport_id=eq.$passportId'),
    await _authorized('GET', '/rest/v1/service_records?select=*&passport_id=eq.$passportId&order=service_date.desc'),
  );

  // -------------------------------------------------------------- HTTP
  Future<List<T>> _list<T>(String path, T Function(Map<String, dynamic>) parse) async {
    final json = await _authorized('GET', '/rest/v1/$path');
    if (json is! List) throw const ApiException('The server returned an unexpected response.');
    return [for (final row in json) parse(Map<String, dynamic>.from(row as Map))];
  }

  /// Sends the access token; when it has expired, renews it once.
  Future<Object?> _authorized(String method, String path, {Map<String, dynamic>? body}) async {
    if (_session == null) throw const ApiException('Sign in to the service center first.', statusCode: 401);
    try {
      return await _send(method, path, body: body, token: _session!['access_token'] as String);
    } on ApiException catch (e) {
      if (e.statusCode != 401 || _session == null) rethrow;
      // Parallel requests share one renewal: a refresh token works once.
      await (_refreshing ??= _refresh().whenComplete(() => _refreshing = null));
      return _send(method, path, body: body, token: _session!['access_token'] as String);
    }
  }

  Future<void> _refresh() async {
    try {
      await _saveSession(
        await _send(
          'POST',
          '/auth/v1/token?grant_type=refresh_token',
          body: {'refresh_token': _session!['refresh_token']},
        ),
      );
    } on ApiException catch (e) {
      final code = e.statusCode;
      if (code == null || code >= 500) rethrow; // no connection: keep the session
      _session = null;
      await _storage.saveServiceSession(null);
      throw const ApiException('Your session has expired. Sign in again.', statusCode: 401);
    }
  }

  Future<Object?> _send(String method, String path, {Map<String, dynamic>? body, String? token}) async {
    final request = http.Request(method, Uri.parse('$_url$path'))
      ..headers.addAll({
        'apikey': _key,
        'Accept': 'application/json',
        if (body != null) 'Content-Type': 'application/json',
        if (token != null) 'Authorization': 'Bearer $token',
      });
    if (body != null) request.body = jsonEncode(body);

    final http.Response response;
    try {
      response = await http.Response.fromStream(await _client.send(request)).timeout(ApiConfig.timeout);
    } on TimeoutException {
      throw const ApiException('The service center did not answer in time.');
    } on http.ClientException {
      throw const ApiException('No connection to the service center.');
    }

    Object? json;
    try {
      json = response.bodyBytes.isEmpty ? null : jsonDecode(utf8.decode(response.bodyBytes));
    } on FormatException {
      json = null;
    }
    final code = response.statusCode;
    if (code >= 200 && code < 300) return json;
    final message = json is Map ? (json['message'] ?? json['msg'] ?? json['error_description']) : null;
    throw ApiException(
      code >= 500 || message is! String ? 'Service center error (HTTP $code). Try again later.' : message,
      statusCode: code,
    );
  }

  void dispose() => _client.close();
}
