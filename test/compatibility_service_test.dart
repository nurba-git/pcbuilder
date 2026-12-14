import 'package:flutter_test/flutter_test.dart';
import 'package:pcbuilder/models/compatibility_result.dart';
import 'package:pcbuilder/models/product.dart';
import 'package:pcbuilder/services/compatibility_service.dart';

import 'test_data.dart';

void main() {
  const service = CompatibilityService();

  CompatibilityResult resultFor(List<CompatibilityResult> results, String code) =>
      results.firstWhere((r) => r.code == code, orElse: () => throw StateError('No "$code" result in $results'));

  group('CPU and motherboard', () {
    test('AM5 CPU on AM4 board is incompatible', () {
      // Ryzen 5 7600 (AM5) + ASUS PRIME B550M-A (AM4)
      final r = service.checkSocket(byId('cpu_001'), byId('mb_001'));
      expect(r.status, CompatibilityStatus.incompatible);
      expect(r.description, contains('AM5'));
      expect(r.description, contains('AM4'));
      expect(r.solution, isNotNull);
    });

    test('matching sockets are compatible', () {
      final r = service.checkSocket(byId('cpu_001'), byId('mb_002'));
      expect(r.status, CompatibilityStatus.compatible);
    });

    test('chipset that needs a BIOS update gives a warning', () {
      // Ryzen 7 9700X on a B650 board
      final r = service.checkChipset(byId('cpu_004'), byId('mb_002'));
      expect(r.status, CompatibilityStatus.warning);
    });

    test('missing socket gives a warning, not compatible', () {
      final cpu = fakeProduct('x', ComponentCategory.cpu, {});
      final r = service.checkSocket(cpu, byId('mb_002'));
      expect(r.status, CompatibilityStatus.warning);
    });
  });

  group('Memory', () {
    test('DDR4 RAM on a DDR5 motherboard is incompatible', () {
      final r = service.checkMemoryType(byId('mb_002'), byId('ram_002'));
      expect(r.status, CompatibilityStatus.incompatible);
      expect(r.description, contains('DDR5'));
    });

    test('four modules on a two-slot board are incompatible', () {
      final r = service.checkMemorySlots(byId('mb_004'), byId('ram_007'));
      expect(r.status, CompatibilityStatus.incompatible);
    });

    test('CPU memory support is checked when no board is selected', () {
      final build = buildOf(['cpu_001', 'ram_002']); // AM5 + DDR4
      expect(resultFor(service.check(build), 'cpu_memory').status, CompatibilityStatus.incompatible);
    });
  });

  group('Case and cooling', () {
    test('ATX board does not fit a Mini-ITX case', () {
      final r = service.checkFormFactor(byId('mb_002'), byId('case_005'));
      expect(r.status, CompatibilityStatus.incompatible);
    });

    test('long GPU does not fit a small case', () {
      // RTX 5070 Ti 348 mm vs NR200P 330 mm
      final r = service.checkGpuLength(byId('gpu_005'), byId('case_005'));
      expect(r.status, CompatibilityStatus.incompatible);
    });

    test('unknown GPU clearance is a warning', () {
      final r = service.checkGpuLength(byId('gpu_002'), byId('case_006'));
      expect(r.status, CompatibilityStatus.warning);
    });

    test('LGA1700-only cooler does not fit AM5', () {
      final r = service.checkCoolerSocket(byId('cpu_001'), byId('cool_006'));
      expect(r.status, CompatibilityStatus.incompatible);
    });

    test('CPU without boxed cooler requires a cooler', () {
      final build = buildOf(['cpu_003']);
      expect(resultFor(service.check(build), 'cooler_missing').status, CompatibilityStatus.incompatible);
    });

    test('CPU without iGPU and no graphics card has no video output', () {
      final build = buildOf(['cpu_002']);
      expect(resultFor(service.check(build), 'display').status, CompatibilityStatus.incompatible);
    });
  });

  group('Power supply', () {
    test('450 W PSU is too weak for RTX 5080 + i7-14700K', () {
      final build = buildOf(['cpu_011', 'mb_010', 'gpu_006', 'psu_001']);
      final r = resultFor(service.check(build), 'psu_capacity');
      expect(r.status, CompatibilityStatus.incompatible);
    });

    test('power estimate uses CPU max power, GPU power and a base load', () {
      final build = buildOf(['cpu_001', 'gpu_002', 'ram_004', 'st_002']);
      final power = service.estimatePower(build);
      // 88 (CPU) + 145 (RTX 5060) + 50 (base) + 10 (2 RAM modules) + 8 (SSD)
      expect(power.totalWatts, 301);
      // 301 * 1.35 = 406.35 -> 450 W, but the GPU maker recommends 550 W.
      expect(power.recommendedPsu, 550);
    });

    test('16-pin GPU on PSU without native cable gives a warning', () {
      final r = service.checkPowerConnectors(byId('gpu_004'), byId('psu_003'));
      expect(r.status, CompatibilityStatus.warning);
    });

    test('missing wattage gives a warning', () {
      final psu = fakeProduct('psu_x', ComponentCategory.psu, {});
      final build = buildOf(['cpu_001']).withComponent(psu);
      expect(resultFor(service.check(build), 'psu_capacity').status, CompatibilityStatus.warning);
    });
  });

  group('Whole build', () {
    test('a correct full build has no red results', () {
      final build = buildOf(['cpu_001', 'mb_002', 'ram_005', 'st_002', 'gpu_002', 'psu_003', 'case_001', 'cool_001']);
      final results = service.check(build);
      expect(results.where((r) => r.status == CompatibilityStatus.incompatible), isEmpty);
      expect(results.any((r) => r.code == 'incomplete'), isFalse);
    });

    test('incomplete build is never reported as fully compatible', () {
      final build = buildOf(['cpu_001', 'mb_002']);
      final results = service.check(build);
      expect(CompatibilityResult.overall(results), isNot(CompatibilityStatus.compatible));
      expect(resultFor(results, 'incomplete').status, CompatibilityStatus.warning);
    });

    test('empty build has no results and overall status is not green', () {
      final results = service.check(buildOf([]));
      expect(results, isEmpty);
      expect(CompatibilityResult.overall(results), CompatibilityStatus.warning);
    });
  });
}
