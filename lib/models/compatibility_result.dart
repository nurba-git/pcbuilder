import 'package:flutter/material.dart';

import '../utils/constants.dart';

/// Green / yellow / red traffic-light status of a compatibility check.
enum CompatibilityStatus {
  compatible('Compatible', AppColors.success, Icons.check_circle_rounded),
  warning('Warning', AppColors.warning, Icons.warning_amber_rounded),
  incompatible('Incompatible', AppColors.error, Icons.cancel_rounded);

  const CompatibilityStatus(this.label, this.color, this.icon);

  final String label;
  final Color color;
  final IconData icon;

  /// Higher value = more severe. Used to compute the overall status.
  int get severity => index;
}

/// One finding produced by CompatibilityService.
class CompatibilityResult {
  const CompatibilityResult({
    required this.code,
    required this.status,
    required this.title,
    required this.description,
    this.solution,
  });

  /// Stable identifier of the rule that produced this result
  /// (e.g. "socket", "psu_capacity"). Useful for tests and grouping.
  final String code;
  final CompatibilityStatus status;
  final String title;
  final String description;

  /// Suggested fix (null for "all good" results).
  final String? solution;

  bool get isProblem => status != CompatibilityStatus.compatible;

  /// The worst status in [results]; an empty list means nothing to check yet,
  /// which is reported as a warning rather than a false "compatible".
  static CompatibilityStatus overall(List<CompatibilityResult> results) {
    if (results.isEmpty) return CompatibilityStatus.warning;
    return results.map((r) => r.status).reduce((a, b) => a.severity >= b.severity ? a : b);
  }

  @override
  String toString() => '${status.label}: $title';
}
