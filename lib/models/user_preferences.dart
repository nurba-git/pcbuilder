import 'package:flutter/material.dart';

/// What the user wants to do with the computer. Each purpose has its own
/// scoring weights in SmartBuilderService.
enum BuildPurpose {
  gaming('Gaming', Icons.sports_esports_outlined, 'Smooth frame rates in modern games'),
  programming('Programming', Icons.code_rounded, 'Fast compiles, containers, many tabs'),
  office('Study', Icons.school_outlined, 'Documents, browser, video calls'),
  video('Video Editing', Icons.movie_outlined, 'Timeline editing, color, exports'),
  design('Workstation', Icons.view_in_ar_outlined, '3D, CAD, design and heavy multitasking'),
  balanced('Balanced', Icons.tune_rounded, 'A bit of everything');

  const BuildPurpose(this.label, this.icon, this.description);

  final String label;
  final IconData icon;
  final String description;
}

/// What matters more when two builds cost about the same.
enum BuildPriority {
  performance('Performance', 'Fastest parts the budget allows'),
  efficiency('Efficiency', 'Lower power draw, quieter and cooler');

  const BuildPriority(this.label, this.description);
  final String label;
  final String description;
}

/// Input for the Smart Builder, Game Builder and Upgrade Advisor.
class UserPreferences {
  const UserPreferences({
    required this.budget,
    required this.purpose,
    this.cpuBrand,
    this.gpuBrand,
    this.priority = BuildPriority.performance,
    this.minCpuTier = 0,
    this.minGpuTier = 0,
    this.minRamGb = 0,
  });

  final double budget;
  final BuildPurpose purpose;

  /// "Intel" / "AMD", or null for no preference.
  final String? cpuBrand;

  /// Graphics chip maker: "NVIDIA" / "AMD" / "Intel", or null.
  final String? gpuBrand;
  final BuildPriority priority;

  /// Hard minimums, used by the Game Builder (0 = no minimum).
  final int minCpuTier;
  final int minGpuTier;
  final int minRamGb;

  Set<String>? get allowedCpuBrands => cpuBrand == null ? null : {cpuBrand!};
  Set<String>? get allowedGpuBrands => gpuBrand == null ? null : {gpuBrand!};

  UserPreferences copyWith({
    double? budget,
    BuildPurpose? purpose,
    String? cpuBrand,
    String? gpuBrand,
    bool clearCpuBrand = false,
    bool clearGpuBrand = false,
    BuildPriority? priority,
    int? minCpuTier,
    int? minGpuTier,
    int? minRamGb,
  }) {
    return UserPreferences(
      budget: budget ?? this.budget,
      purpose: purpose ?? this.purpose,
      cpuBrand: clearCpuBrand ? null : (cpuBrand ?? this.cpuBrand),
      gpuBrand: clearGpuBrand ? null : (gpuBrand ?? this.gpuBrand),
      priority: priority ?? this.priority,
      minCpuTier: minCpuTier ?? this.minCpuTier,
      minGpuTier: minGpuTier ?? this.minGpuTier,
      minRamGb: minRamGb ?? this.minRamGb,
    );
  }
}
