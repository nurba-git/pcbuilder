import '../l10n/tr.dart';
import '../models/compatibility_result.dart';
import '../models/pc_build.dart';
import '../models/product.dart';
import '../models/user_preferences.dart';
import '../utils/formatters.dart';
import 'compatibility_service.dart';
import 'smart_builder_service.dart';

/// Three strategies the user can choose from.
enum OptimizeMode {
  economy('Economy', 'Lowest sensible price: aims 15% under the budget'),
  balanced('Balanced', 'Fit the budget while losing as little performance as possible'),
  performance('Performance', 'Fit the budget; keep the CPU and GPU unless there is no other way');

  const OptimizeMode(this.label, this.description);
  final String label;
  final String description;
}

/// One swap made by the optimizer.
class Replacement {
  const Replacement({required this.category, required this.from, required this.to, required this.reason});

  final ComponentCategory category;
  final Product from;
  final Product to;
  final String reason;

  double get saved => from.price - to.price;
}

/// Result for one mode.
class OptimizationPlan {
  const OptimizationPlan({
    required this.mode,
    required this.original,
    required this.optimized,
    required this.replacements,
    required this.results,
    required this.target,
  });

  final OptimizeMode mode;
  final PcBuild original;
  final PcBuild optimized;
  final List<Replacement> replacements;
  final List<CompatibilityResult> results;
  final double target;

  double get saved => original.totalPrice - optimized.totalPrice;
  bool get fitsBudget => optimized.budget == null || optimized.totalPrice <= optimized.budget!;
  bool get hasChanges => replacements.isNotEmpty;
}

/// Greedy, rule-based budget optimizer.
///
/// Repeatedly swaps one component for a cheaper catalog part that keeps the
/// build free of red compatibility results, choosing the swap with the best
/// "money saved per performance lost" ratio, until the build fits the target.
class BudgetOptimizerService {
  const BudgetOptimizerService({this.compatibility = const CompatibilityService()});

  final CompatibilityService compatibility;

  static const _protectedInPerformance = {ComponentCategory.cpu, ComponentCategory.gpu};

  /// Performance-only score (no price penalty) for a purpose.
  static double performanceScore(PcBuild build, BuildPurpose purpose) =>
      SmartBuilderService.scoreBuild(build, UserPreferences(budget: 0, purpose: purpose));

  List<OptimizationPlan> optimizeAll({
    required PcBuild build,
    required List<Product> catalog,
    required double budget,
    BuildPurpose purpose = BuildPurpose.balanced,
  }) => [
    for (final mode in OptimizeMode.values)
      optimize(build: build, catalog: catalog, budget: budget, mode: mode, purpose: purpose),
  ];

  OptimizationPlan optimize({
    required PcBuild build,
    required List<Product> catalog,
    required double budget,
    required OptimizeMode mode,
    BuildPurpose purpose = BuildPurpose.balanced,
  }) {
    final original = build.copyWith(budget: budget);
    final target = mode == OptimizeMode.economy ? budget * 0.85 : budget;
    var current = original;

    // 1) Greedy: cheapest performance loss per tenge saved, until on target.
    for (var step = 0; step < 16 && current.totalPrice > target; step++) {
      final best =
          _bestSwap(current, catalog, purpose, mode, allowProtected: false) ??
          (mode == OptimizeMode.performance ? _bestSwap(current, catalog, purpose, mode, allowProtected: true) : null);
      if (best == null) break;
      current = current.withComponent(best.to);
    }

    // 2) Refine: greedy steps can overshoot, so give back performance where
    //    the target still allows (best part between the new and old price).
    if (current.totalPrice <= target) current = _refine(original, current, catalog, target, purpose);

    final replacements = <Replacement>[
      for (final c in ComponentCategory.values)
        if (original[c] != null && current[c] != null && original[c]!.id != current[c]!.id)
          Replacement(
            category: c,
            from: original[c]!,
            to: current[c]!,
            reason: _reason(c, original[c]!, current[c]!, purpose),
          ),
    ]..sort((a, b) => b.saved.compareTo(a.saved));

    return OptimizationPlan(
      mode: mode,
      original: original,
      optimized: current,
      replacements: replacements,
      results: compatibility.check(current),
      target: target,
    );
  }

  PcBuild _refine(PcBuild original, PcBuild current, List<Product> catalog, double target, BuildPurpose purpose) {
    var build = current;
    for (var pass = 0; pass < 2; pass++) {
      final changed = [
        for (final c in ComponentCategory.values)
          if (original[c] != null && build[c] != null && original[c]!.id != build[c]!.id) c,
      ];
      // Most valuable parts first, so the money goes where it matters.
      changed.sort((a, b) => original[b]!.price.compareTo(original[a]!.price));
      for (final c in changed) {
        final baseRed = _redCount(build);
        Product? best;
        var bestScore = performanceScore(build, purpose);
        for (final p in catalog) {
          if (p.category != c || p.price <= build[c]!.price || p.price > original[c]!.price) continue;
          if (!SmartBuilderService.hasCompleteSpecs(p) && p.id != original[c]!.id) continue;
          final candidate = build.withComponent(p);
          if (candidate.totalPrice > target || _redCount(candidate) > baseRed) continue;
          final score = performanceScore(candidate, purpose);
          if (score > bestScore + 1e-9) {
            bestScore = score;
            best = p;
          }
        }
        if (best != null) build = build.withComponent(best);
      }
    }
    return build;
  }

  Replacement? _bestSwap(
    PcBuild build,
    List<Product> catalog,
    BuildPurpose purpose,
    OptimizeMode mode, {
    required bool allowProtected,
  }) {
    final baseScore = performanceScore(build, purpose);
    final baseRed = _redCount(build);
    Replacement? best;
    double bestValue = double.negativeInfinity;

    for (final entry in build.components.entries) {
      final category = entry.key;
      final from = entry.value;
      if (mode == OptimizeMode.performance && !allowProtected && _protectedInPerformance.contains(category)) continue;

      for (final to in catalog) {
        if (to.category != category || to.price >= from.price || to.id == from.id) continue;
        if (!SmartBuilderService.hasCompleteSpecs(to)) continue;
        final candidate = build.withComponent(to);
        if (_redCount(candidate) > baseRed) continue;

        final saved = from.price - to.price;
        final loss = (baseScore - performanceScore(candidate, purpose)).clamp(0.0, double.infinity);
        final weight = mode == OptimizeMode.performance && _protectedInPerformance.contains(category) ? 3.0 : 1.0;
        // Economy cares about money first, the others about performance.
        final value = mode == OptimizeMode.economy ? saved / (loss * 0.5 + 0.05) : saved / (loss * weight + 0.02);
        if (value > bestValue) {
          bestValue = value;
          best = Replacement(category: category, from: from, to: to, reason: _reason(category, from, to, purpose));
        }
      }
    }
    return best;
  }

  int _redCount(PcBuild b) => compatibility.check(b).where((r) => r.status == CompatibilityStatus.incompatible).length;

  String _reason(ComponentCategory category, Product from, Product to, BuildPurpose purpose) {
    final saved = Formatters.kzt(from.price - to.price);
    switch (category) {
      case ComponentCategory.cpu:
      case ComponentCategory.gpu:
        final diff = from.tier - to.tier;
        final impact = diff <= 0
            ? 'similar relative performance'
            : diff == 1
            ? 'one tier lower — a small difference'
            : tr('{0} tiers lower — noticeable for {1}', [diff, tr(purpose.label).toLowerCase()]);
        return tr('Saves {0}; {1} (tier {2} vs {3}).', [saved, impact, to.tier, from.tier]);
      case ComponentCategory.ram:
        final a = from.specInt('capacity') ?? 0;
        final b = to.specInt('capacity') ?? 0;
        return b >= a
            ? tr('Saves {0} with the same {1} GB capacity (slower or plainer kit).', [saved, b])
            : tr('Saves {0}; {1} GB instead of {2} GB.', [saved, b, a]);
      case ComponentCategory.storage:
        return tr('Saves {0}; {1} GB {2} instead of {3} GB {4}.', [
          saved,
          to.specInt('capacity'),
          to.specString('interface'),
          from.specInt('capacity'),
          from.specString('interface'),
        ]);
      case ComponentCategory.psu:
        return tr('Saves {0}; {1} W still covers the recommended capacity.', [saved, to.specInt('wattage')]);
      case ComponentCategory.motherboard:
        return tr('Saves {0}; same socket and memory type, fewer extra features.', [saved]);
      case ComponentCategory.pcCase:
        return tr('Saves {0}; still fits the motherboard, GPU and cooler.', [saved]);
      case ComponentCategory.cooler:
        return tr('Saves {0}; still rated for this CPU and fits the case.', [saved]);
    }
  }
}
