import 'dart:math' as math;

import '../models/compatibility_result.dart';
import '../models/pc_build.dart';
import '../models/product.dart';
import '../models/user_preferences.dart';
import '../utils/formatters.dart';
import 'compatibility_service.dart';

/// How much each part matters for a purpose (weights sum to 1.0) plus how
/// strongly a lower price is preferred.
class PurposeWeights {
  const PurposeWeights({
    required this.cpu,
    required this.gpu,
    required this.ram,
    required this.storage,
    required this.pricePenalty,
    required this.minRamGb,
    required this.recommendedRamGb,
    required this.needsDedicatedGpu,
    this.cpuCap = 10,
    this.gpuCap = 10,
    this.ramCap = 10,
    this.storageCap = 10,
  });

  final double cpu;
  final double gpu;
  final double ram;
  final double storage;

  /// Score subtracted per 100 % of the budget spent. High for office PCs
  /// (cheaper is better), low for gaming (spend for performance).
  final double pricePenalty;
  final int minRamGb;
  final int recommendedRamGb;
  final bool needsDedicatedGpu;

  /// "Good enough" ceilings: part scores above the cap add nothing, so the
  /// builder does not overspend (e.g. an office PC never needs a tier-9 CPU).
  final double cpuCap;
  final double gpuCap;
  final double ramCap;
  final double storageCap;

  static PurposeWeights of(BuildPurpose purpose) {
    switch (purpose) {
      case BuildPurpose.gaming:
        return const PurposeWeights(
          cpu: 0.25,
          gpu: 0.55,
          ram: 0.10,
          storage: 0.10,
          pricePenalty: 0.5,
          minRamGb: 16,
          recommendedRamGb: 32,
          needsDedicatedGpu: true,
        );
      case BuildPurpose.programming:
        return const PurposeWeights(
          cpu: 0.45,
          gpu: 0.05,
          ram: 0.30,
          storage: 0.20,
          pricePenalty: 0.5,
          minRamGb: 16,
          recommendedRamGb: 32,
          needsDedicatedGpu: false,
          gpuCap: 3,
        );
      case BuildPurpose.office:
        return const PurposeWeights(
          cpu: 0.40,
          gpu: 0.00,
          ram: 0.30,
          storage: 0.30,
          pricePenalty: 4.0,
          minRamGb: 8,
          recommendedRamGb: 16,
          needsDedicatedGpu: false,
          cpuCap: 6,
          gpuCap: 0,
          ramCap: 6,
          storageCap: 7,
        );
      case BuildPurpose.design:
        return const PurposeWeights(
          cpu: 0.35,
          gpu: 0.25,
          ram: 0.25,
          storage: 0.15,
          pricePenalty: 0.5,
          minRamGb: 16,
          recommendedRamGb: 32,
          needsDedicatedGpu: true,
        );
      case BuildPurpose.video:
        return const PurposeWeights(
          cpu: 0.35,
          gpu: 0.30,
          ram: 0.20,
          storage: 0.15,
          pricePenalty: 0.5,
          minRamGb: 16,
          recommendedRamGb: 32,
          needsDedicatedGpu: true,
        );
      case BuildPurpose.balanced:
        return const PurposeWeights(
          cpu: 0.30,
          gpu: 0.30,
          ram: 0.20,
          storage: 0.20,
          pricePenalty: 1.0,
          minRamGb: 16,
          recommendedRamGb: 32,
          needsDedicatedGpu: false,
        );
    }
  }
}

/// Result of a Smart Builder run.
class BuilderResult {
  const BuilderResult({
    required this.success,
    required this.message,
    this.build,
    this.score = 0,
    this.explanation = const [],
    this.reasons = const {},
    this.compatibility = const [],
    this.power,
    this.cheapestPossible,
  });

  final bool success;
  final String message;
  final PcBuild? build;
  final double score;

  /// Plain-language reasons for the chosen parts.
  final List<String> explanation;

  /// Why each component was chosen, shown next to the part in the review.
  final Map<ComponentCategory, String> reasons;
  final List<CompatibilityResult> compatibility;
  final PowerEstimate? power;

  /// When no build fits the budget: price of the cheapest valid build.
  final double? cheapestPossible;
}

/// Transparent rule-based PC configurator (no AI / ML).
///
/// Algorithm:
///  1. Filter the catalog by brand preferences; skip parts with missing specs.
///  2. Enumerate every CPU × GPU × motherboard × RAM × storage combination
///     whose parts are directly compatible (socket, chipset, memory type,
///     slots, storage interface) and that meets the purpose's minimum RAM.
///  3. For each combination add the cheapest cooler (only if needed), case
///     and PSU that make the build fully compatible.
///  4. Drop builds over budget or with any red (incompatible) result.
///  5. Score = Σ weight × min(part score, purpose cap) − price penalty − balance penalty
///     − 0.3 per warning. The highest score wins; ties go to the cheaper.
class SmartBuilderService {
  const SmartBuilderService({this.compatibility = const CompatibilityService()});

  final CompatibilityService compatibility;

  // ------------------------------------------------------- Part scores
  /// CPU and GPU use their relative tier (1–10). No dedicated GPU scores 1
  /// when the CPU has integrated graphics.
  static double cpuScore(Product? cpu) => (cpu?.tier ?? 0).toDouble();

  static double gpuScore(Product? gpu, Product? cpu) {
    if (gpu != null) return gpu.tier.toDouble();
    return (cpu?.specBool('integratedGraphics') ?? false) ? 1 : 0;
  }

  /// 8 GB → 3, 16 GB → 6, 32 GB → 9, 64 GB → 10.
  static double ramScore(Product? ram) {
    final gb = ram?.specInt('capacity');
    if (gb == null || gb <= 0) return 0;
    return (3 * (math.log(gb / 4) / math.ln2)).clamp(0, 10).toDouble();
  }

  /// 500 GB → 4, 1 TB → 6, 2 TB → 8, +1 for NVMe, −3 for HDD.
  static double storageScore(Product? storage) {
    if (storage == null) return 0;
    final gb = storage.specInt('capacity') ?? 0;
    var score = gb <= 0 ? 0.0 : 6 + 2 * (math.log(gb / 1000) / math.ln2);
    final iface = (storage.specString('interface') ?? '').toLowerCase();
    if (iface.contains('nvme')) score += 1;
    if ((storage.specString('type') ?? '').toUpperCase() == 'HDD') score -= 3;
    return score.clamp(0, 10).toDouble();
  }

  static double scoreBuild(PcBuild build, UserPreferences prefs, {int warnings = 0}) {
    final w = PurposeWeights.of(prefs.purpose);
    final cpu = build[ComponentCategory.cpu];
    final gpu = build[ComponentCategory.gpu];
    var score =
        w.cpu * math.min(cpuScore(cpu), w.cpuCap) +
        w.gpu * math.min(gpuScore(gpu, cpu), w.gpuCap) +
        w.ram * math.min(ramScore(build[ComponentCategory.ram]), w.ramCap) +
        w.storage * math.min(storageScore(build[ComponentCategory.storage]), w.storageCap);

    if (prefs.budget > 0) score -= w.pricePenalty * (build.totalPrice / prefs.budget);

    // Balance rule: a big gap between CPU and GPU wastes money.
    if (gpu != null && cpu != null) {
      final gap = (cpu.tier - gpu.tier).abs();
      if (gap > 3) score -= 0.3 * (gap - 3);
    }
    score -= 0.3 * warnings;

    // Efficiency priority: every 100 W of estimated peak draw costs 0.25 points.
    if (prefs.priority == BuildPriority.efficiency) {
      score -= 0.25 * (const CompatibilityService().estimatePower(build).totalWatts / 100);
    }
    return score;
  }

  // ------------------------------------------------------------ Build
  BuilderResult generate(List<Product> catalog, UserPreferences prefs) {
    final best = _search(catalog, prefs, prefs.budget);
    if (best != null) {
      return BuilderResult(
        success: true,
        message: 'Best ${prefs.purpose.label.toLowerCase()} configuration within ${Formatters.kzt(prefs.budget)}.',
        build: best.build,
        score: best.score,
        compatibility: best.results,
        power: compatibility.estimatePower(best.build),
        explanation: _explain(best.build, prefs),
        reasons: _reasons(best.build, prefs),
      );
    }

    // Nothing fits: find the cheapest valid configuration to explain why.
    final cheapest = _search(catalog, prefs, double.infinity, cheapestOnly: true);
    if (cheapest == null) {
      return BuilderResult(
        success: false,
        message:
            'The catalog has no fully compatible ${prefs.purpose.label.toLowerCase()} configuration '
            'with the selected preferences. Try "Any" brand, a lower game quality, or reload the catalog.',
      );
    }
    final price = cheapest.build.totalPrice;
    return BuilderResult(
      success: false,
      cheapestPossible: price,
      message:
          'No compatible ${prefs.purpose.label.toLowerCase()} configuration fits '
          '${Formatters.kzt(prefs.budget)}. The cheapest compatible option in the catalog costs '
          '${Formatters.kzt(price)} (${Formatters.kzt(price - prefs.budget)} more). '
          'Increase the budget, change the purpose or remove brand preferences.',
    );
  }

  _Candidate? _search(List<Product> catalog, UserPreferences prefs, double budget, {bool cheapestOnly = false}) {
    final w = PurposeWeights.of(prefs.purpose);
    List<Product> of(ComponentCategory c) =>
        catalog.where((p) => p.category == c && hasCompleteSpecs(p)).toList()
          ..sort((a, b) => a.price.compareTo(b.price));

    final cpuBrands = prefs.allowedCpuBrands;
    final gpuBrands = prefs.allowedGpuBrands;
    final minRam = math.max(w.minRamGb, prefs.minRamGb);
    final cpus = of(ComponentCategory.cpu)
        .where((p) => cpuBrands == null || cpuBrands.contains(p.brand))
        .where((p) => p.tier >= prefs.minCpuTier)
        .toList();
    final gpus = of(ComponentCategory.gpu)
        .where((p) => gpuBrands == null || gpuBrands.contains(p.specString('chipBrand') ?? p.brand))
        .where((p) => p.tier >= prefs.minGpuTier)
        .toList();
    final boards = of(ComponentCategory.motherboard);
    final rams = of(ComponentCategory.ram).where((r) => (r.specInt('capacity') ?? 0) >= minRam).toList();
    final storages = of(ComponentCategory.storage);
    final psus = of(ComponentCategory.psu);
    final cases = of(ComponentCategory.pcCase);
    final coolers = of(ComponentCategory.cooler);

    final minPsu = psus.isEmpty ? 0.0 : psus.first.price;
    final minCase = cases.isEmpty ? 0.0 : cases.first.price;

    _Candidate? best;
    for (final cpu in cpus) {
      final gpuOptions = <Product?>[
        if (!w.needsDedicatedGpu && prefs.minGpuTier == 0 && (cpu.specBool('integratedGraphics') ?? false)) null,
        ...gpus,
      ];
      for (final board in boards) {
        if (_isRed(compatibility.checkSocket(cpu, board))) continue;
        if (_isRed(compatibility.checkChipset(cpu, board))) continue;
        for (final ram in rams) {
          if (_isRed(compatibility.checkMemoryType(board, ram))) continue;
          if (_isRed(compatibility.checkMemorySlots(board, ram))) continue;
          for (final storage in storages) {
            if (_isRed(compatibility.checkStorageInterface(board, storage))) continue;
            for (final gpu in gpuOptions) {
              final partial = cpu.price + board.price + ram.price + storage.price + (gpu?.price ?? 0);
              if (partial + minPsu + minCase > budget) continue;

              final build = _completeBuild(cpu, gpu, board, ram, storage, psus, cases, coolers, prefs.purpose);
              if (build == null || build.totalPrice > budget) continue;

              final results = compatibility.check(build);
              if (results.any((r) => r.status == CompatibilityStatus.incompatible)) continue;
              final warnings = results.where((r) => r.status == CompatibilityStatus.warning).length;

              final score = cheapestOnly ? -build.totalPrice : scoreBuild(build, prefs, warnings: warnings);
              final candidate = _Candidate(
                build.copyWith(budget: prefs.budget.isFinite ? prefs.budget : null),
                score,
                results,
              );
              if (best == null ||
                  score > best.score + 1e-9 ||
                  ((score - best.score).abs() < 1e-9 && build.totalPrice < best.build.totalPrice)) {
                best = candidate;
              }
            }
          }
        }
      }
    }
    return best;
  }

  /// Adds the cheapest suitable cooler, case and PSU to the core parts.
  PcBuild? _completeBuild(
    Product cpu,
    Product? gpu,
    Product board,
    Product ram,
    Product storage,
    List<Product> psus,
    List<Product> cases,
    List<Product> coolers,
    BuildPurpose purpose,
  ) {
    var build = PcBuild(
      id: DateTime.now().microsecondsSinceEpoch.toString(),
      name: 'Smart Build',
    ).withComponent(cpu).withComponent(board).withComponent(ram).withComponent(storage);
    if (gpu != null) build = build.withComponent(gpu);

    // Cooler: keep the boxed one for light purposes when it is adequate.
    final cpuPower = cpu.specNum('maxPower') ?? cpu.specNum('tdp') ?? 999;
    final boxedOk =
        (cpu.specBool('includesCooler') ?? false) &&
        cpuPower <= 90 &&
        (purpose == BuildPurpose.office || purpose == BuildPurpose.programming || purpose == BuildPurpose.balanced);
    final coolerOptions = <Product?>[
      if (boxedOk) null,
      ...coolers.where(
        (c) =>
            !_isRed(compatibility.checkCoolerSocket(cpu, c)) &&
            compatibility.checkCoolerCapacity(cpu, c).status == CompatibilityStatus.compatible,
      ),
    ];
    if (coolerOptions.isEmpty) return null;

    // Case: cheapest that fits the board, the GPU and the cooler.
    for (final cooler in coolerOptions) {
      final withCooler = cooler == null ? build : build.withComponent(cooler);
      Product? chosenCase;
      for (final c in cases) {
        if (_isRed(compatibility.checkFormFactor(board, c))) continue;
        if (gpu != null && compatibility.checkGpuLength(gpu, c).status != CompatibilityStatus.compatible) continue;
        if (cooler != null && _isRed(compatibility.checkCoolerFit(cooler, c))) continue;
        chosenCase = c;
        break;
      }
      if (chosenCase == null) continue;
      final withCase = withCooler.withComponent(chosenCase);

      // PSU: cheapest with enough wattage (incl. safety margin) and cables.
      final power = compatibility.estimatePower(withCase);
      for (final psu in psus) {
        final watts = psu.specInt('wattage') ?? 0;
        if (watts < power.recommendedPsu) continue;
        if (gpu != null && compatibility.checkPowerConnectors(gpu, psu).status != CompatibilityStatus.compatible) {
          continue;
        }
        return withCase.withComponent(psu);
      }
    }
    return null;
  }

  /// Specs every part needs before the builder will recommend it. Parts with
  /// missing data can still be added manually (they get yellow warnings).
  static const Map<ComponentCategory, List<String>> requiredSpecs = {
    ComponentCategory.cpu: ['socket', 'memoryType', 'tdp', 'supportedChipsets', 'integratedGraphics', 'includesCooler'],
    ComponentCategory.gpu: ['length', 'tdp', 'pcie8pin', 'uses12vhpwr'],
    ComponentCategory.motherboard: ['socket', 'chipset', 'formFactor', 'memoryType', 'memorySlots'],
    ComponentCategory.ram: ['memoryType', 'capacity', 'modules'],
    ComponentCategory.storage: ['interface', 'capacity'],
    ComponentCategory.psu: ['wattage', 'pcie8pin', 'has12vhpwr'],
    ComponentCategory.pcCase: ['supportedFormFactors', 'maxGpuLength', 'maxCoolerHeight'],
    ComponentCategory.cooler: ['supportedSockets', 'tdpRating'],
  };

  static bool hasCompleteSpecs(Product p) =>
      (requiredSpecs[p.category] ?? const []).every((key) => p.specifications[key] != null);

  static bool _isRed(CompatibilityResult r) => r.status == CompatibilityStatus.incompatible;

  List<String> _explain(PcBuild build, UserPreferences prefs) {
    final w = PurposeWeights.of(prefs.purpose);
    final cpu = build[ComponentCategory.cpu];
    final gpu = build[ComponentCategory.gpu];
    final ram = build[ComponentCategory.ram];
    final storage = build[ComponentCategory.storage];
    String pct(double v) => '${(v * 100).round()}%';
    return [
      'Purpose "${prefs.purpose.label}": scoring weights CPU ${pct(w.cpu)}, GPU ${pct(w.gpu)}, '
          'RAM ${pct(w.ram)}, storage ${pct(w.storage)}.',
      if (cpu != null) 'CPU: ${cpu.name} (relative tier ${cpu.tier}/10).',
      if (gpu != null)
        'GPU: ${gpu.name} (relative tier ${gpu.tier}/10).'
      else
        'No graphics card: the CPU\'s integrated graphics are enough for ${prefs.purpose.label.toLowerCase()}.',
      if (ram != null)
        'RAM: ${ram.specInt('capacity')} GB (minimum ${w.minRamGb} GB, recommended ${w.recommendedRamGb} GB for this purpose).',
      if (storage != null) 'Storage: ${storage.name} - ${storage.specString('interface')}.',
      'Cooler, case and PSU are the cheapest parts that pass every compatibility check '
          '(PSU sized with a ${((CompatibilityService.psuSafetyMargin - 1) * 100).round()}% safety margin).',
      'Total ${Formatters.kzt(build.totalPrice)} of ${Formatters.kzt(prefs.budget)} budget.',
    ];
  }
}

Map<ComponentCategory, String> _reasons(PcBuild build, UserPreferences prefs) {
  final w = PurposeWeights.of(prefs.purpose);
  final cpu = build[ComponentCategory.cpu];
  final gpu = build[ComponentCategory.gpu];
  final ram = build[ComponentCategory.ram];
  final storage = build[ComponentCategory.storage];
  final psu = build[ComponentCategory.psu];
  final power = const CompatibilityService().estimatePower(build);
  String pct(double v) => '${(v * 100).round()}%';
  final purpose = prefs.purpose.label.toLowerCase();
  return {
    if (cpu != null)
      ComponentCategory.cpu:
          'Tier ${cpu.tier}/10 with ${cpu.specInt('cores') ?? '?'} cores. The CPU carries ${pct(w.cpu)} of the '
          '$purpose score${prefs.minCpuTier > 0 ? ' and meets the selected games (tier ≥ ${prefs.minCpuTier})' : ''}.',
    if (gpu != null)
      ComponentCategory.gpu:
          'Tier ${gpu.tier}/10, ${gpu.specInt('vram') ?? '?'} GB VRAM. The GPU carries ${pct(w.gpu)} of the $purpose score'
          '${prefs.minGpuTier > 0 ? ' and meets the selected games and resolution (tier ≥ ${prefs.minGpuTier})' : ''}.',
    ComponentCategory.motherboard:
        'Matches the CPU socket${cpu?.specString('socket') != null ? ' (${cpu!.specString('socket')})' : ''} and memory '
        'type; the cheapest compatible board for this combination.',
    if (ram != null)
      ComponentCategory.ram:
          '${ram.specInt('capacity')} GB: at least the ${math.max(w.minRamGb, prefs.minRamGb)} GB needed, '
          '${w.recommendedRamGb} GB recommended for $purpose.',
    if (storage != null)
      ComponentCategory.storage:
          '${storage.specString('interface')} drive with ${storage.specInt('capacity')} GB for the OS and apps.',
    if (psu != null)
      ComponentCategory.psu:
          '${psu.specInt('wattage')} W ≥ ${power.recommendedPsu} W recommended (estimated draw ~${power.totalWatts} W '
          '+ ${((CompatibilityService.psuSafetyMargin - 1) * 100).round()}% margin), with the right GPU cables.',
    ComponentCategory.pcCase: 'Cheapest case that fits the board, the GPU length and the cooler height.',
    ComponentCategory.cooler: build[ComponentCategory.cooler] == null
        ? 'The boxed cooler is enough for this CPU at this purpose.'
        : 'Rated for the CPU\'s maximum power and fits the case.',
  };
}

class _Candidate {
  const _Candidate(this.build, this.score, this.results);

  final PcBuild build;
  final double score;
  final List<CompatibilityResult> results;
}
