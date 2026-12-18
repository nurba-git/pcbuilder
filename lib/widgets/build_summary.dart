import 'package:flutter/material.dart';

import '../l10n/tr.dart';
import '../models/compatibility_result.dart';
import '../models/pc_build.dart';
import '../services/compatibility_service.dart';
import '../themes/app_theme.dart';
import '../utils/formatters.dart';
import 'budget_progress_bar.dart';
import 'compatibility_badge.dart';
import 'ui.dart';

/// Compact build summary: total, budget, power, recommended PSU and
/// compatibility checks. Used by My Build, saved builds and Smart Builder.
class BuildSummaryCard extends StatelessWidget {
  const BuildSummaryCard({
    super.key,
    required this.pcBuild,
    required this.results,
    required this.power,
    this.onSetBudget,
  });

  final PcBuild pcBuild;
  final List<CompatibilityResult> results;
  final PowerEstimate power;
  final VoidCallback? onSetBudget;

  @override
  Widget build(BuildContext context) {
    final status = CompatibilityResult.overall(results);
    final passed = results.where((r) => r.status == CompatibilityStatus.compatible).length;
    final warnings = results.where((r) => r.status == CompatibilityStatus.warning).length;
    final errors = results.where((r) => r.status == CompatibilityStatus.incompatible).length;

    return Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: Metric(label: 'Total', value: Formatters.kzt(pcBuild.totalPrice), large: true),
              ),
              TrText(tr('{0} of 8 parts', [pcBuild.componentCount]), style: AppText.spec(context)),
            ],
          ),
          const SizedBox(height: Insets.md),
          BudgetProgressBar(total: pcBuild.totalPrice, budget: pcBuild.budget, onSetBudget: onSetBudget),
          const SizedBox(height: Insets.lg),
          const Divider(height: 1),
          const SizedBox(height: Insets.md),
          Row(
            children: [
              Expanded(
                child: Metric(
                  label: 'Est. power',
                  value: power.totalWatts == 0 ? '—' : '~${Formatters.watts(power.totalWatts)}',
                ),
              ),
              Expanded(
                child: Metric(
                  label: 'Rec. PSU',
                  value: power.recommendedPsu == 0 ? '—' : Formatters.watts(power.recommendedPsu),
                ),
              ),
              Expanded(
                child: Metric(label: 'Checks', value: results.isEmpty ? '—' : tr('{0} passed', [passed])),
              ),
            ],
          ),
          const SizedBox(height: Insets.md),
          CompatibilityBadge(
            status: status,
            label: pcBuild.isEmpty
                ? 'Add parts to check compatibility'
                : errors > 0
                ? tr('Incompatible: {0} · warnings: {1}', [errors, warnings])
                : warnings > 0
                ? tr('Warnings to review: {0}', [warnings])
                : 'All checked parts are compatible',
          ),
          if (power.totalWatts > 0) ...[
            const SizedBox(height: Insets.sm),
            TrText(
              tr('Power is an estimate: CPU max power + GPU board power + ~50 W, PSU sized with a +{0}% margin.', [
                ((CompatibilityService.psuSafetyMargin - 1) * 100).round(),
              ]),
              style: context.text.bodySmall?.copyWith(fontSize: 12),
            ),
          ],
        ],
      ),
    );
  }
}

/// List of findings, problems first. Passed checks can be hidden.
class CompatibilityList extends StatelessWidget {
  const CompatibilityList({super.key, required this.results, this.showPassed = true});

  final List<CompatibilityResult> results;
  final bool showPassed;

  @override
  Widget build(BuildContext context) {
    final sorted = [...results]..sort((a, b) => b.status.severity.compareTo(a.status.severity));
    final visible = showPassed ? sorted : sorted.where((r) => r.isProblem).toList();
    if (visible.isEmpty) {
      return const CompatibilityTile(
        result: CompatibilityResult(
          code: 'none',
          status: CompatibilityStatus.compatible,
          title: 'No problems found',
          description: 'All checked component pairs are compatible.',
        ),
      );
    }
    return DividedColumn(children: [for (final r in visible) CompatibilityTile(result: r)]);
  }
}

/// Subtle line shown when the catalog comes from the offline cache.
class OfflineBanner extends StatelessWidget {
  const OfflineBanner({super.key, required this.cacheTime, this.onRetry});

  final DateTime? cacheTime;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    return InlineNotice(
      icon: Icons.cloud_off_outlined,
      color: context.tokens.warning,
      text: tr('Offline · cached catalog{0}', [cacheTime != null ? ' from ${Formatters.dateTime(cacheTime!)}' : '']),
      action: onRetry == null ? null : 'Retry',
      onAction: onRetry,
    );
  }
}
