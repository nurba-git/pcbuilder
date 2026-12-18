import 'package:flutter/foundation.dart';

import '../models/compatibility_result.dart';
import '../models/pc_build.dart';
import '../models/product.dart';
import '../services/compatibility_service.dart';
import '../services/storage_service.dart';

/// The build the user is currently assembling ("My Build").
///
/// Every change recalculates compatibility, price and power immediately,
/// persists the build and calls notifyListeners() so all screens update.
class BuildProvider extends ChangeNotifier {
  BuildProvider({required StorageService storage, CompatibilityService compatibility = const CompatibilityService()})
    : _storage = storage,
      _compatibility = compatibility {
    _build = _storage.loadCurrentBuild() ?? PcBuild.empty(budget: _storage.loadBudget());
    _recalculate();
  }

  final StorageService _storage;
  final CompatibilityService _compatibility;

  late PcBuild _build;
  List<CompatibilityResult> _results = const [];
  PowerEstimate _power = const PowerEstimate(totalWatts: 0, recommendedPsu: 0, breakdown: {}, missingData: false);

  PcBuild get build => _build;
  List<CompatibilityResult> get results => _results;
  List<CompatibilityResult> get problems => _results.where((r) => r.isProblem).toList();
  PowerEstimate get power => _power;
  double get totalPrice => _build.totalPrice;
  double? get budget => _build.budget;
  int get componentCount => _build.componentCount;
  CompatibilityStatus get overallStatus => CompatibilityResult.overall(_results);
  String get summary => CompatibilityService.summary(_results);

  bool contains(Product product) => _build[product.category]?.id == product.id;
  Product? componentFor(ComponentCategory category) => _build[category];

  /// Compatibility of a product with the current build (details screen).
  List<CompatibilityResult> checkCandidate(Product product) => _compatibility.checkCandidate(_build, product);

  /// Adds or replaces the component of the product's category.
  /// Returns the replaced product, if any.
  Product? addComponent(Product product) {
    final previous = _build[product.category];
    _update(_build.withComponent(product));
    return previous?.id == product.id ? null : previous;
  }

  void removeComponent(ComponentCategory category) => _update(_build.withoutComponent(category));

  void clear() => _update(PcBuild.empty(budget: _build.budget));

  void setBudget(double? value) {
    _update(value == null ? _build.copyWith(clearBudget: true) : _build.copyWith(budget: value));
    _storage.saveBudget(value);
  }

  void rename(String name) => _update(_build.copyWith(name: name));

  /// Replaces the whole build (Smart Builder result or editing a saved build).
  void loadBuild(PcBuild build) => _update(build);

  /// Replaces stored components with their latest catalog data (new photo,
  /// price or specs). Returns true if something changed.
  bool syncWithCatalog(Map<String, Product> latest) {
    final updated = refreshBuild(_build, latest);
    if (identical(updated, _build)) return false;
    _update(updated);
    return true;
  }

  void _update(PcBuild build) {
    _build = build;
    _recalculate();
    _storage.saveCurrentBuild(_build);
    notifyListeners();
  }

  /// The compatibility texts are made in the current language, so they are
  /// made again when the user picks another language.
  void retranslate() {
    _recalculate();
    notifyListeners();
  }

  void _recalculate() {
    _results = _compatibility.check(_build);
    _power = _compatibility.estimatePower(_build);
  }
}

/// Returns [build] with every component replaced by its latest catalog
/// version, or the same object if nothing changed.
PcBuild refreshBuild(PcBuild build, Map<String, Product> latest) {
  var changed = false;
  final components = <ComponentCategory, Product>{};
  for (final entry in build.components.entries) {
    final fresh = latest[entry.value.id];
    if (fresh != null && fresh.category == entry.key && !_sameData(fresh, entry.value)) {
      components[entry.key] = fresh;
      changed = true;
    } else {
      components[entry.key] = entry.value;
    }
  }
  return changed ? build.copyWith(components: components) : build;
}

bool _sameData(Product a, Product b) => a.toJson().toString() == b.toJson().toString();
