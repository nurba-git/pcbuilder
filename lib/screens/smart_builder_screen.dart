import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../l10n/tr.dart';
import '../models/product.dart';
import '../models/user_preferences.dart';
import '../providers/build_provider.dart';
import '../providers/product_provider.dart';
import '../providers/saved_builds_provider.dart';
import '../routes/app_router.dart';
import '../services/smart_builder_service.dart';
import '../themes/app_theme.dart';
import '../utils/constants.dart';
import '../utils/formatters.dart';
import '../widgets/build_summary.dart';
import '../widgets/component_card.dart';
import '../widgets/error_widget.dart';
import '../widgets/loading_widget.dart';
import '../widgets/ui.dart';
import 'my_build_screen.dart' show showNameDialog;

/// Runs the builder in a background isolate (compute needs a top-level
/// function) so the UI stays smooth while thousands of combinations are tried.
BuilderResult _runBuilder((List<Product>, UserPreferences) input) =>
    const SmartBuilderService().generate(input.$1, input.$2);

/// Screen 5 — Smart Builder wizard:
/// 1 use → 2 budget → 3 preferences → 4 generate → 5 review.
class SmartBuilderScreen extends StatefulWidget {
  const SmartBuilderScreen({super.key, this.initialPreferences});

  /// When opened from a recommended build, generation starts immediately.
  final UserPreferences? initialPreferences;

  @override
  State<SmartBuilderScreen> createState() => _SmartBuilderScreenState();
}

class _SmartBuilderScreenState extends State<SmartBuilderScreen> {
  static const _titles = ['Intended use', 'Budget', 'Preferences', 'Generating', 'Your build'];

  int _step = 0;
  BuildPurpose _purpose = BuildPurpose.gaming;
  String? _cpuBrand;
  String? _gpuBrand;
  BuildPriority _priority = BuildPriority.performance;
  BuilderResult? _result;
  bool _generating = false;
  late final TextEditingController _budgetController;

  @override
  void initState() {
    super.initState();
    final initial = widget.initialPreferences;
    var budget = context.read<BuildProvider>().budget ?? 500000;
    if (initial != null) {
      _purpose = initial.purpose;
      budget = initial.budget;
      _cpuBrand = initial.cpuBrand;
      _gpuBrand = initial.gpuBrand;
      _priority = initial.priority;
    }
    _budgetController = TextEditingController(text: budget.round().toString());
    if (initial != null) WidgetsBinding.instance.addPostFrameCallback((_) => _generate());
  }

  @override
  void dispose() {
    _budgetController.dispose();
    super.dispose();
  }

  double get _budget => double.tryParse(_budgetController.text) ?? 0;

  UserPreferences get _prefs => UserPreferences(
    budget: _budget,
    purpose: _purpose,
    cpuBrand: _cpuBrand,
    gpuBrand: _gpuBrand,
    priority: _priority,
  );

  Future<void> _generate() async {
    final products = context.read<ProductProvider>().products;
    setState(() {
      _step = 3;
      _generating = true;
      _result = null;
    });
    if (products.isEmpty) {
      setState(() {
        _generating = false;
        _result = const BuilderResult(
          success: false,
          message: 'The component catalog is not loaded yet. Check your connection and try again.',
        );
      });
      return;
    }
    final result = await compute(_runBuilder, (products, _prefs));
    if (!mounted) return;
    setState(() {
      _generating = false;
      _result = result;
      if (result.success) _step = 4;
    });
  }

  void _next() {
    if (_step == 1 && _budget < 50000) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: TrText('Enter a budget of at least 50 000 ₸')));
      return;
    }
    if (_step == 2) {
      _generate();
      return;
    }
    setState(() => _step++);
  }

  void _back() {
    if (_step == 0) {
      context.pop();
      return;
    }
    setState(() => _step = _step >= 3 ? 2 : _step - 1);
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: _step == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _back();
      },
      child: Scaffold(
        appBar: AppBar(
          leading: IconButton(icon: const Icon(Icons.arrow_back_rounded), tooltip: tr('Back'), onPressed: _back),
          title: const TrText('Smart Builder'),
        ),
        body: Column(
          children: [
            _Progress(step: _step, title: _titles[_step]),
            Expanded(
              child: AnimatedSwitcher(
                duration: Motion.normal,
                child: KeyedSubtree(key: ValueKey(_step), child: _buildStep()),
              ),
            ),
          ],
        ),
        bottomNavigationBar: switch (_step) {
          <= 2 => StickyActionBar(
            child: FilledButton(onPressed: _next, child: TrText(_step == 2 ? 'Generate build' : 'Continue')),
          ),
          4 => _reviewActions(),
          _ => null,
        },
      ),
    );
  }

  Widget _buildStep() => switch (_step) {
    0 => _purposeStep(),
    1 => _budgetStep(),
    2 => _preferencesStep(),
    3 => _generateStep(),
    _ => _reviewStep(),
  };

  Widget _scroll(List<Widget> children) => ListView(
    padding: const EdgeInsets.fromLTRB(Insets.screen, Insets.sm, Insets.screen, Insets.xxl),
    children: children,
  );

  // ---------------------------------------------------------- Step 1
  Widget _purposeStep() {
    return _scroll([
      TrText('What will this PC mainly be used for?', style: context.text.bodyMedium),
      const SizedBox(height: Insets.md),
      Card(
        clipBehavior: Clip.antiAlias,
        child: DividedColumn(
          children: [
            for (final p in BuildPurpose.values)
              _ChoiceRow(
                icon: p.icon,
                title: p.label,
                subtitle: p.description,
                selected: p == _purpose,
                onTap: () => setState(() => _purpose = p),
              ),
          ],
        ),
      ),
    ]);
  }

  // ---------------------------------------------------------- Step 2
  Widget _budgetStep() {
    return _scroll([
      TrText('Maximum budget for the whole PC (all 8 parts).', style: context.text.bodyMedium),
      const SizedBox(height: Insets.md),
      TextField(
        controller: _budgetController,
        keyboardType: TextInputType.number,
        inputFormatters: [FilteringTextInputFormatter.digitsOnly],
        style: AppText.price(context, size: 22),
        decoration: const InputDecoration(suffixText: '₸'),
        onChanged: (_) => setState(() {}),
      ),
      const SizedBox(height: Insets.md),
      Wrap(
        spacing: Insets.sm,
        runSpacing: Insets.sm,
        children: [
          for (final preset in kBudgetPresets)
            ChoiceChip(
              label: TrText(Formatters.kzt(preset)),
              selected: _budgetController.text == preset.round().toString(),
              onSelected: (_) => setState(() => _budgetController.text = preset.round().toString()),
            ),
        ],
      ),
    ]);
  }

  // ---------------------------------------------------------- Step 3
  Widget _preferencesStep() {
    Widget group(String title, Widget control) => Padding(
      padding: const EdgeInsets.only(bottom: Insets.xl),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TrText(title, style: context.text.labelLarge),
          const SizedBox(height: Insets.sm),
          control,
        ],
      ),
    );

    return _scroll([
      group(
        'Processor',
        SegmentedButton<String>(
          segments: const [
            ButtonSegment(value: 'any', label: TrText('Any')),
            ButtonSegment(value: 'Intel', label: TrText('Intel')),
            ButtonSegment(value: 'AMD', label: TrText('AMD')),
          ],
          selected: {_cpuBrand ?? 'any'},
          showSelectedIcon: false,
          onSelectionChanged: (s) => setState(() => _cpuBrand = s.first == 'any' ? null : s.first),
        ),
      ),
      group(
        'Graphics',
        SegmentedButton<String>(
          segments: const [
            ButtonSegment(value: 'any', label: TrText('Any')),
            ButtonSegment(value: 'NVIDIA', label: TrText('NVIDIA')),
            ButtonSegment(value: 'AMD', label: TrText('AMD')),
          ],
          selected: {_gpuBrand ?? 'any'},
          showSelectedIcon: false,
          onSelectionChanged: (s) => setState(() => _gpuBrand = s.first == 'any' ? null : s.first),
        ),
      ),
      group(
        'Priority',
        Card(
          clipBehavior: Clip.antiAlias,
          child: DividedColumn(
            children: [
              for (final p in BuildPriority.values)
                _ChoiceRow(
                  title: p.label,
                  subtitle: p.description,
                  selected: p == _priority,
                  onTap: () => setState(() => _priority = p),
                ),
            ],
          ),
        ),
      ),
    ]);
  }

  // ---------------------------------------------------------- Step 4
  Widget _generateStep() {
    if (_generating) return const LoadingWidget(message: 'Checking compatible combinations…');
    final result = _result;
    if (result == null) return const SizedBox.shrink();
    return AppErrorWidget(
      icon: Icons.savings_outlined,
      title: 'No build fits',
      message: result.message,
      retryLabel: 'Change budget',
      onRetry: () => setState(() => _step = 1),
    );
  }

  // ---------------------------------------------------------- Step 5
  Widget _reviewStep() {
    final result = _result;
    final build = result?.build;
    if (result == null || build == null) return const SizedBox.shrink();

    return _scroll([
      TrText(result.message, style: context.text.bodyMedium?.copyWith(color: context.tokens.textSecondary)),
      const SizedBox(height: Insets.md),
      BuildSummaryCard(pcBuild: build, results: result.compatibility, power: result.power!),
      const SizedBox(height: Insets.xl),
      TrText('Why these parts', style: context.text.titleMedium),
      const SizedBox(height: Insets.sm),
      Card(
        clipBehavior: Clip.antiAlias,
        child: DividedColumn(
          children: [
            for (final category in ComponentCategory.values)
              if (build[category] != null || result.reasons[category] != null)
                ComponentCard(
                  category: category,
                  product: build[category],
                  note: result.reasons[category],
                  optional: true,
                  onTap: build[category] == null ? null : () => context.push(AppRoutes.product(build[category]!.id)),
                ),
          ],
        ),
      ),
      const SizedBox(height: Insets.lg),
      TrText('How the score works', style: context.text.labelLarge),
      const SizedBox(height: Insets.xs),
      for (final line in result.explanation.take(1)) TrText(line, style: context.text.bodySmall),
      TrText(
        'Every candidate must pass all compatibility checks and fit the budget; the highest score wins.',
        style: context.text.bodySmall,
      ),
    ]);
  }

  Widget _reviewActions() {
    final build = _result?.build;
    if (build == null) return const SizedBox.shrink();
    return StickyActionBar(
      child: Row(
        children: [
          IconButton.outlined(
            tooltip: tr('Regenerate'),
            style: IconButton.styleFrom(
              side: BorderSide(color: context.tokens.border),
              minimumSize: const Size(48, 48),
            ),
            onPressed: () => setState(() => _step = 0),
            icon: const Icon(Icons.restart_alt_rounded),
          ),
          const SizedBox(width: Insets.sm),
          Expanded(
            child: OutlinedButton(
              onPressed: () async {
                final name = await showNameDialog(
                  context,
                  title: 'Save build',
                  initial: tr('{0} build', [tr(_purpose.label)]),
                );
                if (name == null || !mounted) return;
                context.read<SavedBuildsProvider>().save(build.copyWith(name: name));
                ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: TrText(tr('Saved “{0}”', [name]))));
              },
              child: const TrText('Save'),
            ),
          ),
          const SizedBox(width: Insets.sm),
          Expanded(
            flex: 2,
            child: FilledButton(
              onPressed: () {
                context.read<BuildProvider>().loadBuild(build.copyWith(name: tr('{0} build', [tr(_purpose.label)])));
                context.go(AppRoutes.myBuild);
              },
              child: const TrText('Use and edit'),
            ),
          ),
        ],
      ),
    );
  }
}

class _Progress extends StatelessWidget {
  const _Progress({required this.step, required this.title});

  final int step;
  final String title;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(Insets.screen, 0, Insets.screen, Insets.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TrText(tr('Step {0} of 5', [step + 1]), style: AppText.caption(context)),
          const SizedBox(height: 2),
          TrText(title, style: context.text.headlineSmall),
          const SizedBox(height: Insets.md),
          ThinBar(value: (step + 1) / 5, height: 4),
        ],
      ),
    );
  }
}

/// Single-choice row with a check mark (no oversized coloured cards).
class _ChoiceRow extends StatelessWidget {
  const _ChoiceRow({
    required this.title,
    required this.subtitle,
    required this.selected,
    required this.onTap,
    this.icon,
  });

  final IconData? icon;
  final String title;
  final String subtitle;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: Insets.lg, vertical: Insets.md),
        child: Row(
          children: [
            if (icon != null) ...[IconTile(icon: icon!, size: 36), const SizedBox(width: Insets.md)],
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  TrText(title, style: context.text.titleSmall),
                  TrText(subtitle, style: context.text.bodySmall),
                ],
              ),
            ),
            AnimatedSwitcher(
              duration: Motion.fast,
              child: selected
                  ? Icon(Icons.check_circle_rounded, key: const ValueKey(1), color: context.colors.primary)
                  : Icon(Icons.circle_outlined, key: const ValueKey(0), color: context.tokens.border),
            ),
          ],
        ),
      ),
    );
  }
}
