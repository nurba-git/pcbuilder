import '../models/compatibility_result.dart';
import '../models/pc_build.dart';
import '../models/product.dart';

/// Estimated power draw of a build.
class PowerEstimate {
  const PowerEstimate({
    required this.totalWatts,
    required this.recommendedPsu,
    required this.breakdown,
    required this.missingData,
  });

  /// Estimated peak system draw in watts.
  final int totalWatts;

  /// Recommended PSU size after the safety margin (rounded up to 50 W) and
  /// the GPU manufacturer's own recommendation, whichever is higher.
  final int recommendedPsu;

  /// Watts per part, for the UI ("CPU: 88 W", ...).
  final Map<String, int> breakdown;

  /// True when some power data was missing and a default was assumed.
  final bool missingData;
}

/// Rule-based compatibility checker.
///
/// Every rule returns a [CompatibilityResult]. Missing specifications always
/// produce a WARNING вЂ“ the service never claims compatibility it cannot
/// verify.
class CompatibilityService {
  const CompatibilityService();

  /// Safety margin applied to the estimated peak draw (+35 %). It covers
  /// transient power spikes, PSU ageing and keeps the PSU in its efficient
  /// 50вЂ“80 % load range.
  static const double psuSafetyMargin = 1.35;

  /// Assumed draw of motherboard + fans + USB devices.
  static const int baseSystemWatts = 50;
  static const int wattsPerRamModule = 5;
  static const int storageWatts = 8;
  static const int defaultGpuWatts = 200; // used only if TDP is missing
  static const int defaultCpuWatts = 125; // used only if TDP is missing

  // ====================================================================
  // Power
  // ====================================================================

  PowerEstimate estimatePower(PcBuild build) {
    final cpu = build[ComponentCategory.cpu];
    final gpu = build[ComponentCategory.gpu];
    final ram = build[ComponentCategory.ram];
    var missing = false;
    final breakdown = <String, int>{};

    if (cpu != null) {
      final w = cpu.specNum('maxPower') ?? cpu.specNum('tdp');
      if (w == null) missing = true;
      breakdown['CPU'] = (w ?? defaultCpuWatts).round();
    }
    if (gpu != null) {
      final w = gpu.specNum('tdp');
      if (w == null) missing = true;
      breakdown['GPU'] = (w ?? defaultGpuWatts).round();
    }
    // Without a CPU or GPU an estimate would be meaningless.
    if (cpu == null && gpu == null) {
      return const PowerEstimate(totalWatts: 0, recommendedPsu: 0, breakdown: {}, missingData: false);
    }
    breakdown['Motherboard & fans'] = baseSystemWatts;
    if (ram != null) {
      breakdown['RAM'] = (ram.specInt('modules') ?? 2) * wattsPerRamModule;
    }
    if (build[ComponentCategory.storage] != null) {
      breakdown['Storage'] = storageWatts;
    }

    final total = breakdown.values.fold<int>(0, (a, b) => a + b);
    var recommended = _roundUpTo50(total * psuSafetyMargin);
    final gpuRecommended = gpu?.specInt('recommendedPsu');
    if (gpuRecommended != null && gpuRecommended > recommended) {
      recommended = gpuRecommended;
    }
    return PowerEstimate(
      totalWatts: total,
      recommendedPsu: total == 0 ? 0 : recommended,
      breakdown: breakdown,
      missingData: missing,
    );
  }

  static int _roundUpTo50(double watts) => ((watts / 50).ceil() * 50);

  // ====================================================================
  // Checks
  // ====================================================================

  List<CompatibilityResult> check(PcBuild build) {
    final cpu = build[ComponentCategory.cpu];
    final gpu = build[ComponentCategory.gpu];
    final board = build[ComponentCategory.motherboard];
    final ram = build[ComponentCategory.ram];
    final storage = build[ComponentCategory.storage];
    final psu = build[ComponentCategory.psu];
    final pcCase = build[ComponentCategory.pcCase];
    final cooler = build[ComponentCategory.cooler];

    if (build.isEmpty) return const [];

    final results = <CompatibilityResult>[
      if (cpu != null && board != null) ...[
        checkSocket(cpu, board),
        if (_sameSocket(cpu, board)) checkChipset(cpu, board),
      ],
      if (board != null && ram != null) ...[checkMemoryType(board, ram), checkMemorySlots(board, ram)],
      if (cpu != null && ram != null && board == null) checkCpuMemory(cpu, ram),
      if (board != null && pcCase != null) checkFormFactor(board, pcCase),
      if (gpu != null && pcCase != null) checkGpuLength(gpu, pcCase),
      if (cpu != null && cooler != null) ...[checkCoolerSocket(cpu, cooler), checkCoolerCapacity(cpu, cooler)],
      if (cooler != null && pcCase != null) checkCoolerFit(cooler, pcCase),
      if (cpu != null && cooler == null) checkStockCooler(cpu),
      if (cpu != null && gpu == null) checkDisplayOutput(cpu),
      if (board != null && storage != null) checkStorageInterface(board, storage),
      if (psu != null) ...checkPowerSupply(build, psu),
    ];

    final incomplete = _missingEssentials(build);
    if (incomplete.isNotEmpty) {
      results.add(
        CompatibilityResult(
          code: 'incomplete',
          status: CompatibilityStatus.warning,
          title: 'Build is not complete',
          description:
              'Missing: ${incomplete.map((c) => c.label).join(', ')}. '
              'Full compatibility cannot be confirmed until all parts are selected.',
          solution: 'Add the missing components from the catalog or use Smart Builder.',
        ),
      );
    }
    return results;
  }

  /// Components every PC needs. GPU and cooler are checked separately
  /// because a CPU can have integrated graphics or a boxed cooler.
  List<ComponentCategory> _missingEssentials(PcBuild build) => const [
    ComponentCategory.cpu,
    ComponentCategory.motherboard,
    ComponentCategory.ram,
    ComponentCategory.storage,
    ComponentCategory.psu,
    ComponentCategory.pcCase,
  ].where((c) => build[c] == null).toList();

  bool _sameSocket(Product cpu, Product board) {
    final a = cpu.specString('socket');
    final b = board.specString('socket');
    return a != null && b != null && _eq(a, b);
  }

  static bool _eq(String a, String b) => a.trim().toLowerCase() == b.trim().toLowerCase();

  static bool _containsIgnoreCase(List<String> list, String value) => list.any((e) => _eq(e, value));

  CompatibilityResult _unknown(String code, String title, String what) => CompatibilityResult(
    code: code,
    status: CompatibilityStatus.warning,
    title: title,
    description: 'Not enough information: $what is not specified, so compatibility cannot be verified.',
    solution: 'Check the manufacturer\'s specification page before buying.',
  );

  // ---------------------------------------------------- CPU в†” motherboard
  CompatibilityResult checkSocket(Product cpu, Product board) {
    final cpuSocket = cpu.specString('socket');
    final boardSocket = board.specString('socket');
    if (cpuSocket == null || boardSocket == null) {
      return _unknown('socket', 'CPU socket', 'the CPU or motherboard socket');
    }
    if (_eq(cpuSocket, boardSocket)) {
      return CompatibilityResult(
        code: 'socket',
        status: CompatibilityStatus.compatible,
        title: 'CPU socket matches',
        description: '${cpu.name} and ${board.name} both use $cpuSocket.',
      );
    }
    return CompatibilityResult(
      code: 'socket',
      status: CompatibilityStatus.incompatible,
      title: 'CPU socket mismatch',
      description: 'An $cpuSocket processor cannot be installed in an $boardSocket motherboard.',
      solution: 'Select a motherboard with the $cpuSocket socket that supports ${cpu.name}.',
    );
  }

  CompatibilityResult checkChipset(Product cpu, Product board) {
    final chipset = board.specString('chipset');
    final supported = cpu.specList('supportedChipsets');
    if (chipset == null || supported == null || supported.isEmpty) {
      return _unknown('chipset', 'Chipset support', 'the chipset support list');
    }
    if (!_containsIgnoreCase(supported, chipset)) {
      return CompatibilityResult(
        code: 'chipset',
        status: CompatibilityStatus.incompatible,
        title: 'Chipset does not support this CPU',
        description: 'The $chipset chipset is not on the supported list for ${cpu.name}.',
        solution: 'Choose a board with one of: ${supported.join(', ')}.',
      );
    }
    final bios = cpu.specList('biosUpdateChipsets') ?? const [];
    if (_containsIgnoreCase(bios, chipset)) {
      return CompatibilityResult(
        code: 'chipset',
        status: CompatibilityStatus.warning,
        title: 'BIOS update may be required',
        description: '$chipset boards support ${cpu.name}, but older boards may need a BIOS update first.',
        solution: 'Buy a board with a recent BIOS or one with BIOS Flashback, or pick a newer chipset.',
      );
    }
    return CompatibilityResult(
      code: 'chipset',
      status: CompatibilityStatus.compatible,
      title: 'Chipset supports the CPU',
      description: 'The $chipset chipset supports ${cpu.name}.',
    );
  }

  // ------------------------------------------------------------- Memory
  CompatibilityResult checkMemoryType(Product board, Product ram) {
    final boardType = board.specString('memoryType');
    final ramType = ram.specString('memoryType');
    if (boardType == null || ramType == null) {
      return _unknown('memory_type', 'Memory type', 'the memory type');
    }
    if (_eq(boardType, ramType)) {
      return CompatibilityResult(
        code: 'memory_type',
        status: CompatibilityStatus.compatible,
        title: 'Memory type matches',
        description: 'The motherboard and RAM both use $ramType.',
      );
    }
    return CompatibilityResult(
      code: 'memory_type',
      status: CompatibilityStatus.incompatible,
      title: 'RAM type mismatch',
      description:
          'The motherboard supports $boardType, but the selected RAM is $ramType. '
          'DDR4 and DDR5 modules are physically different and cannot be swapped.',
      solution: 'Select $boardType memory or a motherboard that supports $ramType.',
    );
  }

  CompatibilityResult checkMemorySlots(Product board, Product ram) {
    final slots = board.specInt('memorySlots');
    final modules = ram.specInt('modules');
    final maxMemory = board.specInt('maxMemory');
    final capacity = ram.specInt('capacity');
    if (slots == null || modules == null) {
      return _unknown('memory_slots', 'Memory slots', 'the number of slots or modules');
    }
    if (modules > slots) {
      return CompatibilityResult(
        code: 'memory_slots',
        status: CompatibilityStatus.incompatible,
        title: 'Not enough memory slots',
        description: 'The RAM kit has $modules modules, but the motherboard has only $slots slots.',
        solution: 'Choose a kit with $slots or fewer modules (e.g. 2x32 GB instead of 4x16 GB).',
      );
    }
    if (maxMemory != null && capacity != null && capacity > maxMemory) {
      return CompatibilityResult(
        code: 'memory_slots',
        status: CompatibilityStatus.incompatible,
        title: 'Too much memory',
        description: 'The motherboard supports up to $maxMemory GB, the kit is $capacity GB.',
        solution: 'Choose a smaller kit or a motherboard that supports more memory.',
      );
    }
    return CompatibilityResult(
      code: 'memory_slots',
      status: CompatibilityStatus.compatible,
      title: 'Memory fits',
      description:
          '$modules of $slots slots used'
          '${capacity != null ? ' ($capacity GB${maxMemory != null ? ' of max $maxMemory GB' : ''})' : ''}.',
    );
  }

  /// Used only when no motherboard is selected yet.
  CompatibilityResult checkCpuMemory(Product cpu, Product ram) {
    final supported = cpu.specList('memoryType');
    final ramType = ram.specString('memoryType');
    if (supported == null || ramType == null) {
      return _unknown('cpu_memory', 'CPU memory support', 'the supported memory type');
    }
    if (_containsIgnoreCase(supported, ramType)) {
      return CompatibilityResult(
        code: 'cpu_memory',
        status: CompatibilityStatus.compatible,
        title: 'CPU supports $ramType',
        description: '${cpu.name} supports ${supported.join(' / ')} memory.',
      );
    }
    return CompatibilityResult(
      code: 'cpu_memory',
      status: CompatibilityStatus.incompatible,
      title: 'CPU does not support $ramType',
      description: '${cpu.name} supports only ${supported.join(' / ')}.',
      solution: 'Select ${supported.join(' or ')} memory.',
    );
  }

  // --------------------------------------------------------------- Case
  CompatibilityResult checkFormFactor(Product board, Product pcCase) {
    final form = board.specString('formFactor');
    final supported = pcCase.specList('supportedFormFactors');
    if (form == null || supported == null) {
      return _unknown('form_factor', 'Form factor', 'the motherboard or case form factor');
    }
    if (_containsIgnoreCase(supported, form)) {
      return CompatibilityResult(
        code: 'form_factor',
        status: CompatibilityStatus.compatible,
        title: 'Motherboard fits the case',
        description: '${pcCase.name} supports $form motherboards.',
      );
    }
    return CompatibilityResult(
      code: 'form_factor',
      status: CompatibilityStatus.incompatible,
      title: 'Motherboard does not fit the case',
      description: '${pcCase.name} supports ${supported.join(', ')}, but the board is $form.',
      solution: 'Choose a case that supports $form or a smaller motherboard.',
    );
  }

  CompatibilityResult checkGpuLength(Product gpu, Product pcCase) {
    final length = gpu.specInt('length');
    final max = pcCase.specInt('maxGpuLength');
    if (length == null || max == null) {
      return _unknown('gpu_length', 'GPU clearance', 'the GPU length or case GPU clearance');
    }
    if (length > max) {
      return CompatibilityResult(
        code: 'gpu_length',
        status: CompatibilityStatus.incompatible,
        title: 'Graphics card is too long',
        description: 'The GPU is $length mm, but the case fits cards up to $max mm.',
        solution: 'Choose a shorter graphics card or a larger case.',
      );
    }
    if (max - length < 10) {
      return CompatibilityResult(
        code: 'gpu_length',
        status: CompatibilityStatus.warning,
        title: 'Very tight GPU fit',
        description:
            'Only ${max - length} mm of clearance ($length of $max mm). Front fans or a radiator may block it.',
        solution: 'Check the case manual for clearance with front fans installed.',
      );
    }
    return CompatibilityResult(
      code: 'gpu_length',
      status: CompatibilityStatus.compatible,
      title: 'Graphics card fits',
      description: '$length mm card in a case that fits up to $max mm.',
    );
  }

  // ------------------------------------------------------------- Cooler
  CompatibilityResult checkCoolerSocket(Product cpu, Product cooler) {
    final socket = cpu.specString('socket');
    final supported = cooler.specList('supportedSockets');
    if (socket == null || supported == null) {
      return _unknown('cooler_socket', 'Cooler mounting', 'the cooler socket support');
    }
    if (_containsIgnoreCase(supported, socket)) {
      return CompatibilityResult(
        code: 'cooler_socket',
        status: CompatibilityStatus.compatible,
        title: 'Cooler supports the socket',
        description: '${cooler.name} can be mounted on $socket.',
      );
    }
    return CompatibilityResult(
      code: 'cooler_socket',
      status: CompatibilityStatus.incompatible,
      title: 'Cooler does not fit the CPU socket',
      description: '${cooler.name} supports ${supported.join(', ')}, not $socket.',
      solution: 'Choose a cooler with an $socket mounting kit.',
    );
  }

  CompatibilityResult checkCoolerCapacity(Product cpu, Product cooler) {
    final cpuPower = cpu.specNum('maxPower') ?? cpu.specNum('tdp');
    final rating = cooler.specNum('tdpRating');
    if (cpuPower == null || rating == null) {
      return _unknown('cooler_capacity', 'Cooling capacity', 'the CPU power or cooler rating');
    }
    if (rating < cpuPower) {
      return CompatibilityResult(
        code: 'cooler_capacity',
        status: CompatibilityStatus.warning,
        title: 'Cooler may be too weak',
        description:
            'The CPU can draw up to ${cpuPower.round()} W, the cooler is rated for ${rating.round()} W. '
            'The CPU will work but may run hot and reduce its boost clocks.',
        solution: 'Choose a cooler rated for at least ${cpuPower.round()} W.',
      );
    }
    return CompatibilityResult(
      code: 'cooler_capacity',
      status: CompatibilityStatus.compatible,
      title: 'Cooling capacity is sufficient',
      description: 'Cooler rated ${rating.round()} W for a CPU drawing up to ${cpuPower.round()} W.',
    );
  }

  CompatibilityResult checkCoolerFit(Product cooler, Product pcCase) {
    final isLiquid = _eq(cooler.specString('type') ?? '', 'liquid');
    if (isLiquid) {
      final radiator = cooler.specInt('radiatorSize');
      final maxRadiator = pcCase.specInt('maxRadiator');
      if (radiator == null || maxRadiator == null) {
        return _unknown('cooler_fit', 'Radiator fit', 'the radiator size or case radiator support');
      }
      return radiator <= maxRadiator
          ? CompatibilityResult(
              code: 'cooler_fit',
              status: CompatibilityStatus.compatible,
              title: 'Radiator fits the case',
              description: '$radiator mm radiator, case supports up to $maxRadiator mm.',
            )
          : CompatibilityResult(
              code: 'cooler_fit',
              status: CompatibilityStatus.incompatible,
              title: 'Radiator does not fit',
              description: 'The case supports radiators up to $maxRadiator mm, this one is $radiator mm.',
              solution: 'Choose a smaller AIO or a case with $radiator mm radiator support.',
            );
    }
    final height = cooler.specInt('height');
    final maxHeight = pcCase.specInt('maxCoolerHeight');
    if (height == null || maxHeight == null) {
      return _unknown('cooler_fit', 'Cooler height', 'the cooler height or case clearance');
    }
    if (height > maxHeight) {
      return CompatibilityResult(
        code: 'cooler_fit',
        status: CompatibilityStatus.incompatible,
        title: 'Cooler is too tall for the case',
        description: 'The cooler is $height mm tall, the case allows $maxHeight mm.',
        solution: 'Choose a lower cooler or a wider case.',
      );
    }
    return CompatibilityResult(
      code: 'cooler_fit',
      status: CompatibilityStatus.compatible,
      title: 'Cooler fits the case',
      description: '$height mm cooler, case allows up to $maxHeight mm.',
    );
  }

  CompatibilityResult checkStockCooler(Product cpu) {
    final included = cpu.specBool('includesCooler');
    if (included == null) {
      return _unknown('cooler_missing', 'CPU cooler', 'whether a cooler is included');
    }
    if (included) {
      return CompatibilityResult(
        code: 'cooler_missing',
        status: CompatibilityStatus.compatible,
        title: 'Boxed cooler included',
        description: '${cpu.name} ships with a cooler. An aftermarket cooler is optional.',
      );
    }
    return CompatibilityResult(
      code: 'cooler_missing',
      status: CompatibilityStatus.incompatible,
      title: 'CPU cooler required',
      description: '${cpu.name} is sold without a cooler and cannot run without one.',
      solution: 'Add a CPU cooler that supports ${cpu.specString('socket') ?? 'this socket'}.',
    );
  }

  CompatibilityResult checkDisplayOutput(Product cpu) {
    final igpu = cpu.specBool('integratedGraphics');
    if (igpu == null) {
      return _unknown('display', 'Display output', 'integrated graphics support');
    }
    if (igpu) {
      return CompatibilityResult(
        code: 'display',
        status: CompatibilityStatus.compatible,
        title: 'Integrated graphics available',
        description: '${cpu.name} has integrated graphics, so a graphics card is optional for office work.',
      );
    }
    return CompatibilityResult(
      code: 'display',
      status: CompatibilityStatus.incompatible,
      title: 'No video output',
      description: '${cpu.name} has no integrated graphics, so the PC needs a graphics card to show an image.',
      solution: 'Add a graphics card or choose a CPU with integrated graphics.',
    );
  }

  // ------------------------------------------------------------ Storage
  CompatibilityResult checkStorageInterface(Product board, Product storage) {
    final interface = storage.specString('interface');
    if (interface == null) {
      return _unknown('storage', 'Storage interface', 'the drive interface');
    }
    final isM2 = interface.toLowerCase().contains('m.2') || interface.toLowerCase().contains('nvme');
    final slotKey = isM2 ? 'm2Slots' : 'sataPorts';
    final slots = board.specInt(slotKey);
    final slotName = isM2 ? 'M.2 slots' : 'SATA ports';
    if (slots == null) {
      return _unknown('storage', 'Storage interface', 'the number of $slotName');
    }
    if (slots == 0) {
      return CompatibilityResult(
        code: 'storage',
        status: CompatibilityStatus.incompatible,
        title: 'No $slotName on the motherboard',
        description: 'The drive uses $interface, but the motherboard has no $slotName.',
        solution: 'Choose a ${isM2 ? 'SATA' : 'M.2'} drive or another motherboard.',
      );
    }
    return CompatibilityResult(
      code: 'storage',
      status: CompatibilityStatus.compatible,
      title: 'Storage interface supported',
      description: '$interface drive, motherboard has $slots $slotName.',
    );
  }

  // ---------------------------------------------------------------- PSU
  List<CompatibilityResult> checkPowerSupply(PcBuild build, Product psu) {
    final results = <CompatibilityResult>[];
    final watts = psu.specInt('wattage');
    final power = estimatePower(build);

    if (watts == null) {
      results.add(_unknown('psu_capacity', 'Power supply capacity', 'the PSU wattage'));
    } else if (power.totalWatts > 0 && watts < power.totalWatts) {
      results.add(
        CompatibilityResult(
          code: 'psu_capacity',
          status: CompatibilityStatus.incompatible,
          title: 'Power supply is too weak',
          description: 'Estimated peak draw is ~${power.totalWatts} W, but the PSU provides only $watts W.',
          solution: 'Choose a PSU of at least ${power.recommendedPsu} W.',
        ),
      );
    } else if (watts < power.recommendedPsu) {
      results.add(
        CompatibilityResult(
          code: 'psu_capacity',
          status: CompatibilityStatus.warning,
          title: 'Low power supply headroom',
          description:
              'Estimated draw ~${power.totalWatts} W; recommended ${power.recommendedPsu} W '
              '(+${((psuSafetyMargin - 1) * 100).round()}% safety margin or GPU maker recommendation). '
              'The PSU is $watts W.',
          solution: 'A ${power.recommendedPsu} W PSU is recommended for stability and future upgrades.',
        ),
      );
    } else {
      results.add(
        CompatibilityResult(
          code: 'psu_capacity',
          status: power.missingData ? CompatibilityStatus.warning : CompatibilityStatus.compatible,
          title: 'Power supply capacity',
          description: power.missingData
              ? 'Some power data is missing; using defaults the estimate is ~${power.totalWatts} W '
                    'for a $watts W PSU. This is an estimate only.'
              : 'Estimated peak draw ~${power.totalWatts} W (estimate), recommended ${power.recommendedPsu} W, '
                    'PSU provides $watts W.',
          solution: power.missingData ? 'Verify component power ratings with the manufacturers.' : null,
        ),
      );
    }

    final gpu = build[ComponentCategory.gpu];
    if (gpu != null) results.add(checkPowerConnectors(gpu, psu));
    return results;
  }

  CompatibilityResult checkPowerConnectors(Product gpu, Product psu) {
    final needs16 = gpu.specBool('uses12vhpwr');
    final needs8 = gpu.specInt('pcie8pin');
    final has16 = psu.specBool('has12vhpwr');
    final has8 = psu.specInt('pcie8pin');
    if (needs16 == null || needs8 == null || has16 == null || has8 == null) {
      return _unknown('psu_connectors', 'GPU power connectors', 'the GPU or PSU connector list');
    }
    if (needs8 > has8) {
      return CompatibilityResult(
        code: 'psu_connectors',
        status: CompatibilityStatus.incompatible,
        title: 'Not enough PCIe power cables',
        description: 'The GPU needs $needs8 x 8-pin PCIe connectors, the PSU has $has8.',
        solution: 'Choose a PSU with at least $needs8 PCIe 8-pin connectors.',
      );
    }
    if (needs16 && !has16) {
      const adapterNeeds = 2;
      if (has8 < adapterNeeds) {
        return const CompatibilityResult(
          code: 'psu_connectors',
          status: CompatibilityStatus.incompatible,
          title: '16-pin GPU power connector',
          description:
              'The GPU uses a 16-pin 12V-2x6 connector. The PSU has no native cable and too few '
              '8-pin connectors for the adapter.',
          solution: 'Choose an ATX 3.x PSU with a native 12V-2x6 cable.',
        );
      }
      return const CompatibilityResult(
        code: 'psu_connectors',
        status: CompatibilityStatus.warning,
        title: 'Adapter needed for 16-pin GPU',
        description: 'The GPU uses a 16-pin 12V-2x6 connector; this PSU needs the adapter supplied with the card.',
        solution: 'An ATX 3.x PSU with a native 12V-2x6 cable is the safer choice.',
      );
    }
    return CompatibilityResult(
      code: 'psu_connectors',
      status: CompatibilityStatus.compatible,
      title: 'GPU power connectors available',
      description:
          'The PSU provides the connectors the GPU needs '
          '(${(gpu.specList('powerConnectors') ?? const []).join(', ')}).',
    );
  }

  /// Short human-readable summary for badges.
  static String summary(List<CompatibilityResult> results) {
    if (results.isEmpty) return 'Add components to check compatibility';
    final red = results.where((r) => r.status == CompatibilityStatus.incompatible).length;
    final yellow = results.where((r) => r.status == CompatibilityStatus.warning).length;
    if (red > 0) return '$red incompatible ${red == 1 ? 'issue' : 'issues'}';
    if (yellow > 0) return '$yellow ${yellow == 1 ? 'warning' : 'warnings'}';
    return 'All parts compatible';
  }

  /// Checks how [candidate] would fit into [build] (used on the details
  /// screen): results of the build with the candidate minus the "incomplete"
  /// note, filtered to rules that involve the candidate's category.
  List<CompatibilityResult> checkCandidate(PcBuild build, Product candidate) {
    final withCandidate = build.withComponent(candidate);
    final codes = _codesFor(candidate.category);
    return check(withCandidate).where((r) => codes.contains(r.code)).toList();
  }

  static Set<String> _codesFor(ComponentCategory category) {
    switch (category) {
      case ComponentCategory.cpu:
        return {
          'socket',
          'chipset',
          'cpu_memory',
          'cooler_socket',
          'cooler_capacity',
          'cooler_missing',
          'display',
          'psu_capacity',
        };
      case ComponentCategory.motherboard:
        return {'socket', 'chipset', 'memory_type', 'memory_slots', 'form_factor', 'storage'};
      case ComponentCategory.ram:
        return {'memory_type', 'memory_slots', 'cpu_memory'};
      case ComponentCategory.gpu:
        return {'gpu_length', 'psu_capacity', 'psu_connectors'};
      case ComponentCategory.storage:
        return {'storage'};
      case ComponentCategory.psu:
        return {'psu_capacity', 'psu_connectors'};
      case ComponentCategory.pcCase:
        return {'form_factor', 'gpu_length', 'cooler_fit'};
      case ComponentCategory.cooler:
        return {'cooler_socket', 'cooler_capacity', 'cooler_fit'};
    }
  }

  /// The build slot where a finding is shown in My Build (the part the
  /// suggested fix usually replaces). Null = show in the summary only.
  static ComponentCategory? slotFor(String code) => const {
    'socket': ComponentCategory.motherboard,
    'chipset': ComponentCategory.motherboard,
    'memory_type': ComponentCategory.ram,
    'memory_slots': ComponentCategory.ram,
    'cpu_memory': ComponentCategory.ram,
    'form_factor': ComponentCategory.pcCase,
    'gpu_length': ComponentCategory.gpu,
    'cooler_socket': ComponentCategory.cooler,
    'cooler_capacity': ComponentCategory.cooler,
    'cooler_fit': ComponentCategory.cooler,
    'cooler_missing': ComponentCategory.cooler,
    'display': ComponentCategory.gpu,
    'storage': ComponentCategory.storage,
    'psu_capacity': ComponentCategory.psu,
    'psu_connectors': ComponentCategory.psu,
  }[code];
}
