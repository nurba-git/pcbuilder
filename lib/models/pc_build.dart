import 'product.dart';

/// A PC configuration: at most one product per [ComponentCategory].
///
/// The class is immutable – every change returns a new object, which keeps
/// the providers simple and makes saved builds safe from accidental edits.
class PcBuild {
  PcBuild({
    required this.id,
    required this.name,
    Map<ComponentCategory, Product>? components,
    this.budget,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) : components = Map.unmodifiable(components ?? const {}),
       createdAt = createdAt ?? DateTime.now(),
       updatedAt = updatedAt ?? DateTime.now();

  factory PcBuild.empty({String name = 'My Build', double? budget}) =>
      PcBuild(id: DateTime.now().microsecondsSinceEpoch.toString(), name: name, budget: budget);

  final String id;
  final String name;
  final Map<ComponentCategory, Product> components;

  /// Optional maximum budget in KZT.
  final double? budget;
  final DateTime createdAt;
  final DateTime updatedAt;

  Product? operator [](ComponentCategory category) => components[category];

  bool get isEmpty => components.isEmpty;
  int get componentCount => components.length;

  double get totalPrice => components.values.fold(0.0, (sum, p) => sum + p.price);

  double? get remainingBudget => budget == null ? null : budget! - totalPrice;

  bool get isOverBudget => budget != null && totalPrice > budget!;

  /// Categories a working PC needs (GPU and cooler can be optional, see
  /// CompatibilityService).
  List<ComponentCategory> get missingCategories =>
      ComponentCategory.values.where((c) => !components.containsKey(c)).toList();

  PcBuild withComponent(Product product) {
    final updated = Map<ComponentCategory, Product>.from(components)..[product.category] = product;
    return copyWith(components: updated);
  }

  PcBuild withoutComponent(ComponentCategory category) {
    final updated = Map<ComponentCategory, Product>.from(components)..remove(category);
    return copyWith(components: updated);
  }

  PcBuild copyWith({
    String? id,
    String? name,
    Map<ComponentCategory, Product>? components,
    double? budget,
    bool clearBudget = false,
    DateTime? createdAt,
  }) {
    return PcBuild(
      id: id ?? this.id,
      name: name ?? this.name,
      components: components ?? this.components,
      budget: clearBudget ? null : (budget ?? this.budget),
      createdAt: createdAt ?? this.createdAt,
      updatedAt: DateTime.now(),
    );
  }

  factory PcBuild.fromJson(Map<String, dynamic> json) {
    final map = <ComponentCategory, Product>{};
    final raw = json['components'];
    if (raw is Map) {
      for (final entry in raw.entries) {
        final category = ComponentCategory.fromApi(entry.key.toString());
        if (category == null || entry.value is! Map) continue;
        try {
          map[category] = Product.fromJson(Map<String, dynamic>.from(entry.value as Map));
        } on FormatException {
          // Skip a corrupted component instead of losing the whole build.
        }
      }
    }
    return PcBuild(
      id: (json['id'] as String?) ?? DateTime.now().microsecondsSinceEpoch.toString(),
      name: (json['name'] as String?) ?? 'My Build',
      components: map,
      budget: (json['budget'] as num?)?.toDouble(),
      createdAt: DateTime.tryParse(json['createdAt'] as String? ?? ''),
      updatedAt: DateTime.tryParse(json['updatedAt'] as String? ?? ''),
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'budget': budget,
    'createdAt': createdAt.toIso8601String(),
    'updatedAt': updatedAt.toIso8601String(),
    'components': {for (final e in components.entries) e.key.apiName: e.value.toJson()},
  };
}
