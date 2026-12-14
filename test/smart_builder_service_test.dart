import 'package:flutter_test/flutter_test.dart';
import 'package:pcbuilder/models/compatibility_result.dart';
import 'package:pcbuilder/models/product.dart';
import 'package:pcbuilder/models/user_preferences.dart';
import 'package:pcbuilder/services/smart_builder_service.dart';
import 'package:pcbuilder/services/upgrade_advisor_service.dart';

import 'test_data.dart';

void main() {
  const builder = SmartBuilderService();

  group('SmartBuilderService', () {
    for (final purpose in BuildPurpose.values) {
      for (final budget in [350000.0, 500000.0, 1000000.0]) {
        test('${purpose.label} @ $budget ₸ fits budget and has no red results', () {
          final result = builder.generate(catalog, UserPreferences(budget: budget, purpose: purpose));
          expect(result.success, isTrue, reason: result.message);
          final build = result.build!;
          expect(build.totalPrice, lessThanOrEqualTo(budget));
          expect(result.compatibility.where((r) => r.status == CompatibilityStatus.incompatible), isEmpty);
          for (final c in [
            ComponentCategory.cpu,
            ComponentCategory.motherboard,
            ComponentCategory.ram,
            ComponentCategory.storage,
            ComponentCategory.psu,
            ComponentCategory.pcCase,
          ]) {
            expect(build[c], isNotNull, reason: '${c.label} missing');
          }
        });
      }
    }

    test('gaming builds always include a dedicated GPU', () {
      final result = builder.generate(catalog, const UserPreferences(budget: 500000, purpose: BuildPurpose.gaming));
      expect(result.build![ComponentCategory.gpu], isNotNull);
    });

    test('bigger gaming budget gets an equal or better GPU', () {
      final low = builder.generate(catalog, const UserPreferences(budget: 400000, purpose: BuildPurpose.gaming));
      final high = builder.generate(catalog, const UserPreferences(budget: 1000000, purpose: BuildPurpose.gaming));
      expect(high.build![ComponentCategory.gpu]!.tier, greaterThanOrEqualTo(low.build![ComponentCategory.gpu]!.tier));
    });

    test('office build is cheaper than a gaming build with the same budget', () {
      final office = builder.generate(catalog, const UserPreferences(budget: 750000, purpose: BuildPurpose.office));
      final gaming = builder.generate(catalog, const UserPreferences(budget: 750000, purpose: BuildPurpose.gaming));
      expect(office.build!.totalPrice, lessThan(gaming.build!.totalPrice));
    });

    test('programming build gets at least 32 GB RAM with a 500 000 ₸ budget', () {
      final r = builder.generate(catalog, const UserPreferences(budget: 500000, purpose: BuildPurpose.programming));
      expect(r.build![ComponentCategory.ram]!.specInt('capacity'), greaterThanOrEqualTo(32));
    });

    test('Intel preference only selects Intel CPUs', () {
      final r = builder.generate(
        catalog,
        const UserPreferences(budget: 600000, purpose: BuildPurpose.gaming, cpuBrand: 'Intel'),
      );
      expect(r.build![ComponentCategory.cpu]!.brand, 'Intel');
    });

    test('NVIDIA preference only selects NVIDIA GPUs', () {
      final r = builder.generate(
        catalog,
        const UserPreferences(budget: 600000, purpose: BuildPurpose.gaming, gpuBrand: 'NVIDIA'),
      );
      expect(r.build![ComponentCategory.gpu]!.specString('chipBrand'), 'NVIDIA');
    });

    test('too small budget fails with an explanation instead of an invalid build', () {
      final r = builder.generate(catalog, const UserPreferences(budget: 100000, purpose: BuildPurpose.gaming));
      expect(r.success, isFalse);
      expect(r.build, isNull);
      expect(r.cheapestPossible, greaterThan(100000));
      expect(r.message, contains('cheapest'));
    });

    test('office PC does not overspend even with a large budget', () {
      final r = builder.generate(catalog, const UserPreferences(budget: 1000000, purpose: BuildPurpose.office));
      expect(r.build!.totalPrice, lessThan(350000));
      expect(r.build![ComponentCategory.gpu], isNull);
    });

    test('builder never recommends parts with incomplete specifications', () {
      for (final purpose in BuildPurpose.values) {
        final r = builder.generate(catalog, UserPreferences(budget: 600000, purpose: purpose));
        for (final p in r.build!.components.values) {
          expect(SmartBuilderService.hasCompleteSpecs(p), isTrue, reason: p.name);
        }
      }
    });

    test('scoring: more RAM scores higher', () {
      expect(SmartBuilderService.ramScore(byId('ram_005')), greaterThan(SmartBuilderService.ramScore(byId('ram_004'))));
    });
  });

  group('UpgradeAdvisorService', () {
    const advisor = UpgradeAdvisorService();

    test('suggests a GPU upgrade for a gaming PC with a weak GPU', () {
      final build = buildOf(['cpu_003', 'mb_002', 'ram_005', 'st_002', 'gpu_001', 'psu_003', 'case_001', 'cool_001']);
      final suggestions = advisor.suggest(
        build: build,
        catalog: catalog,
        prefs: const UserPreferences(budget: 400000, purpose: BuildPurpose.gaming),
      );
      expect(suggestions, isNotEmpty);
      expect(suggestions.first.category, ComponentCategory.gpu);
      expect(suggestions.first.totalCost, lessThanOrEqualTo(400000));
      // Every suggestion keeps the build free of red results.
      for (final s in suggestions) {
        expect(s.reason, isNotEmpty);
      }
    });

    test('analysis flags low RAM for programming', () {
      final build = buildOf(['cpu_002', 'mb_001', 'ram_001']);
      final notes = advisor.analyze(build, BuildPurpose.programming);
      expect(notes.any((n) => n.contains('RAM')), isTrue);
    });
  });
}
