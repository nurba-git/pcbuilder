import 'dart:math' as math;

import '../models/compatibility_result.dart';
import '../models/pc_build.dart';
import '../models/product.dart';
import 'compatibility_service.dart';
import 'smart_builder_service.dart';

/// Rule-based "Build Score". These numbers come from PCBuilder's own simple
/// formulas (below), not from benchmarks.
class BuildScore {
  const BuildScore({
    required this.overall,
    required this.gaming,
    required this.productivity,
    required this.upgrade,
    required this.upgradeNotes,
  });

  final int overall;
  final int gaming;
  final int productivity;
  final int upgrade;
  final List<String> upgradeNotes;
}

/// Estimated electricity use and cost.
class PowerCost {
  const PowerCost({required this.averageWatts, required this.monthlyKwh, required this.monthlyCost});

  final int averageWatts;
  final double monthlyKwh;
  final double monthlyCost;
}

class BuildAnalysisService {
  const BuildAnalysisService({this.compatibility = const CompatibilityService()});

  final CompatibilityService compatibility;

  /// Typical load as a share of the estimated peak draw (games and work
  /// rarely keep every part at 100%). Clearly an assumption.
  static const double typicalLoadFactor = 0.6;

  /// How the scores are calculated (shown in the UI).
  static const List<String> method = [
    'Part scores are 0–10: CPU and GPU use their relative tier; RAM 8 GB = 3, 16 GB = 6, 32 GB = 9, 64 GB = 10; '
        'storage by capacity, +1 for NVMe.',
    'Gaming = 60% GPU + 30% CPU + 10% RAM.',
    'Productivity = 45% CPU + 30% RAM + 15% storage + 10% GPU.',
    'Upgrade potential = platform age + free RAM and M.2 slots + PSU headroom + case size.',
    'Overall = 40% gaming + 40% productivity + 20% upgrade potential, −20 for each incompatible pair.',
  ];

  BuildScore? score(PcBuild build) {
    final cpu = build[ComponentCategory.cpu];
    if (cpu == null) return null;
    final gpu = build[ComponentCategory.gpu];
    final ram = SmartBuilderService.ramScore(build[ComponentCategory.ram]);
    final storage = SmartBuilderService.storageScore(build[ComponentCategory.storage]);
    final c = SmartBuilderService.cpuScore(cpu);
    final g = SmartBuilderService.gpuScore(gpu, cpu);

    final gaming = (10 * (0.6 * g + 0.3 * c + 0.1 * ram)).round();
    final productivity = (10 * (0.45 * c + 0.3 * ram + 0.15 * storage + 0.1 * g)).round();
    final (upgrade, notes) = _upgrade(build);
    final red = compatibility.check(build).where((r) => r.status == CompatibilityStatus.incompatible).length;
    final overall = (0.4 * gaming + 0.4 * productivity + 0.2 * upgrade - 20 * red).round().clamp(0, 100);

    return BuildScore(
      overall: overall,
      gaming: gaming.clamp(0, 100),
      productivity: productivity.clamp(0, 100),
      upgrade: upgrade,
      upgradeNotes: notes,
    );
  }

  (int, List<String>) _upgrade(PcBuild build) {
    final notes = <String>[];
    var points = 0;
    final socket = build[ComponentCategory.cpu]?.specString('socket');
    switch (socket) {
      case 'AM5':
        points += 35;
        notes.add('AM5 platform: newer AMD processors are expected to keep using this socket.');
      case 'LGA1851':
        points += 30;
        notes.add('LGA1851: current Intel platform.');
      case 'LGA1700':
        points += 15;
        notes.add('LGA1700: last-generation Intel platform, limited CPU upgrades.');
      case 'AM4':
        points += 10;
        notes.add('AM4: end-of-life platform; CPU upgrades are limited to existing models.');
    }

    final board = build[ComponentCategory.motherboard];
    final ram = build[ComponentCategory.ram];
    if (board != null) {
      final free = (board.specInt('memorySlots') ?? 0) - (ram?.specInt('modules') ?? 0);
      if (free > 0) {
        points += math.min(16, free * 8);
        notes.add('$free free RAM ${free == 1 ? 'slot' : 'slots'} for more memory later.');
      }
      final m2 = board.specInt('m2Slots') ?? 0;
      if (m2 > 1) {
        points += 10;
        notes.add('${m2 - 1} spare M.2 ${m2 - 1 == 1 ? 'slot' : 'slots'} for another fast SSD.');
      }
    }

    final psu = build[ComponentCategory.psu];
    final power = compatibility.estimatePower(build);
    if (psu != null && power.recommendedPsu > 0) {
      final headroom = (psu.specInt('wattage') ?? 0) - power.recommendedPsu;
      if (headroom >= 150) {
        points += 25;
        notes.add('PSU has $headroom W above the recommendation: room for a stronger GPU.');
      } else if (headroom >= 0) {
        points += 12;
        notes.add('PSU meets the recommendation with little spare capacity.');
      } else {
        notes.add('PSU is below the recommendation; upgrade it before a stronger GPU.');
      }
    }

    final pcCase = build[ComponentCategory.pcCase];
    if ((pcCase?.specList('supportedFormFactors') ?? const []).contains('ATX')) {
      points += 8;
      notes.add('Case accepts full ATX boards.');
    }
    return (points.clamp(0, 100), notes);
  }

  PowerCost powerCost({required int peakWatts, required double hoursPerDay, required double tariffPerKwh}) {
    final average = (peakWatts * typicalLoadFactor).round();
    final kwh = average * hoursPerDay * 30 / 1000;
    return PowerCost(averageWatts: average, monthlyKwh: kwh, monthlyCost: kwh * tariffPerKwh);
  }
}
