import 'dart:convert';
import 'dart:io';

import 'package:pcbuilder/models/pc_build.dart';
import 'package:pcbuilder/models/product.dart';
import 'package:pcbuilder/services/api_service.dart';

/// Loads the same catalog the REST API serves (api/products.json).
List<Product> loadCatalog() => ApiService.parseProducts(File('api/products.json').readAsStringSync());

final List<Product> catalog = loadCatalog();

Product byId(String id) => catalog.firstWhere((p) => p.id == id);

PcBuild buildOf(List<String> ids, {double? budget}) {
  var build = PcBuild(id: 'test', name: 'Test', budget: budget);
  for (final id in ids) {
    build = build.withComponent(byId(id));
  }
  return build;
}

Product fakeProduct(String id, ComponentCategory category, Map<String, dynamic> specs, {double price = 10000}) =>
    Product.fromJson(
      jsonDecode(
        jsonEncode({
          'id': id,
          'name': 'Test $id',
          'category': category.apiName,
          'brand': 'Test',
          'price': price,
          'imageUrl': '',
          'description': '',
          'specifications': specs,
        }),
      ) as Map<String, dynamic>,
    );
