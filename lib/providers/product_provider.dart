import 'package:flutter/foundation.dart';

import '../models/product.dart';
import '../services/api_service.dart';
import '../services/storage_service.dart';
import '../l10n/tr.dart';

/// The three UI states required for networking (+ initial).
enum LoadState { initial, loading, success, error }

enum SortOption {
  popular('Recommended'),
  priceLowHigh('Price: low to high'),
  priceHighLow('Price: high to low'),
  nameAZ('Name: A–Z');

  const SortOption(this.label);
  final String label;
}

/// Holds the component catalog loaded from the REST API.
///
/// Offline strategy: the last successful response is cached on disk. If the
/// network fails, the cached catalog is shown with an "offline" banner.
class ProductProvider extends ChangeNotifier {
  ProductProvider({required ApiService api, required StorageService storage}) : _api = api, _storage = storage;

  final ApiService _api;
  final StorageService _storage;

  LoadState _state = LoadState.initial;
  List<Product> _products = [];
  String? _errorMessage;
  bool _isFromCache = false;
  DateTime? _cacheTime;

  LoadState get state => _state;
  List<Product> get products => List.unmodifiable(_products);

  /// Increases every time fresh data arrives from the API. Other providers use
  /// it to refresh their stored copies of products (see app.dart).
  int get catalogVersion => _catalogVersion;
  int _catalogVersion = 0;
  String? get errorMessage => _errorMessage;
  bool get isFromCache => _isFromCache;
  DateTime? get cacheTime => _cacheTime;
  bool get isLoading => _state == LoadState.loading;
  bool get hasData => _products.isNotEmpty;

  /// Shows the cached catalog instantly (if any), then refreshes from the API.
  Future<void> init() async {
    final cached = _storage.loadCachedCatalog();
    if (cached.isNotEmpty) {
      _products = cached;
      _isFromCache = true;
      _cacheTime = _storage.loadCatalogCacheTime();
      _state = LoadState.success;
      notifyListeners();
    }
    await loadProducts();
  }

  /// Fetches the catalog. Used by init, Retry and Pull-to-Refresh.
  Future<void> loadProducts() async {
    if (_state == LoadState.loading) return;
    // Keep showing existing data during a refresh; spinner only when empty.
    if (_products.isEmpty) {
      _state = LoadState.loading;
      _errorMessage = null;
      notifyListeners();
    }
    try {
      final fresh = await _api.fetchProducts();
      _products = fresh;
      _catalogVersion++;
      _isFromCache = false;
      _errorMessage = null;
      _state = LoadState.success;
      await _storage.saveCatalogCache(fresh);
      _cacheTime = DateTime.now();
    } on ApiException catch (e) {
      _errorMessage = e.message;
      if (_products.isNotEmpty) {
        // Offline mode: keep cached products visible.
        _isFromCache = true;
        _state = LoadState.success;
      } else {
        _state = LoadState.error;
      }
    } catch (e) {
      _errorMessage = tr('Unexpected error: {0}', [e]);
      _state = _products.isNotEmpty ? LoadState.success : LoadState.error;
      _isFromCache = _products.isNotEmpty;
    }
    notifyListeners();
  }

  Future<void> clearCache() async {
    await _storage.clearCatalogCache();
    _cacheTime = null;
    notifyListeners();
  }

  // ---------------------------------------------------------- Queries
  Product? findById(String id) {
    for (final p in _products) {
      if (p.id == id) return p;
    }
    return null;
  }

  List<Product> byCategory(ComponentCategory category) => _products.where((p) => p.category == category).toList();

  int countFor(ComponentCategory category) => _products.where((p) => p.category == category).length;

  /// Featured = the highest-tier item of each main category.
  List<Product> get featured {
    final result = <Product>[];
    for (final c in [
      ComponentCategory.cpu,
      ComponentCategory.gpu,
      ComponentCategory.motherboard,
      ComponentCategory.ram,
      ComponentCategory.storage,
      ComponentCategory.cooler,
    ]) {
      final items = byCategory(c)
        ..sort((a, b) => b.tier != a.tier ? b.tier.compareTo(a.tier) : b.price.compareTo(a.price));
      if (items.isNotEmpty) result.add(items.first);
    }
    return result;
  }

  List<String> brandsFor(ComponentCategory? category) {
    final set = <String>{
      for (final p in _products)
        if (category == null || p.category == category) p.brand,
    };
    return set.toList()..sort();
  }

  double get maxPrice => _products.isEmpty ? 0 : _products.map((p) => p.price).reduce((a, b) => a > b ? a : b);

  /// Pure filter used by the catalog screen.
  List<Product> filter({
    String query = '',
    ComponentCategory? category,
    Set<String> brands = const {},
    double? minPrice,
    double? maxPrice,
    SortOption sort = SortOption.popular,
  }) {
    final q = query.trim().toLowerCase();
    final result = _products.where((p) {
      if (category != null && p.category != category) return false;
      if (brands.isNotEmpty && !brands.contains(p.brand)) return false;
      if (minPrice != null && p.price < minPrice) return false;
      if (maxPrice != null && p.price > maxPrice) return false;
      if (q.isEmpty) return true;
      return p.name.toLowerCase().contains(q) ||
          p.brand.toLowerCase().contains(q) ||
          p.category.label.toLowerCase().contains(q) ||
          p.category.apiName.toLowerCase() == q ||
          p.keySpecs.any((s) => s.toLowerCase().contains(q));
    }).toList();

    switch (sort) {
      case SortOption.popular:
        result.sort((a, b) {
          final byCategory = a.category.index.compareTo(b.category.index);
          return byCategory != 0 ? byCategory : b.tier.compareTo(a.tier);
        });
      case SortOption.priceLowHigh:
        result.sort((a, b) => a.price.compareTo(b.price));
      case SortOption.priceHighLow:
        result.sort((a, b) => b.price.compareTo(a.price));
      case SortOption.nameAZ:
        result.sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    }
    return result;
  }
}
