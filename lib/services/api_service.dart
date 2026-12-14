import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../models/product.dart';
import '../utils/constants.dart';

/// Error with a user-friendly message, thrown by [ApiService].
class ApiException implements Exception {
  const ApiException(this.message, {this.statusCode});

  final String message;
  final int? statusCode;

  @override
  String toString() => message;
}

/// Talks to the cloud REST API that serves the component catalog.
///
/// The endpoint returns a JSON array of products. It works with a static
/// JSON endpoint (GitHub/CDN) as well as Supabase REST
/// (`https://<project>.supabase.co/rest/v1/products?select=*`).
class ApiService {
  ApiService({http.Client? client, String? baseUrl})
    : _client = client ?? http.Client(),
      _url = baseUrl ?? ApiConfig.productsUrl;

  final http.Client _client;
  final String _url;

  String get endpoint => _url;

  Future<List<Product>> fetchProducts() async {
    final uri = Uri.parse(_url);
    final headers = <String, String>{'Accept': 'application/json'};
    if (ApiConfig.supabaseAnonKey.isNotEmpty) {
      headers['apikey'] = ApiConfig.supabaseAnonKey;
      headers['Authorization'] = 'Bearer ${ApiConfig.supabaseAnonKey}';
    }

    final http.Response response;
    try {
      response = await _client.get(uri, headers: headers).timeout(ApiConfig.timeout);
    } on TimeoutException {
      throw const ApiException('The server took too long to respond. Check your connection and try again.');
    } on http.ClientException catch (e) {
      throw ApiException('No internet connection or the server is unreachable (${e.message}).');
    }

    if (response.statusCode != 200) {
      throw ApiException(
        'Server error (HTTP ${response.statusCode}). Please try again later.',
        statusCode: response.statusCode,
      );
    }

    return parseProducts(utf8.decode(response.bodyBytes), baseUri: uri);
  }

  /// Parses the JSON body. Invalid individual records are skipped so one
  /// bad item does not break the whole catalog.
  ///
  /// Relative image paths ("images/cpu_001.png") are resolved against
  /// [baseUri], the catalog URL, so images are served from the same host.
  static List<Product> parseProducts(String body, {Uri? baseUri}) {
    final Object? decoded;
    try {
      decoded = jsonDecode(body);
    } on FormatException {
      throw const ApiException('The server returned invalid JSON.');
    }

    // Accept both a bare array and an object like {"products": [...]}.
    final list = decoded is List
        ? decoded
        : (decoded is Map && decoded['products'] is List ? decoded['products'] as List : null);
    if (list == null) {
      throw const ApiException('Unexpected response format: a list of products was expected.');
    }

    final products = <Product>[];
    for (final item in list) {
      if (item is! Map) continue;
      try {
        final product = Product.fromJson(Map<String, dynamic>.from(item));
        products.add(baseUri == null ? product : product.withResolvedImages(baseUri));
      } on FormatException {
        continue;
      } on TypeError {
        continue;
      }
    }
    if (products.isEmpty) {
      throw const ApiException('The catalog is empty.');
    }
    return products;
  }

  void dispose() => _client.close();
}
