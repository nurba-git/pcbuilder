import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:pcbuilder/models/product.dart';
import 'package:pcbuilder/providers/build_provider.dart';
import 'package:pcbuilder/providers/favorites_provider.dart';
import 'package:pcbuilder/providers/product_provider.dart';
import 'package:pcbuilder/providers/saved_builds_provider.dart';
import 'package:pcbuilder/services/api_service.dart';
import 'package:pcbuilder/services/storage_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'test_data.dart';

void main() {
  final catalogJson = File('api/products.json').readAsStringSync();

  group('Product JSON', () {
    test('fromJson converts an int price safely to double', () {
      final p = Product.fromJson({
        'id': 'cpu_001',
        'name': 'AMD Ryzen 5 7600',
        'category': 'CPU',
        'brand': 'AMD',
        'price': 95000,
        'imageUrl': '',
        'description': 'Desktop processor',
        'specifications': {'socket': 'AM5', 'cores': 6},
      });
      expect(p.price, 95000.0);
      expect(p.price, isA<double>());
      expect(p.category, ComponentCategory.cpu);
      expect(p.specString('socket'), 'AM5');
    });

    test('toJson / fromJson round trip keeps all data', () {
      final original = byId('gpu_004');
      final copy = Product.fromJson(original.toJson());
      expect(copy.toJson(), original.toJson());
    });

    test('invalid records are skipped, valid ones parsed', () {
      final products = ApiService.parseProducts(
        '[{"id":"a","name":"A","category":"CPU","price":1},{"id":"b"},{"category":"Toaster"}]',
      );
      expect(products.length, 1);
    });

    test('relative image paths are resolved against the API URL', () {
      final products = ApiService.parseProducts(
        catalogJson,
        baseUri: Uri.parse('https://example.com/user/repo/main/api/products.json'),
      );
      // Stored photo and spec card: relative paths are resolved against the API URL.
      final cpu = products.firstWhere((p) => p.id == 'cpu_001');
      expect(cpu.imageUrl, 'https://example.com/user/repo/main/api/images/photos/cpu_001.jpg');
      expect(cpu.images.single, 'https://example.com/user/repo/main/api/images/cpu_001_specs.png');
      // Product without a photo uses the drawn illustration.
      final gpu = products.firstWhere((p) => p.id == 'gpu_005');
      expect(gpu.imageUrl, 'https://example.com/user/repo/main/api/images/gpu_005.png');
    });

    test('every local catalog image file exists', () {
      for (final p in ApiService.parseProducts(catalogJson)) {
        for (final path in p.allImages.where((u) => !u.startsWith('http'))) {
          expect(File('api/$path').existsSync(), isTrue, reason: path);
        }
      }
    });

    test('catalog file is valid and has every category', () {
      final products = ApiService.parseProducts(catalogJson);
      for (final c in ComponentCategory.values) {
        expect(products.any((p) => p.category == c), isTrue, reason: c.label);
      }
    });
  });

  group('ApiService (mocked HTTP)', () {
    test('success response returns products', () async {
      final api = ApiService(
        baseUrl: 'https://example.com/products.json',
        client: MockClient((_) async => http.Response.bytes(catalogJson.codeUnits, 200)),
      );
      expect((await api.fetchProducts()).length, catalog.length);
    });

    test('HTTP 500 throws ApiException', () async {
      final api = ApiService(baseUrl: 'https://x.test', client: MockClient((_) async => http.Response('err', 500)));
      expect(api.fetchProducts(), throwsA(isA<ApiException>()));
    });

    test('network error throws ApiException', () async {
      final api = ApiService(
        baseUrl: 'https://x.test',
        client: MockClient((_) async => throw http.ClientException('offline')),
      );
      expect(api.fetchProducts(), throwsA(isA<ApiException>()));
    });
  });

  group('Offline persistence', () {
    setUp(() => SharedPreferences.setMockInitialValues({}));

    test('build, favorites, saved builds and theme survive a restart', () async {
      // ---- first app session
      var storage = await StorageService.create();
      final buildProvider = BuildProvider(storage: storage);
      buildProvider.addComponent(byId('cpu_001'));
      buildProvider.addComponent(byId('mb_002'));
      buildProvider.setBudget(500000);
      FavoritesProvider(storage: storage).toggle(byId('gpu_002'));
      SavedBuildsProvider(storage: storage).save(buildProvider.build.copyWith(name: 'Saved one'));
      await storage.saveThemeMode(ThemeMode.dark);

      // ---- "force-close" and reopen: new objects read from disk
      storage = await StorageService.create();
      final restoredBuild = BuildProvider(storage: storage);
      expect(restoredBuild.build.componentCount, 2);
      expect(restoredBuild.budget, 500000);
      expect(FavoritesProvider(storage: storage).isFavorite('gpu_002'), isTrue);
      expect(SavedBuildsProvider(storage: storage).builds.single.name, 'Saved one');
      expect(storage.loadThemeMode(), ThemeMode.dark);
    });

    test('stored build and favorites pick up new catalog data (e.g. a new photo)', () async {
      final storage = await StorageService.create();
      final old = Product.fromJson({...byId('cpu_001').toJson(), 'imageUrl': 'https://old.example/pic.png'});
      final build = BuildProvider(storage: storage)..addComponent(old);
      final favorites = FavoritesProvider(storage: storage)..toggle(old);

      final latest = {for (final p in catalog) p.id: p};
      build.syncWithCatalog(latest);
      favorites.syncWithCatalog(latest);

      expect(build.build[ComponentCategory.cpu]!.imageUrl, byId('cpu_001').imageUrl);
      expect(favorites.items.single.imageUrl, byId('cpu_001').imageUrl);
    });

    test('cached catalog is shown when the API is offline', () async {
      final storage = await StorageService.create();
      await storage.saveCatalogCache(catalog);

      final provider = ProductProvider(
        storage: storage,
        api: ApiService(
          baseUrl: 'https://x.test',
          client: MockClient((_) async => throw http.ClientException('offline')),
        ),
      );
      await provider.init();
      expect(provider.state, LoadState.success);
      expect(provider.isFromCache, isTrue);
      expect(provider.errorMessage, isNotNull);
      expect(provider.products.length, catalog.length);
    });

    test('no cache + offline = error state; retry recovers', () async {
      final storage = await StorageService.create();
      var online = false;
      final provider = ProductProvider(
        storage: storage,
        api: ApiService(
          baseUrl: 'https://x.test',
          client: MockClient((_) async {
            if (!online) throw http.ClientException('offline');
            return http.Response.bytes(catalogJson.codeUnits, 200);
          }),
        ),
      );
      await provider.init();
      expect(provider.state, LoadState.error);

      online = true;
      await provider.loadProducts(); // Retry button
      expect(provider.state, LoadState.success);
      expect(provider.isFromCache, isFalse);
    });
  });
}
