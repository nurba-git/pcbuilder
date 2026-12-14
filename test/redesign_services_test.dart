import 'package:flutter_test/flutter_test.dart';
import 'package:pcbuilder/data/game_catalog.dart';
import 'package:pcbuilder/models/compatibility_result.dart';
import 'package:pcbuilder/models/product.dart';
import 'package:pcbuilder/models/user_preferences.dart';
import 'package:pcbuilder/services/budget_optimizer_service.dart';
import 'package:pcbuilder/services/build_analysis_service.dart';
import 'package:pcbuilder/services/compatibility_service.dart';
import 'package:pcbuilder/services/game_builder_service.dart';
import 'package:pcbuilder/services/smart_builder_service.dart';

import 'test_data.dart';

void main() {
  const compatibility = CompatibilityService();
  int red(b) => compatibility.check(b).where((r) => r.status == CompatibilityStatus.incompatible).length;

  group('BudgetOptimizerService', () {
    const optimizer = BudgetOptimizerService();
    // 7800X3D + RTX 5070 Ti build, well above 700 000 ₸.
    final build = buildOf(['cpu_003', 'mb_002', 'ram_005', 'st_003', 'gpu_005', 'psu_005', 'case_001', 'cool_002']);

    test('every plan is cheaper and introduces no incompatibility', () {
      final plans = optimizer.optimizeAll(build: build, catalog: catalog, budget: 700000);
      expect(plans, hasLength(3));
      for (final p in plans) {
        expect(p.optimized.totalPrice, lessThan(build.totalPrice), reason: p.mode.label);
        expect(red(p.optimized), 0, reason: p.mode.label);
        for (final r in p.replacements) {
          expect(r.saved, greaterThan(0));
          expect(r.reason, isNotEmpty);
        }
      }
    });

    test('balanced plan fits the budget; economy is at least as cheap', () {
      final balanced = optimizer.optimize(build: build, catalog: catalog, budget: 700000, mode: OptimizeMode.balanced);
      final economy = optimizer.optimize(build: build, catalog: catalog, budget: 700000, mode: OptimizeMode.economy);
      expect(balanced.fitsBudget, isTrue);
      expect(economy.optimized.totalPrice, lessThanOrEqualTo(balanced.optimized.totalPrice));
    });

    test('balanced plan uses the budget instead of overshooting', () {
      final plan = optimizer.optimize(build: build, catalog: catalog, budget: 700000, mode: OptimizeMode.balanced);
      expect(plan.optimized.totalPrice, lessThanOrEqualTo(700000));
      expect(plan.optimized.totalPrice, greaterThan(700000 * 0.85));
    });

    test('performance plan keeps the CPU when other savings are enough', () {
      final plan = optimizer.optimize(build: build, catalog: catalog, budget: 820000, mode: OptimizeMode.performance);
      expect(plan.optimized[ComponentCategory.cpu]!.id, 'cpu_003');
    });
  });

  group('BuildAnalysisService', () {
    const analysis = BuildAnalysisService();

    test('scores are within 0–100 and gaming favours the GPU', () {
      final strongGpu = analysis.score(buildOf(['cpu_007', 'mb_009', 'ram_002', 'gpu_006']))!;
      final weakGpu = analysis.score(buildOf(['cpu_007', 'mb_009', 'ram_002', 'gpu_001']))!;
      for (final v in [strongGpu.overall, strongGpu.gaming, strongGpu.productivity, strongGpu.upgrade]) {
        expect(v, inInclusiveRange(0, 100));
      }
      expect(strongGpu.gaming, greaterThan(weakGpu.gaming));
    });

    test('AM5 platform has more upgrade potential than AM4', () {
      final am5 = analysis.score(buildOf(['cpu_001', 'mb_002']))!;
      final am4 = analysis.score(buildOf(['cpu_002', 'mb_001']))!;
      expect(am5.upgrade, greaterThan(am4.upgrade));
    });

    test('no score without a CPU', () => expect(analysis.score(buildOf(['gpu_002'])), isNull));

    test('electricity cost: 500 W peak, 4 h/day, 25 ₸/kWh', () {
      final cost = analysis.powerCost(peakWatts: 500, hoursPerDay: 4, tariffPerKwh: 25);
      // 500 × 0.6 = 300 W × 4 h × 30 days = 36 kWh → 900 ₸
      expect(cost.averageWatts, 300);
      expect(cost.monthlyKwh, closeTo(36, 0.001));
      expect(cost.monthlyCost, closeTo(900, 0.01));
    });
  });

  group('GameBuilderService', () {
    const service = GameBuilderService();
    GameInfo game(String id) => kGames.firstWhere((g) => g.id == id);

    test('Cyberpunk at 1440p high targets GPU tier 7 and finds a matching build', () {
      final plan = service.plan(
        games: [game('cyberpunk')],
        resolution: GameResolution.qhd,
        quality: GameQuality.high,
        budget: 1000000,
        catalog: catalog,
      );
      expect(plan.minGpuTier, 7); // 3 (RTX 2060 SUPER) + 3 (1440p) + 1 (high)
      expect(plan.result.success, isTrue, reason: plan.result.message);
      expect(plan.result.build![ComponentCategory.gpu]!.tier, greaterThanOrEqualTo(7));
      expect(plan.result.build!.totalPrice, lessThanOrEqualTo(1000000));
    });

    test('the most demanding selected game sets the target', () {
      final plan = service.plan(
        games: [game('cs2'), game('wukong')],
        resolution: GameResolution.fhd,
        quality: GameQuality.medium,
        budget: 800000,
        catalog: catalog,
      );
      expect(plan.drivers['GPU'], 'Black Myth: Wukong');
      expect(plan.minRamGb, 16);
    });

    test('4K ultra is capped by the strongest catalog GPU and flagged', () {
      final plan = service.plan(
        games: [game('cyberpunk')],
        resolution: GameResolution.uhd,
        quality: GameQuality.ultra,
        budget: 2000000,
        catalog: catalog,
      );
      expect(plan.limitedByCatalog, isTrue);
    });
  });

  test('efficiency priority never chooses a hungrier build than performance', () {
    const builder = SmartBuilderService();
    final perf = builder.generate(catalog, const UserPreferences(budget: 700000, purpose: BuildPurpose.gaming));
    final eff = builder.generate(
      catalog,
      const UserPreferences(budget: 700000, purpose: BuildPurpose.gaming, priority: BuildPriority.efficiency),
    );
    expect(eff.power!.totalWatts, lessThanOrEqualTo(perf.power!.totalWatts));
  });
}
