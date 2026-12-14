import '../models/compatibility_result.dart';
import '../models/pc_build.dart';
import '../models/product.dart';
import '../models/user_preferences.dart';
import 'compatibility_service.dart';
import 'smart_builder_service.dart';

/// One recommended upgrade.
class UpgradeSuggestion {
  const UpgradeSuggestion({
    required this.category,
    required this.product,
    required this.reason,
    required this.totalCost,
    required this.scoreGain,
    this.current,
    this.extraPsu,
  });

  final ComponentCategory category;
  final Product? current;
  final Product product;

  /// Required PSU upgrade when the new part needs more power.
  final Product? extraPsu;
  final String reason;
  final double totalCost;

  /// Improvement of the purpose score (used for ranking only).
  final double scoreGain;
}

/// Suggests upgrades for an existing PC.
///
/// For every upgradeable part it tries each better catalog item that fits
/// the budget and keeps the build free of red compatibility results (adding
/// a PSU upgrade if only power is the problem). Suggestions are ranked by
/// score gain per 100 000 ₸ and explained in plain language. No FPS numbers
/// or bottleneck percentages are invented.
class UpgradeAdvisorService {
  const UpgradeAdvisorService({this.compatibility = const CompatibilityService()});

  final CompatibilityService compatibility;

  static const _upgradeable = [
    ComponentCategory.gpu,
    ComponentCategory.cpu,
    ComponentCategory.ram,
    ComponentCategory.storage,
  ];

  /// General observations about the current build (no purchase needed).
  List<String> analyze(PcBuild build, BuildPurpose purpose) {
    final w = PurposeWeights.of(purpose);
    final notes = <String>[];
    final cpu = build[ComponentCategory.cpu];
    final gpu = build[ComponentCategory.gpu];
    final ram = build[ComponentCategory.ram];
    final storage = build[ComponentCategory.storage];

    final ramGb = ram?.specInt('capacity');
    if (ramGb != null && ramGb < w.recommendedRamGb) {
      notes.add('RAM: $ramGb GB is below the ${w.recommendedRamGb} GB recommended for ${purpose.label}.');
    }
    if (w.needsDedicatedGpu && gpu == null) {
      notes.add('No graphics card: ${purpose.label} benefits a lot from a dedicated GPU.');
    }
    if (cpu != null && gpu != null && purpose == BuildPurpose.gaming && gpu.tier + 2 < cpu.tier) {
      notes.add(
        'The graphics card is noticeably weaker than the processor. In games the GPU usually '
        'limits performance first, so a GPU upgrade gives the biggest improvement.',
      );
    }
    if (cpu != null && gpu != null && cpu.tier + 3 < gpu.tier) {
      notes.add(
        'The processor is much weaker than the graphics card; the CPU may hold the GPU back in '
        'CPU-heavy games and workloads.',
      );
    }
    if (storage != null && (storage.specString('type') ?? '').toUpperCase() == 'HDD') {
      notes.add('System drive is a hard disk. An SSD makes boot and app loading dramatically faster.');
    }
    if (purpose == BuildPurpose.programming && cpu != null && cpu.tier < 6) {
      notes.add('Programming: more CPU cores shorten compile and build times.');
    }
    final red = compatibility.check(build).where((r) => r.status == CompatibilityStatus.incompatible);
    for (final r in red) {
      notes.add('Fix first: ${r.title} - ${r.solution ?? r.description}');
    }
    if (notes.isEmpty) notes.add('This configuration is well balanced for ${purpose.label}.');
    return notes;
  }

  List<UpgradeSuggestion> suggest({
    required PcBuild build,
    required List<Product> catalog,
    required UserPreferences prefs,
    int limit = 5,
  }) {
    final baseScore = SmartBuilderService.scoreBuild(build, prefs);
    final psus = catalog.where((p) => p.category == ComponentCategory.psu).toList()
      ..sort((a, b) => a.price.compareTo(b.price));
    final suggestions = <UpgradeSuggestion>[];

    for (final category in _upgradeable) {
      final current = build[category];
      UpgradeSuggestion? bestForCategory;

      for (final candidate in catalog.where((p) => p.category == category)) {
        if (current != null && candidate.id == current.id) continue;
        if (_partScore(candidate, build, category) <= _partScore(current, build, category)) continue;
        if (candidate.price > prefs.budget) continue;

        var upgraded = build.withComponent(candidate);
        Product? extraPsu;
        if (_hasRed(upgraded)) {
          // Maybe only the PSU is too weak – try adding a PSU upgrade.
          final redCodes = _redCodes(upgraded);
          if (!redCodes.every((c) => c.startsWith('psu_'))) continue;
          extraPsu = psus.cast<Product?>().firstWhere(
            (p) => !_hasRed(upgraded.withComponent(p!)) && p.price + candidate.price <= prefs.budget,
            orElse: () => null,
          );
          if (extraPsu == null) continue;
          upgraded = upgraded.withComponent(extraPsu);
        }

        // Score with the purchase cost only (not the whole PC price).
        final gain =
            SmartBuilderService.scoreBuild(upgraded, prefs) -
            baseScore +
            // Undo the price penalty difference so the score reflects performance.
            PurposeWeights.of(prefs.purpose).pricePenalty * (upgraded.totalPrice - build.totalPrice) / prefs.budget;
        if (gain <= 0.05) continue;
        final cost = candidate.price + (extraPsu?.price ?? 0);
        final value = gain / (cost / 100000);
        final suggestion = UpgradeSuggestion(
          category: category,
          current: current,
          product: candidate,
          extraPsu: extraPsu,
          totalCost: cost,
          scoreGain: value,
          reason: _reason(category, current, candidate, extraPsu, prefs.purpose),
        );
        if (bestForCategory == null || suggestion.scoreGain > bestForCategory.scoreGain) {
          bestForCategory = suggestion;
        }
      }
      if (bestForCategory != null) suggestions.add(bestForCategory);
    }

    suggestions.sort((a, b) => b.scoreGain.compareTo(a.scoreGain));
    return suggestions.take(limit).toList();
  }

  double _partScore(Product? p, PcBuild build, ComponentCategory category) {
    switch (category) {
      case ComponentCategory.cpu:
        return SmartBuilderService.cpuScore(p);
      case ComponentCategory.gpu:
        return SmartBuilderService.gpuScore(p, build[ComponentCategory.cpu]);
      case ComponentCategory.ram:
        return SmartBuilderService.ramScore(p);
      case ComponentCategory.storage:
        return SmartBuilderService.storageScore(p);
      default:
        return 0;
    }
  }

  bool _hasRed(PcBuild b) => compatibility.check(b).any((r) => r.status == CompatibilityStatus.incompatible);

  Set<String> _redCodes(PcBuild b) =>
      compatibility.check(b).where((r) => r.status == CompatibilityStatus.incompatible).map((r) => r.code).toSet();

  String _reason(ComponentCategory category, Product? current, Product next, Product? psu, BuildPurpose purpose) {
    final w = PurposeWeights.of(purpose);
    final buffer = StringBuffer();
    switch (category) {
      case ComponentCategory.gpu:
        buffer.write(
          current == null
              ? 'Adds a dedicated graphics card (tier ${next.tier}/10). '
              : 'Moves from GPU tier ${current.tier} to ${next.tier} (relative tiers). ',
        );
        buffer.write('The GPU carries ${(w.gpu * 100).round()}% of the score for ${purpose.label}.');
      case ComponentCategory.cpu:
        buffer.write(
          'Moves from CPU tier ${current?.tier ?? 0} to ${next.tier}'
          '${next.specInt('cores') != null ? ' with ${next.specInt('cores')} cores' : ''}. ',
        );
        buffer.write('Uses your current motherboard socket, so no board change is needed.');
      case ComponentCategory.ram:
        buffer.write(
          'Increases memory from ${current?.specInt('capacity') ?? 0} GB to ${next.specInt('capacity')} GB '
          '(${w.recommendedRamGb} GB recommended for ${purpose.label}). It matches your board\'s memory type.',
        );
      case ComponentCategory.storage:
        buffer.write(
          '${next.specString('type')} ${next.specString('interface')} with '
          '${next.specInt('capacity')} GB: more space and faster loading.',
        );
      default:
        break;
    }
    if (psu != null) {
      buffer.write(' Requires a stronger power supply: ${psu.name} is included in the cost.');
    }
    return buffer.toString();
  }
}
