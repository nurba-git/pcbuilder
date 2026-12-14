import 'package:flutter/foundation.dart';

import '../models/product.dart';
import '../services/storage_service.dart';

/// Bookmarked components. Full product data is stored so favorites are
/// available offline even before the catalog loads.
class FavoritesProvider extends ChangeNotifier {
  FavoritesProvider({required StorageService storage}) : _storage = storage, _items = storage.loadFavorites();

  final StorageService _storage;
  final List<Product> _items;

  List<Product> get items => List.unmodifiable(_items);
  int get count => _items.length;

  bool isFavorite(String id) => _items.any((p) => p.id == id);

  /// Returns true if the product is a favorite after the toggle.
  bool toggle(Product product) {
    final added = !isFavorite(product.id);
    if (added) {
      _items.insert(0, product);
    } else {
      _items.removeWhere((p) => p.id == product.id);
    }
    _persist();
    return added;
  }

  void remove(String id) {
    _items.removeWhere((p) => p.id == id);
    _persist();
  }

  void clear() {
    _items.clear();
    _persist();
  }

  /// Updates bookmarked products with their latest catalog data.
  void syncWithCatalog(Map<String, Product> latest) {
    var changed = false;
    for (var i = 0; i < _items.length; i++) {
      final fresh = latest[_items[i].id];
      if (fresh != null && fresh.toJson().toString() != _items[i].toJson().toString()) {
        _items[i] = fresh;
        changed = true;
      }
    }
    if (changed) _persist();
  }

  void _persist() {
    _storage.saveFavorites(_items);
    notifyListeners();
  }
}
