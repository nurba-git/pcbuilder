import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../providers/build_provider.dart';
import '../routes/app_router.dart';
import '../services/build_analysis_service.dart';
import '../themes/app_theme.dart';
import '../utils/formatters.dart';
import '../widgets/error_widget.dart';
import '../widgets/ui.dart';

/// Build Score + Power Calculator for the current build.
class BuildAnalysisScreen extends StatefulWidget {
  const BuildAnalysisScreen({super.key});

  @override
  State<BuildAnalysisScreen> createState() => _BuildAnalysisScreenState();
}

class _BuildAnalysisScreenState extends State<BuildAnalysisScreen> {
  static const _service = BuildAnalysisService();
  double _hours = 4;
  final _tariff = TextEditingController(text: '25');

  @override
  void dispose() {
    _tariff.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<BuildProvider>();
    final score = _service.score(provider.build);
    final power = provider.power;

    if (score == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Score & power')),
        body: EmptyState(
          icon: Icons.insights_outlined,
          title: 'Choose a processor first',
          message: 'The score and power estimate need at least a CPU in My Build.',
          action: FilledButton(onPressed: () => context.go(AppRoutes.myBuild), child: const Text('Open My Build')),
        ),
      );
    }

    final tariff = double.tryParse(_tariff.text.replaceAll(',', '.')) ?? 0;
    final cost = _service.powerCost(peakWatts: power.totalWatts, hoursPerDay: _hours, tariffPerKwh: tariff);
    final maxPart = power.breakdown.values.fold<int>(1, (m, w) => w > m ? w : m);

    return Scaffold(
      appBar: AppBar(title: const Text('Score & power')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(Insets.screen, 0, Insets.screen, Insets.xxl),
        children: [
          Text('Build score', style: context.text.titleMedium),
          const SizedBox(height: Insets.sm),
          Panel(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text('${score.overall}', style: AppText.price(context, size: 40).copyWith(height: 1)),
                    const SizedBox(width: Insets.xs),
                    Flexible(
                      child: Padding(
                        padding: const EdgeInsets.only(bottom: 4),
                        child: Text(
                          '/ 100 overall',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppText.spec(context),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: Insets.lg),
                _ScoreRow(label: 'Gaming', value: score.gaming),
                _ScoreRow(label: 'Productivity', value: score.productivity),
                _ScoreRow(label: 'Upgrade potential', value: score.upgrade),
                const SizedBox(height: Insets.sm),
                Text(
                  'Calculated by PCBuilder’s rule-based formula from relative tiers and specs — not a benchmark.',
                  style: context.text.bodySmall,
                ),
              ],
            ),
          ),
          Theme(
            data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
            child: ExpansionTile(
              tilePadding: EdgeInsets.zero,
              title: Text('How the score works', style: context.text.labelLarge),
              expandedCrossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (final line in BuildAnalysisService.method)
                  Padding(
                    padding: const EdgeInsets.only(bottom: Insets.sm),
                    child: Text(line, style: context.text.bodySmall),
                  ),
              ],
            ),
          ),
          if (score.upgradeNotes.isNotEmpty) ...[
            Text('Upgrade potential', style: context.text.labelLarge),
            const SizedBox(height: Insets.xs),
            for (final n in score.upgradeNotes)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: Insets.xs),
                child: Text('· $n', style: context.text.bodyMedium),
              ),
          ],
          const SizedBox(height: Insets.xxl),
          Text('Power', style: context.text.titleMedium),
          const SizedBox(height: Insets.sm),
          Panel(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final e in power.breakdown.entries)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: Insets.xs + 2),
                    child: Row(
                      children: [
                        SizedBox(width: 120, child: Text(e.key, style: context.text.bodyMedium)),
                        Expanded(child: ThinBar(value: e.value / maxPart, height: 6)),
                        SizedBox(
                          width: 64,
                          child: Text('${e.value} W', textAlign: TextAlign.end, style: AppText.spec(context)),
                        ),
                      ],
                    ),
                  ),
                const Divider(height: Insets.xl),
                Row(
                  children: [
                    Expanded(
                      child: Metric(label: 'Estimated peak', value: '~${Formatters.watts(power.totalWatts)}'),
                    ),
                    Expanded(
                      child: Metric(label: 'Recommended PSU', value: Formatters.watts(power.recommendedPsu)),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: Insets.xl),
          Text('Electricity cost', style: context.text.titleMedium),
          const SizedBox(height: Insets.sm),
          Panel(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(child: Text('Use per day', style: context.text.bodyMedium)),
                    Text('${_hours.round()} h', style: AppText.spec(context, color: context.colors.onSurface)),
                  ],
                ),
                Slider(value: _hours, min: 1, max: 16, divisions: 15, onChanged: (v) => setState(() => _hours = v)),
                TextField(
                  controller: _tariff,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]'))],
                  decoration: const InputDecoration(labelText: 'Tariff', suffixText: '₸ per kWh'),
                  onChanged: (_) => setState(() {}),
                ),
                const SizedBox(height: Insets.xs),
                Text('Example value — use the tariff from your electricity bill.', style: context.text.bodySmall),
                const SizedBox(height: Insets.lg),
                Row(
                  children: [
                    Expanded(
                      child: Metric(label: 'Per month', value: Formatters.kzt(cost.monthlyCost)),
                    ),
                    Expanded(
                      child: Metric(label: 'Per year', value: Formatters.kzt(cost.monthlyCost * 12)),
                    ),
                    Expanded(
                      child: Metric(label: 'Energy / month', value: '${cost.monthlyKwh.toStringAsFixed(1)} kWh'),
                    ),
                  ],
                ),
                const SizedBox(height: Insets.sm),
                Text(
                  'Assumes typical use at ${(BuildAnalysisService.typicalLoadFactor * 100).round()}% of the estimated peak '
                  '(~${cost.averageWatts} W). Real consumption depends on the workload.',
                  style: context.text.bodySmall,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ScoreRow extends StatelessWidget {
  const _ScoreRow({required this.label, required this.value});

  final String label;
  final int value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: Insets.xs + 2),
      child: Row(
        children: [
          SizedBox(width: 132, child: Text(label, style: context.text.bodyMedium)),
          Expanded(child: ThinBar(value: value / 100)),
          SizedBox(
            width: 44,
            child: Text(
              '$value',
              textAlign: TextAlign.end,
              style: AppText.spec(context, color: context.colors.onSurface),
            ),
          ),
        ],
      ),
    );
  }
}
