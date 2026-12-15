import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../models/compatibility_result.dart';
import '../models/pc_build.dart';
import '../models/product.dart';
import '../providers/build_provider.dart';
import '../providers/saved_builds_provider.dart';
import '../routes/app_router.dart';
import '../services/compatibility_service.dart';
import '../themes/app_theme.dart';
import '../utils/constants.dart';
import '../utils/formatters.dart';
import '../widgets/build_summary.dart';
import '../widgets/compatibility_badge.dart';
import '../widgets/component_card.dart';
import '../widgets/error_widget.dart';
import '../widgets/text_controller_scope.dart';
import '../widgets/ui.dart';

/// Screen 4 — My Build: the configuration workspace. Every add / replace /
/// remove instantly recalculates price, power and compatibility.
class MyBuildScreen extends StatelessWidget {
  const MyBuildScreen({super.key});

  @override
  Widget build(BuildContext context) {
    // watch → every change in BuildProvider rebuilds this screen.
    final provider = context.watch<BuildProvider>();
    final build = provider.build;

    return Scaffold(
      appBar: AppBar(
        title: InkWell(
          onTap: build.isEmpty ? null : () => _rename(context, build),
          borderRadius: BorderRadius.circular(Radii.sm),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: Insets.xs),
            child: Text(build.isEmpty ? 'My Build' : build.name, overflow: TextOverflow.ellipsis),
          ),
        ),
        actions: [
          if (!build.isEmpty)
            PopupMenuButton<String>(
              tooltip: 'More',
              onSelected: (v) => switch (v) {
                'rename' => _rename(context, build),
                'budget' => showBudgetDialog(context),
                'analysis' => context.push(AppRoutes.analysis),
                'upgrade' => context.push(AppRoutes.upgradeAdvisor),
                'clear' => _confirmClear(context),
                _ => null,
              },
              itemBuilder: (_) => const [
                PopupMenuItem(value: 'rename', child: Text('Rename')),
                PopupMenuItem(value: 'budget', child: Text('Set budget')),
                PopupMenuItem(value: 'analysis', child: Text('Score & power')),
                PopupMenuItem(value: 'upgrade', child: Text('Upgrade advice')),
                PopupMenuItem(value: 'clear', child: Text('Clear build')),
              ],
            ),
        ],
      ),
      body: build.isEmpty
          ? EmptyState(
              icon: Icons.memory_outlined,
              title: 'No parts yet',
              message: 'Add components from the catalog, or let Smart Builder pick a compatible set for your budget.',
              action: Column(
                children: [
                  FilledButton(onPressed: () => context.go(AppRoutes.catalog), child: const Text('Browse catalog')),
                  const SizedBox(height: Insets.sm),
                  TextButton(
                    onPressed: () => context.push(AppRoutes.smartBuilder),
                    child: const Text('Use Smart Builder'),
                  ),
                ],
              ),
            )
          : LayoutBuilder(
              builder: (context, constraints) {
                final summary = BuildSummaryCard(
                  pcBuild: build,
                  results: provider.results,
                  power: provider.power,
                  onSetBudget: () => showBudgetDialog(context),
                );
                final actions = _Actions(pcBuild: build);
                final components = _Components(pcBuild: build, results: provider.results);
                final checks = _AllChecks(results: provider.results);

                if (constraints.maxWidth >= 900) {
                  return Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        flex: 3,
                        child: ListView(padding: const EdgeInsets.all(Insets.screen), children: [components]),
                      ),
                      SizedBox(
                        width: 380,
                        child: ListView(
                          padding: const EdgeInsets.fromLTRB(0, Insets.screen, Insets.screen, Insets.screen),
                          children: [
                            summary,
                            const SizedBox(height: Insets.md),
                            actions,
                            checks,
                          ],
                        ),
                      ),
                    ],
                  );
                }
                return ListView(
                  padding: const EdgeInsets.fromLTRB(Insets.screen, 0, Insets.screen, Insets.x3),
                  children: [
                    summary,
                    const SizedBox(height: Insets.md),
                    actions,
                    const SizedBox(height: Insets.xl),
                    Text('Components', style: context.text.titleMedium),
                    const SizedBox(height: Insets.sm),
                    components,
                    checks,
                  ],
                );
              },
            ),
    );
  }

  Future<void> _rename(BuildContext context, PcBuild build) async {
    final name = await showNameDialog(context, title: 'Rename build', initial: build.name);
    if (name != null && context.mounted) context.read<BuildProvider>().rename(name);
  }
}

Future<void> _confirmClear(BuildContext context) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: const Text('Clear this build?'),
      content: const Text('All parts are removed from My Build. Saved builds are not affected.'),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
        FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Clear')),
      ],
    ),
  );
  if (ok == true && context.mounted) context.read<BuildProvider>().clear();
}

class _Actions extends StatelessWidget {
  const _Actions({required this.pcBuild});

  final PcBuild pcBuild;

  @override
  Widget build(BuildContext context) {
    final isSaved = context.watch<SavedBuildsProvider>().isSaved(pcBuild.id);
    final overBudget = pcBuild.isOverBudget;
    return Row(
      children: [
        Expanded(
          child: FilledButton.icon(
            onPressed: () => _save(context, isSaved),
            icon: Icon(isSaved ? Icons.bookmark_rounded : Icons.bookmark_add_outlined, size: 18),
            label: Text(isSaved ? 'Update saved' : 'Save build', maxLines: 1, overflow: TextOverflow.ellipsis),
          ),
        ),
        const SizedBox(width: Insets.sm),
        Expanded(
          child: OutlinedButton.icon(
            onPressed: () => context.push(AppRoutes.optimize),
            style: overBudget ? OutlinedButton.styleFrom(side: BorderSide(color: context.tokens.warning)) : null,
            icon: Icon(Icons.savings_outlined, size: 18, color: overBudget ? context.tokens.warning : null),
            label: const Text('Optimize', maxLines: 1),
          ),
        ),
        const SizedBox(width: Insets.sm),
        SizedBox(
          width: 48,
          height: 48,
          child: IconButton.outlined(
            tooltip: 'Score & power',
            style: IconButton.styleFrom(side: BorderSide(color: context.tokens.border)),
            onPressed: () => context.push(AppRoutes.analysis),
            icon: const Icon(Icons.insights_outlined, size: 20),
          ),
        ),
      ],
    );
  }

  Future<void> _save(BuildContext context, bool isSaved) async {
    final now = DateTime.now();
    final name = await showNameDialog(
      context,
      title: isSaved ? 'Update saved build' : 'Save build',
      initial: pcBuild.name == 'My Build' && !isSaved ? 'Build ${now.day}.${now.month}' : pcBuild.name,
    );
    if (name == null || !context.mounted) return;
    final buildProvider = context.read<BuildProvider>();
    buildProvider.rename(name);
    context.read<SavedBuildsProvider>().save(buildProvider.build);
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          persist: false,
          content: Text('Saved “$name”'),
          action: SnackBarAction(label: 'Open', onPressed: () => context.go(AppRoutes.savedBuilds)),
        ),
      );
  }
}

class _Components extends StatelessWidget {
  const _Components({required this.pcBuild, required this.results});

  final PcBuild pcBuild;
  final List<CompatibilityResult> results;

  @override
  Widget build(BuildContext context) {
    final cpu = pcBuild[ComponentCategory.cpu];
    final bySlot = <ComponentCategory, List<CompatibilityResult>>{};
    for (final r in results.where((r) => r.isProblem)) {
      final slot = CompatibilityService.slotFor(r.code);
      if (slot != null) bySlot.putIfAbsent(slot, () => []).add(r);
    }
    final incomplete = results.where((r) => r.code == 'incomplete').toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Card(
          clipBehavior: Clip.antiAlias,
          child: DividedColumn(
            children: [
              for (final category in ComponentCategory.values)
                ComponentCard(
                  category: category,
                  product: pcBuild[category],
                  issues: bySlot[category] ?? const [],
                  optional:
                      (category == ComponentCategory.gpu && (cpu?.specBool('integratedGraphics') ?? false)) ||
                      (category == ComponentCategory.cooler && (cpu?.specBool('includesCooler') ?? false)),
                  onAdd: () => context.go(AppRoutes.catalogFor(category)),
                  onReplace: () => context.go(AppRoutes.catalogFor(category)),
                  onRemove: () => context.read<BuildProvider>().removeComponent(category),
                  onTap: pcBuild[category] == null
                      ? null
                      : () => context.push(AppRoutes.product(pcBuild[category]!.id)),
                ),
            ],
          ),
        ),
        for (final r in incomplete)
          Padding(
            padding: const EdgeInsets.only(top: Insets.sm),
            child: CompatibilityTile(result: r),
          ),
      ],
    );
  }
}

class _AllChecks extends StatelessWidget {
  const _AllChecks({required this.results});

  final List<CompatibilityResult> results;

  @override
  Widget build(BuildContext context) {
    if (results.isEmpty) return const SizedBox.shrink();
    return Theme(
      data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
      child: ExpansionTile(
        tilePadding: EdgeInsets.zero,
        childrenPadding: EdgeInsets.zero,
        title: Text('All compatibility checks (${results.length})', style: context.text.labelLarge),
        children: [CompatibilityList(results: results)],
      ),
    );
  }
}

/// Text input dialog shared by save / rename actions.
Future<String?> showNameDialog(BuildContext context, {required String title, String initial = ''}) {
  return showDialog<String>(
    context: context,
    builder: (_) => TextControllerScope(
      initialText: initial,
      builder: (context, controller) {
        void submit() {
          final value = controller.text.trim();
          if (value.isNotEmpty) Navigator.pop(context, value);
        }

        return AlertDialog(
          title: Text(title),
          content: TextField(
            controller: controller,
            autofocus: true,
            maxLength: 40,
            decoration: const InputDecoration(hintText: 'Build name'),
            onSubmitted: (_) => submit(),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
            FilledButton(onPressed: submit, child: const Text('Save')),
          ],
        );
      },
    ),
  );
}

/// Budget dialog with presets; persists through BuildProvider.
Future<void> showBudgetDialog(BuildContext context) async {
  final provider = context.read<BuildProvider>();
  final result = await showDialog<double?>(
    context: context,
    builder: (_) => TextControllerScope(
      initialText: provider.budget?.round().toString() ?? '',
      builder: (context, controller) => AlertDialog(
        title: const Text('Budget'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TextField(
                controller: controller,
                keyboardType: TextInputType.number,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                decoration: const InputDecoration(suffixText: '₸', hintText: 'e.g. 500000'),
              ),
              const SizedBox(height: Insets.md),
              Wrap(
                spacing: Insets.sm,
                runSpacing: Insets.sm,
                children: [
                  for (final preset in kBudgetPresets)
                    ActionChip(
                      label: Text(Formatters.kzt(preset)),
                      onPressed: () => controller.text = preset.round().toString(),
                    ),
                ],
              ),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, -1.0), child: const Text('Remove')),
          FilledButton(
            onPressed: () {
              final value = double.tryParse(controller.text);
              Navigator.pop(context, value != null && value > 0 ? value : null);
            },
            child: const Text('Apply'),
          ),
        ],
      ),
    ),
  );
  if (result == null) return;
  provider.setBudget(result < 0 ? null : result);
}
