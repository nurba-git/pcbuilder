import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../data/game_catalog.dart';
import '../l10n/tr.dart';
import '../models/product.dart';
import '../providers/build_provider.dart';
import '../providers/product_provider.dart';
import '../providers/saved_builds_provider.dart';
import '../routes/app_router.dart';
import '../services/game_builder_service.dart';
import '../themes/app_theme.dart';
import '../utils/constants.dart';
import '../utils/formatters.dart';
import '../widgets/build_summary.dart';
import '../widgets/component_card.dart';
import '../widgets/loading_widget.dart';
import '../widgets/ui.dart';
import 'my_build_screen.dart' show showNameDialog;

GamePlan _runPlan((List<GameInfo>, GameResolution, GameQuality, double, List<Product>) i) =>
    const GameBuilderService().plan(games: i.$1, resolution: i.$2, quality: i.$3, budget: i.$4, catalog: i.$5);

/// Game-based builder: choose games, resolution, quality and budget; see the
/// official requirements next to a compatible build.
class GameBuilderScreen extends StatefulWidget {
  const GameBuilderScreen({super.key});

  @override
  State<GameBuilderScreen> createState() => _GameBuilderScreenState();
}

class _GameBuilderScreenState extends State<GameBuilderScreen> {
  final _search = TextEditingController();
  final _budget = TextEditingController(text: '600000');
  final Set<String> _selected = {};
  GameResolution _resolution = GameResolution.fhd;
  GameQuality _quality = GameQuality.high;
  GamePlan? _plan;
  bool _working = false;

  @override
  void dispose() {
    _search.dispose();
    _budget.dispose();
    super.dispose();
  }

  List<GameInfo> get _chosen => kGames.where((g) => _selected.contains(g.id)).toList();

  Future<void> _find() async {
    final catalog = context.read<ProductProvider>().products;
    final budget = double.tryParse(_budget.text) ?? 0;
    if (catalog.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: TrText('The catalog is not loaded yet.')));
      return;
    }
    if (budget < 100000) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: TrText('Enter a budget of at least 100 000 ₸')));
      return;
    }
    setState(() => _working = true);
    final plan = await compute(_runPlan, (_chosen, _resolution, _quality, budget, catalog));
    if (!mounted) return;
    setState(() {
      _working = false;
      _plan = plan;
    });
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: _plan == null,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) setState(() => _plan = null);
      },
      child: Scaffold(
        appBar: AppBar(title: TrText(_plan == null ? 'Build for games' : 'Recommended PC')),
        body: _working
            ? const LoadingWidget(message: 'Matching official requirements…')
            : _plan == null
            ? _selection()
            : _result(_plan!),
        bottomNavigationBar: _working ? null : (_plan == null ? _selectionBar() : _resultBar(_plan!)),
      ),
    );
  }

  // ------------------------------------------------------------ Selection
  Widget _selection() {
    final q = _search.text.trim().toLowerCase();
    final games = kGames.where((g) => q.isEmpty || g.title.toLowerCase().contains(q)).toList();

    return ListView(
      padding: const EdgeInsets.only(bottom: Insets.xxl),
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: Insets.screen),
          child: TextField(
            controller: _search,
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(
              hintText: tr('Search games'),
              prefixIcon: const Icon(Icons.search_rounded, size: 20),
            ),
          ),
        ),
        const SizedBox(height: Insets.sm),
        if (games.isEmpty)
          Padding(
            padding: const EdgeInsets.all(Insets.xxl),
            child: TrText(
              tr('No games match “{0}”.', [_search.text]),
              textAlign: TextAlign.center,
              style: context.text.bodySmall,
            ),
          ),
        for (final g in games) ...[
          _GameRow(
            game: g,
            selected: _selected.contains(g.id),
            onTap: () => setState(() => _selected.contains(g.id) ? _selected.remove(g.id) : _selected.add(g.id)),
          ),
          const Divider(height: 1, indent: Insets.screen),
        ],
        const SectionHeader('Resolution'),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: Insets.screen),
          child: SegmentedButton<GameResolution>(
            segments: [for (final r in GameResolution.values) ButtonSegment(value: r, label: TrText(r.label))],
            selected: {_resolution},
            showSelectedIcon: false,
            onSelectionChanged: (s) => setState(() => _resolution = s.first),
          ),
        ),
        const SectionHeader('Graphics quality'),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: Insets.screen),
          child: SegmentedButton<GameQuality>(
            segments: [for (final r in GameQuality.values) ButtonSegment(value: r, label: TrText(r.label))],
            selected: {_quality},
            showSelectedIcon: false,
            onSelectionChanged: (s) => setState(() => _quality = s.first),
          ),
        ),
        const SectionHeader('Budget'),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: Insets.screen),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TextField(
                controller: _budget,
                keyboardType: TextInputType.number,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                decoration: const InputDecoration(suffixText: '₸'),
                onChanged: (_) => setState(() {}),
              ),
              const SizedBox(height: Insets.sm),
              Wrap(
                spacing: Insets.sm,
                runSpacing: Insets.sm,
                children: [
                  for (final p in kBudgetPresets.skip(1))
                    ChoiceChip(
                      label: TrText(Formatters.kzt(p)),
                      selected: _budget.text == p.round().toString(),
                      onSelected: (_) => setState(() => _budget.text = p.round().toString()),
                    ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _selectionBar() => StickyActionBar(
    child: FilledButton(
      onPressed: _selected.isEmpty ? null : _find,
      child: TrText(
        _selected.isEmpty ? 'Select at least one game' : tr('Find a build for games: {0}', [_selected.length]),
      ),
    ),
  );

  // --------------------------------------------------------------- Result
  Widget _result(GamePlan plan) {
    final r = plan.result;
    final build = r.build;
    return ListView(
      padding: const EdgeInsets.fromLTRB(Insets.screen, 0, Insets.screen, Insets.xxl),
      children: [
        TrText(
          '${_chosen.map((g) => g.title).join(', ')} · ${tr(_resolution.label)} · ${tr(_quality.label)}',
          style: context.text.bodySmall,
        ),
        const SizedBox(height: Insets.lg),
        TrText('Targets (PCBuilder estimate)', style: context.text.titleMedium),
        const SizedBox(height: Insets.xs),
        Panel(
          padding: const EdgeInsets.symmetric(horizontal: Insets.lg, vertical: Insets.xs),
          child: DividedColumn(
            children: [
              KeyValueRow(
                label: tr('GPU tier ≥ {0}', [plan.minGpuTier]),
                value: tr('set by {0}', [plan.drivers['GPU']]),
              ),
              KeyValueRow(
                label: tr('CPU tier ≥ {0}', [plan.minCpuTier]),
                value: tr('set by {0}', [plan.drivers['CPU']]),
              ),
              KeyValueRow(label: tr('RAM ≥ {0} GB', [plan.minRamGb]), value: tr('set by {0}', [plan.drivers['RAM']])),
            ],
          ),
        ),
        const SizedBox(height: Insets.sm),
        TrText(
          tr(
            'Targets start from each game’s official recommended hardware (mapped to the app’s relative tiers) and add tiers for {0} and {1} quality. No FPS is estimated.',
            [tr(_resolution.label), tr(_quality.label).toLowerCase()],
          ),
          style: context.text.bodySmall,
        ),
        if (plan.limitedByCatalog)
          InlineNotice(
            icon: Icons.info_outline_rounded,
            color: context.tokens.warning,
            text: 'Even the strongest GPU in the catalog is below this target; upscaling (DLSS/FSR) or lower settings may be needed.',
          ),
        const SizedBox(height: Insets.xl),
        if (build == null) ...[
          TrText('No build found', style: context.text.titleMedium),
          const SizedBox(height: Insets.xs),
          TrText(r.message, style: context.text.bodyMedium),
        ] else ...[
          TrText('Build', style: context.text.titleMedium),
          const SizedBox(height: Insets.sm),
          BuildSummaryCard(pcBuild: build, results: r.compatibility, power: r.power!),
          const SizedBox(height: Insets.md),
          Card(
            clipBehavior: Clip.antiAlias,
            child: DividedColumn(
              children: [
                for (final c in ComponentCategory.values)
                  if (build[c] != null)
                    ComponentCard(
                      category: c,
                      product: build[c],
                      note: r.reasons[c],
                      onTap: () => context.push(AppRoutes.product(build[c]!.id)),
                    ),
              ],
            ),
          ),
        ],
        const SizedBox(height: Insets.xl),
        TrText('Official system requirements', style: context.text.titleMedium),
        TrText('As published on each game’s Steam store page.', style: context.text.bodySmall),
        const SizedBox(height: Insets.sm),
        for (final g in _chosen) _Requirements(game: g),
      ],
    );
  }

  Widget _resultBar(GamePlan plan) {
    final build = plan.result.build;
    return StickyActionBar(
      child: Row(
        children: [
          IconButton.outlined(
            tooltip: tr('Change games or settings'),
            style: IconButton.styleFrom(minimumSize: const Size(48, 48)),
            onPressed: () => setState(() => _plan = null),
            icon: const Icon(Icons.tune_rounded),
          ),
          if (build != null) ...[
            const SizedBox(width: Insets.sm),
            Expanded(
              child: OutlinedButton(
                onPressed: () async {
                  final name = await showNameDialog(
                    context,
                    title: 'Save build',
                    initial: tr('Gaming {0}', [tr(_resolution.label)]),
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
                  context.read<BuildProvider>().loadBuild(
                    build.copyWith(name: tr('Gaming {0}', [tr(_resolution.label)])),
                  );
                  context.go(AppRoutes.myBuild);
                },
                child: const TrText('Use build'),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _GameRow extends StatelessWidget {
  const _GameRow({required this.game, required this.selected, required this.onTap});

  final GameInfo game;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: Insets.screen, vertical: Insets.sm + 2),
        child: Row(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(Radii.sm),
              child: SizedBox(
                width: 107,
                height: 50,
                child: Image.network(
                  game.cover,
                  fit: BoxFit.cover,
                  webHtmlElementStrategy: WebHtmlElementStrategy.fallback,
                  errorBuilder: (_, _, _) => ColoredBox(
                    color: context.tokens.surfaceAlt,
                    child: Icon(Icons.sports_esports_outlined, color: context.tokens.textSecondary),
                  ),
                ),
              ),
            ),
            const SizedBox(width: Insets.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  TrText(game.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: context.text.titleSmall),
                  TrText(game.genre, style: context.text.bodySmall),
                ],
              ),
            ),
            Checkbox(value: selected, onChanged: (_) => onTap()),
          ],
        ),
      ),
    );
  }
}

class _Requirements extends StatelessWidget {
  const _Requirements({required this.game});

  final GameInfo game;

  @override
  Widget build(BuildContext context) {
    Widget block(String title, SystemRequirement r) => Padding(
      padding: const EdgeInsets.only(top: Insets.sm),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TrText(title, style: context.text.labelLarge),
          KeyValueRow(label: 'Processor', value: r.cpu),
          KeyValueRow(label: 'Graphics', value: r.gpu),
          KeyValueRow(label: 'Memory', value: '${r.ramGb} GB'),
        ],
      ),
    );

    return Padding(
      padding: const EdgeInsets.only(bottom: Insets.md),
      child: Panel(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TrText(game.title, style: context.text.titleSmall),
            block('Minimum', game.minimum),
            if (game.recommended != null)
              block('Recommended', game.recommended!)
            else
              Padding(
                padding: const EdgeInsets.only(top: Insets.sm),
                child: TrText('No recommended requirements published.', style: context.text.bodySmall),
              ),
          ],
        ),
      ),
    );
  }
}
