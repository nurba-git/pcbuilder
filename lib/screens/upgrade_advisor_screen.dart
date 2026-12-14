import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../models/product.dart';
import '../models/user_preferences.dart';
import '../providers/build_provider.dart';
import '../providers/product_provider.dart';
import '../routes/app_router.dart';
import '../services/upgrade_advisor_service.dart';
import '../themes/app_theme.dart';
import '../utils/formatters.dart';
import '../widgets/error_widget.dart';
import '../widgets/product_image.dart';
import '../widgets/ui.dart';

/// Upgrade Advisor: treats My Build as the user's current PC and ranks
/// useful upgrades for a purpose and budget.
class UpgradeAdvisorScreen extends StatefulWidget {
  const UpgradeAdvisorScreen({super.key});

  @override
  State<UpgradeAdvisorScreen> createState() => _UpgradeAdvisorScreenState();
}

class _UpgradeAdvisorScreenState extends State<UpgradeAdvisorScreen> {
  static const _budgets = [50000.0, 100000.0, 200000.0, 350000.0, 500000.0];
  static const _advisor = UpgradeAdvisorService();

  BuildPurpose _purpose = BuildPurpose.gaming;
  double _budget = 200000;

  @override
  Widget build(BuildContext context) {
    final current = context.watch<BuildProvider>().build;
    final catalog = context.watch<ProductProvider>().products;

    if (current.isEmpty) {
      return Scaffold(
        appBar: AppBar(title: const Text('Upgrade PC')),
        body: EmptyState(
          icon: Icons.trending_up_rounded,
          title: 'Add your current PC first',
          message: 'Select the components you already own in My Build, then come back for upgrade advice.',
          action: FilledButton(onPressed: () => context.go(AppRoutes.myBuild), child: const Text('Open My Build')),
        ),
      );
    }

    final notes = _advisor.analyze(current, _purpose);
    final suggestions = _advisor.suggest(
      build: current,
      catalog: catalog,
      prefs: UserPreferences(budget: _budget, purpose: _purpose),
    );
    final socket = current[ComponentCategory.cpu]?.specString('socket');

    return Scaffold(
      appBar: AppBar(title: const Text('Upgrade PC')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(Insets.screen, 0, Insets.screen, Insets.xxl),
        children: [
          Text('Current configuration', style: context.text.titleMedium),
          const SizedBox(height: Insets.sm),
          Panel(
            padding: const EdgeInsets.symmetric(horizontal: Insets.lg, vertical: Insets.xs),
            child: DividedColumn(
              children: [
                for (final c in ComponentCategory.values)
                  if (current[c] != null) KeyValueRow(label: c.label, value: current[c]!.name),
              ],
            ),
          ),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton(onPressed: () => context.go(AppRoutes.myBuild), child: const Text('Edit current PC')),
          ),
          const SizedBox(height: Insets.sm),
          Text('Use', style: context.text.labelLarge),
          const SizedBox(height: Insets.sm),
          Wrap(
            spacing: Insets.sm,
            runSpacing: Insets.sm,
            children: [
              for (final p in BuildPurpose.values)
                ChoiceChip(
                  label: Text(p.label),
                  selected: _purpose == p,
                  onSelected: (_) => setState(() => _purpose = p),
                ),
            ],
          ),
          const SizedBox(height: Insets.lg),
          Text('Upgrade budget', style: context.text.labelLarge),
          const SizedBox(height: Insets.sm),
          Wrap(
            spacing: Insets.sm,
            runSpacing: Insets.sm,
            children: [
              for (final b in _budgets)
                ChoiceChip(
                  label: Text(Formatters.kzt(b)),
                  selected: _budget == b,
                  onSelected: (_) => setState(() => _budget = b),
                ),
            ],
          ),
          const SizedBox(height: Insets.xxl),
          Text('Priorities', style: context.text.titleMedium),
          const SizedBox(height: Insets.xs),
          for (final note in notes)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: Insets.xs + 2),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.only(top: 7),
                    child: Container(
                      width: 5,
                      height: 5,
                      decoration: BoxDecoration(color: context.tokens.textSecondary, shape: BoxShape.circle),
                    ),
                  ),
                  const SizedBox(width: Insets.md),
                  Expanded(child: Text(note, style: context.text.bodyMedium)),
                ],
              ),
            ),
          const SizedBox(height: Insets.xl),
          Text('Recommended upgrades', style: context.text.titleMedium),
          const SizedBox(height: Insets.sm),
          if (catalog.isEmpty)
            Text('The catalog is not loaded yet.', style: context.text.bodySmall)
          else if (suggestions.isEmpty)
            Text(
              'No compatible upgrade within ${Formatters.kzt(_budget)} improves this PC for ${_purpose.label.toLowerCase()}. '
              'Try a larger budget.',
              style: context.text.bodyMedium?.copyWith(color: context.tokens.textSecondary),
            )
          else
            Card(
              clipBehavior: Clip.antiAlias,
              child: DividedColumn(
                children: [
                  for (var i = 0; i < suggestions.length; i++)
                    _SuggestionRow(rank: i + 1, suggestion: suggestions[i], socket: socket),
                ],
              ),
            ),
          const SizedBox(height: Insets.md),
          Text(
            'Ranked by improvement of the purpose score per 100 000 ₸, using relative tiers. '
            'No FPS numbers or bottleneck percentages are estimated.',
            style: context.text.bodySmall,
          ),
        ],
      ),
    );
  }
}

class _SuggestionRow extends StatelessWidget {
  const _SuggestionRow({required this.rank, required this.suggestion, required this.socket});

  final int rank;
  final UpgradeSuggestion suggestion;
  final String? socket;

  @override
  Widget build(BuildContext context) {
    final s = suggestion;
    final limitation = s.extraPsu != null
        ? 'Needs a stronger power supply: ${s.extraPsu!.name} is included in the cost.'
        : s.category == ComponentCategory.cpu && socket != null
        ? 'Limited to $socket processors without a new motherboard.'
        : null;

    return Padding(
      padding: const EdgeInsets.all(Insets.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(Radii.sm),
                child: SizedBox(
                  width: 56,
                  height: 56,
                  child: ProductImage(url: s.product.imageUrl, category: s.category, iconSize: 22, padding: 4),
                ),
              ),
              const SizedBox(width: Insets.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('$rank · ${s.category.label}', style: context.text.labelMedium),
                    Text(s.product.name, maxLines: 2, overflow: TextOverflow.ellipsis, style: context.text.titleSmall),
                    if (s.current != null)
                      Text(
                        'Replaces ${s.current!.name}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: context.text.bodySmall,
                      ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: Insets.sm),
          Text(s.reason, style: context.text.bodyMedium),
          if (limitation != null) ...[
            const SizedBox(height: Insets.xs),
            Row(
              children: [
                Icon(Icons.info_outline_rounded, size: 15, color: context.tokens.warning),
                const SizedBox(width: Insets.xs + 2),
                Expanded(child: Text(limitation, style: context.text.bodySmall)),
              ],
            ),
          ],
          const SizedBox(height: Insets.md),
          Row(
            children: [
              Expanded(child: Text(Formatters.kzt(s.totalCost), style: AppText.price(context))),
              TextButton(onPressed: () => context.push(AppRoutes.product(s.product.id)), child: const Text('Details')),
              const SizedBox(width: Insets.xs),
              FilledButton(
                style: FilledButton.styleFrom(minimumSize: const Size(0, 40)),
                onPressed: () {
                  final provider = context.read<BuildProvider>();
                  provider.addComponent(s.product);
                  if (s.extraPsu != null) provider.addComponent(s.extraPsu!);
                  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Applied ${s.product.name}')));
                },
                child: const Text('Apply'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
