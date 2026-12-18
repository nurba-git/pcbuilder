import 'package:flutter/material.dart';

import '../l10n/tr.dart';

/// The eight component categories a PC build is made of.
enum ComponentCategory {
  cpu('CPU', 'Processor', Icons.memory),
  gpu('GPU', 'Graphics card', Icons.videogame_asset_outlined),
  motherboard('Motherboard', 'Motherboard', Icons.developer_board),
  ram('RAM', 'Memory', Icons.view_week_outlined),
  storage('Storage', 'Storage', Icons.storage_rounded),
  psu('PSU', 'Power supply', Icons.power_outlined),
  pcCase('Case', 'PC case', Icons.computer_outlined),
  cooler('Cooler', 'CPU cooler', Icons.ac_unit_rounded);

  const ComponentCategory(this.apiName, this.label, this.icon);

  /// Value used in the REST API JSON ("CPU", "GPU", ...).
  final String apiName;

  /// Human readable name shown in the UI.
  final String label;
  final IconData icon;

  static ComponentCategory? fromApi(String? value) {
    if (value == null) return null;
    final v = value.trim().toLowerCase();
    for (final c in ComponentCategory.values) {
      if (c.apiName.toLowerCase() == v || c.name.toLowerCase() == v) return c;
    }
    // Accept a few common aliases from other APIs.
    const aliases = {
      'processor': ComponentCategory.cpu,
      'graphics card': ComponentCategory.gpu,
      'video card': ComponentCategory.gpu,
      'memory': ComponentCategory.ram,
      'ssd': ComponentCategory.storage,
      'hdd': ComponentCategory.storage,
      'power supply': ComponentCategory.psu,
      'pc case': ComponentCategory.pcCase,
      'cpu cooler': ComponentCategory.cooler,
    };
    return aliases[v];
  }
}

/// A single PC component returned by the REST API.
class Product {
  const Product({
    required this.id,
    required this.name,
    required this.category,
    required this.brand,
    required this.price,
    required this.imageUrl,
    required this.description,
    required this.specifications,
    this.images = const [],
    this.isDemoPrice = true,
  });

  final String id;
  final String name;
  final ComponentCategory category;
  final String brand;

  /// Price in KZT. Demonstration value unless [isDemoPrice] is false.
  final double price;
  final String imageUrl;
  final String description;

  /// Technical specifications (socket, tdp, memoryType, ...).
  final Map<String, dynamic> specifications;

  /// Extra images for the details carousel (may be empty).
  final List<String> images;
  final bool isDemoPrice;

  /// All images: the main one first, then the gallery without duplicates.
  List<String> get allImages => {imageUrl, ...images}.where((e) => e.isNotEmpty).toList();

  /// Returns a copy whose relative image paths are turned into absolute URLs
  /// (e.g. "images/cpu_001.png" + catalog URL -> "https://host/api/images/cpu_001.png").
  Product withResolvedImages(Uri base) {
    String resolve(String url) => url.isEmpty || Uri.parse(url).hasScheme ? url : base.resolve(url).toString();
    return Product(
      id: id,
      name: name,
      category: category,
      brand: brand,
      price: price,
      imageUrl: resolve(imageUrl),
      description: description,
      specifications: specifications,
      images: images.map(resolve).toList(),
      isDemoPrice: isDemoPrice,
    );
  }

  /// Type-safe factory. Throws [FormatException] for invalid required fields
  /// so a single broken record can be skipped by the API layer.
  factory Product.fromJson(Map<String, dynamic> json) {
    final category = ComponentCategory.fromApi(json['category'] as String?);
    if (category == null) {
      throw FormatException('Unknown category: ${json['category']}');
    }
    final id = json['id'];
    final name = json['name'];
    final price = json['price'];
    if (id is! String || name is! String || price is! num) {
      throw FormatException('Invalid product record: $json');
    }
    final rawSpecs = json['specifications'];
    final rawImages = json['images'];
    return Product(
      id: id,
      name: name,
      category: category,
      brand: (json['brand'] as String?) ?? 'Unknown',
      // Safe numeric conversion: the API may send 95000 (int) or 95000.0.
      price: (json['price'] as num).toDouble(),
      imageUrl: (json['imageUrl'] as String?) ?? '',
      description: (json['description'] as String?) ?? '',
      specifications: rawSpecs is Map ? Map<String, dynamic>.from(rawSpecs) : const {},
      images: rawImages is List ? rawImages.whereType<String>().toList() : const [],
      isDemoPrice: (json['isDemoPrice'] as bool?) ?? true,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'category': category.apiName,
    'brand': brand,
    'price': price,
    'imageUrl': imageUrl,
    'description': description,
    'specifications': specifications,
    'images': images,
    'isDemoPrice': isDemoPrice,
  };

  // ---- Safe specification getters (return null when missing/invalid) ----

  String? specString(String key) {
    final v = specifications[key];
    if (v == null) return null;
    final s = v.toString().trim();
    return s.isEmpty ? null : s;
  }

  double? specNum(String key) {
    final v = specifications[key];
    if (v is num) return v.toDouble();
    if (v is String) return double.tryParse(v);
    return null;
  }

  int? specInt(String key) => specNum(key)?.round();

  bool? specBool(String key) {
    final v = specifications[key];
    if (v is bool) return v;
    if (v is String) {
      if (v.toLowerCase() == 'true') return true;
      if (v.toLowerCase() == 'false') return false;
    }
    return null;
  }

  /// Returns a list spec; a single string value becomes a one-item list.
  List<String>? specList(String key) {
    final v = specifications[key];
    if (v is List) return v.map((e) => e.toString()).toList();
    if (v is String && v.isNotEmpty) return [v];
    return null;
  }

  /// Relative performance tier 1–10 (editorial estimate used for ranking
  /// only; never shown as FPS or benchmark scores).
  int get tier => specInt('tier') ?? 0;

  /// Two or three of the most important specs for compact cards.
  List<String> get keySpecs {
    switch (category) {
      case ComponentCategory.cpu:
        return [
          if (specString('socket') != null) specString('socket')!,
          if (specInt('cores') != null) '${specInt('cores')}C/${specInt('threads') ?? '?'}T',
          if (specNum('boostClock') != null) tr('{0} GHz', [specNum('boostClock')]),
        ];
      case ComponentCategory.gpu:
        return [
          if (specInt('vram') != null) tr('{0} GB VRAM', [specInt('vram')]),
          if (specInt('tdp') != null) '${specInt('tdp')} W',
        ];
      case ComponentCategory.motherboard:
        return [
          if (specString('socket') != null) specString('socket')!,
          if (specString('chipset') != null) specString('chipset')!,
          if (specString('formFactor') != null) specString('formFactor')!,
        ];
      case ComponentCategory.ram:
        return [
          if (specString('memoryType') != null) specString('memoryType')!,
          if (specInt('capacity') != null) '${specInt('capacity')} GB',
          if (specInt('speed') != null) '${specInt('speed')} MT/s',
        ];
      case ComponentCategory.storage:
        return [
          if (specString('type') != null) specString('type')!,
          if (specInt('capacity') != null) _capacityLabel(specInt('capacity')!),
          if (specString('interface') != null) specString('interface')!,
        ];
      case ComponentCategory.psu:
        return [
          if (specInt('wattage') != null) '${specInt('wattage')} W',
          if (specString('efficiency') != null) specString('efficiency')!,
        ];
      case ComponentCategory.pcCase:
        return [
          if (specList('supportedFormFactors') != null) specList('supportedFormFactors')!.first,
          if (specInt('maxGpuLength') != null) tr('GPU ≤ {0} mm', [specInt('maxGpuLength')]),
        ];
      case ComponentCategory.cooler:
        return [
          if (specString('type') != null) specString('type')!,
          if (specInt('tdpRating') != null) '${specInt('tdpRating')} W',
        ];
    }
  }

  static String _capacityLabel(int gb) => gb >= 1000 && gb % 1000 == 0 ? '${gb ~/ 1000} TB' : '$gb GB';

  @override
  bool operator ==(Object other) => other is Product && other.id == id;

  @override
  int get hashCode => id.hashCode;
}
