import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../l10n/tr.dart';
import '../models/compatibility_result.dart';
import '../models/pc_build.dart';
import '../models/product.dart';
import '../models/user_preferences.dart';
import '../providers/build_provider.dart';
import '../providers/product_provider.dart';
import '../routes/app_router.dart';
import '../services/budget_optimizer_service.dart';
import '../themes/app_theme.dart';
import '../utils/formatters.dart';
import '../widgets/error_widget.dart';
import '../widgets/loading_widget.dart';
import '../widgets/product_image.dart';
import '../widgets/ui.dart';
import 'my_build_screen.dart' show showBudgetDialog;

List<OptimizationPlan> _runOptimizer((PcBuild, List<Product>, double, BuildPurpose) i) =>
    const BudgetOptimizerService().optimizeAll(build: i.$1, catalog: i.$2, budget: i.$3, purpose: i.$4);

/// Smart Budget Optimizer: three strategies to bring the build under budget,
/// with before/after prices and the reason for every replacement.
class BudgetOptimizerScreen extends StatefulWidget {
  const BudgetOptimizerScreen({super.key});

  @override
  State<BudgetOptimizerScreen> createState() => _BudgetOptimizerScreenState();
}

class _BudgetOptimizerScreenState extends State<BudgetOptimizerScreen> {
  BuildPurpose _purpose = BuildPurpose.balanced;
  OptimizeMode _mode = OptimizeMode.balanced;
  List<OptimizationPlan>? _plans;
  String? _key;

  void _recalculate(PcBuild build, List<Product> catalog) {
    final key = '${build.updatedAt.microsecondsSinceEpoch}|${build.budget}|$_purpose|${catalog.length}';
    if (key == _key) return;
    _key = key;
    _plans = null;
    compute(_runOptimizer, (build, catalog, build.budget!, _purpose)).then((plans) {
      if (mounted && key == _key) setState(() => _plans = plans);
    });
  }

  @override
  Widget build(BuildContext context) {
    final build = context.watch<BuildProvider>().build;
    final catalog = context.watch<ProductProvider>().products;

    if (build.isEmpty) {
      return _scaffold(
        EmptyState(
          icon: Icons.savings_outlined,
          title: 'Nothing to optimize',
          message: 'Add components to My Build first.',
          action: FilledButton(onPressed: () => context.go(AppRoutes.catalog), child: const TrText('Browse catalog')),
        ),
      );
    }
    if (build.budget == null) {
      return _scaffold(
        EmptyState(
          icon: Icons.account_balance_wallet_outlined,
          title: 'Set a budget',
          message: 'The optimizer needs a budget to compare against.',
          action: FilledButton(onPressed: () => showBudgetDialog(context), child: const TrText('Set budget')),
        ),
      );
    }

    _recalculate(build, catalog);
    final plans = _plans;
    final over = build.totalPrice - build.budget!;

    return _scaffold(
      plans == null
          ? const LoadingWidget(message: 'Looking for cheaper compatible parts…')
          : ListView(
              padding: const EdgeInsets.fromLTRB(Insets.screen, 0, Insets.screen, Insets.xxl),
              children: [
                Panel(
                  child: Row(
                    children: [
                      Expanded(
                        child: Metric(label: 'Current total', value: Formatters.kzt(build.totalPrice)),
                      ),
                      Expanded(
                        child: Metric(label: 'Budget', value: Formatters.kzt(build.budget!)),
                      ),
                      Expanded(
                        child: Metric(
                          label: over > 0 ? 'Over by' : 'Under by',
                          value: Formatters.kzt(over.abs()),
                          valueColor: over > 0 ? context.tokens.error : context.tokens.success,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: Insets.lg),
                TrText('Optimize for', style: context.text.labelLarge),
                const SizedBox(height: Insets.sm),
                Wrap(
                  spacing: Insets.sm,
                  runSpacing: Insets.sm,
                  children: [
                    for (final p in [
                      BuildPurpose.balanced,
                      BuildPurpose.gaming,
                      BuildPurpose.programming,
                      BuildPurpose.video,
                    ])
                      ChoiceChip(
                        label: TrText(p.label),
                        selected: _purpose == p,
                        onSelected: (_) => setState(() {
                          _purpose = p;
                          _key = null;
                        }),
                      ),
                  ],
                ),
                const SectionHeader(
                  'Strategies',
                  padding: EdgeInsets.only(top: Insets.xxl, bottom: Insets.sm),
                ),
                _ModesTable(plans: plans, selected: _mode, onSelect: (m) => setState(() => _mode = m)),
                const SizedBox(height: Insets.xl),
                _PlanDetails(plan: plans.firstWhere((p) => p.mode == _mode)),
              ],
            ),
      bottom: plans == null ? null : _applyBar(plans.firstWhere((p) => p.mode == _mode)),
    );
  }

  Widget _scaffold(Widget body, {Widget? bottom}) => Scaffold(
    appBar: AppBar(title: const TrText('Budget optimizer')),
    body: body,
    bottomNavigationBar: bottom,
  );

  Widget? _applyBar(OptimizationPlan plan) {
    if (!plan.hasChanges) return null;
    return StickyActionBar(
      child: FilledButton(
        onPressed: () {
          context.read<BuildProvider>().loadBuild(plan.optimized);
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: TrText(tr('{0} plan applied · saved {1}', [tr(plan.mode.label), Formatters.kzt(plan.saved)])),
            ),
          );
          context.pop();
        },
        child: TrText(tr('Apply {0} · −{1}', [tr(plan.mode.label).toLowerCase(), Formatters.kzt(plan.saved)])),
      ),
    );
  }
}

/// Compact comparison of the three strategies: what actually differs.
class _ModesTable extends StatelessWidget {
  const _ModesTable({required this.plans, required this.selected, required this.onSelect});

  final List<OptimizationPlan> plans;
  final OptimizeMode selected;
  final ValueChanged<OptimizeMode> onSelect;

  @override
  Widget build(BuildContext context) {
    return Card(
      clipBehavior: Clip.antiAlias,
      child: DividedColumn(
        children: [
          for (final p in plans)
            InkWell(
              onTap: () => onSelect(p.mode),
              child: Container(
                color: p.mode == selected ? context.colors.primary.withValues(alpha: 0.06) : null,
                padding: const EdgeInsets.symmetric(horizontal: Insets.lg, vertical: Insets.md),
                child: Row(
                  children: [
                    Icon(
                      p.mode == selected ? Icons.radio_button_checked_rounded : Icons.radio_button_unchecked_rounded,
                      size: 20,
                      color: p.mode == selected ? context.colors.primary : context.tokens.textSecondary,
                    ),
                    const SizedBox(width: Insets.md),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          TrText(p.mode.label, style: context.text.titleSmall),
                          TrText(
                            p.hasChanges
                                ? tr('Changes: {0} · {1}', [
                                    p.replacements.length,
                                    p.replacements.map((r) => tr(r.category.label)).join(', '),
                                  ])
                                : 'No cheaper compatible swaps',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: context.text.bodySmall,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: Insets.sm),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        TrText(Formatters.kzt(p.optimized.totalPrice), style: AppText.price(context, size: 15)),
                        TrText(
                          p.fitsBudget ? 'fits budget' : 'still over',
                          style: TextStyle(
                            fontSize: 12,
                            color: p.fitsBudget ? context.tokens.success : context.tokens.error,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _PlanDetails extends StatelessWidget {
  const _PlanDetails({required this.plan});

  final OptimizationPlan plan;

  @override
  Widget build(BuildContext context) {
    final status = CompatibilityResult.overall(plan.results);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TrText(plan.mode.label, style: context.text.titleMedium),
        TrText(plan.mode.description, style: context.text.bodySmall),
        const SizedBox(height: Insets.md),
        Panel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Metric(label: 'Before', value: Formatters.kzt(plan.original.totalPrice)),
                  ),
                  Icon(Icons.arrow_forward_rounded, size: 18, color: context.tokens.textSecondary),
                  const SizedBox(width: Insets.md),
                  Expanded(
                    child: Metric(label: 'After', value: Formatters.kzt(plan.optimized.totalPrice)),
                  ),
                  Expanded(
                    child: Metric(
                      label: 'Money saved',
                      value: Formatters.kzt(plan.saved),
                      valueColor: plan.saved > 0 ? context.tokens.success : null,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: Insets.md),
              StatusLabel(
                status: status,
                label: tr('Compatibility after changes: {0}', [tr(status.label).toLowerCase()]),
              ),
            ],
          ),
        ),
        const SizedBox(height: Insets.lg),
        if (!plan.hasChanges)
          TrText(
            'No cheaper part keeps this build compatible. Try another strategy or change parts manually.',
            style: context.text.bodyMedium,
          )
        else
          Card(
            clipBehavior: Clip.antiAlias,
            child: DividedColumn(children: [for (final r in plan.replacements) _ReplacementRow(r: r)]),
          ),
      ],
    );
  }
}

class _ReplacementRow extends StatelessWidget {
  const _ReplacementRow({required this.r});

  final Replacement r;

  @override
  Widget build(BuildContext context) {
    Widget thumb(Product p) => ClipRRect(
      borderRadius: BorderRadius.circular(Radii.sm),
      child: SizedBox(
        width: 40,
        height: 40,
        child: ProductImage(url: p.imageUrl, category: p.category, iconSize: 18, padding: 3),
      ),
    );
    return Padding(
      padding: const EdgeInsets.all(Insets.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(child: TrText(r.category.label, style: context.text.labelMedium)),
              TrText('−${Formatters.kzt(r.saved)}', style: AppText.spec(context, color: context.tokens.success)),
            ],
          ),
          const SizedBox(height: Insets.sm),
          Row(
            children: [
              thumb(r.from),
              const SizedBox(width: Insets.sm),
              Expanded(
                child: TrText(
                  r.from.name,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: context.text.bodySmall?.copyWith(decoration: TextDecoration.lineThrough),
                ),
              ),
            ],
          ),
          const SizedBox(height: Insets.xs),
          Row(
            children: [
              thumb(r.to),
              const SizedBox(width: Insets.sm),
              Expanded(
                child: TrText(r.to.name, maxLines: 2, overflow: TextOverflow.ellipsis, style: context.text.titleSmall),
              ),
            ],
          ),
          const SizedBox(height: Insets.sm),
          TrText(r.reason, style: context.text.bodySmall),
        ],
      ),
    );
  }
}
