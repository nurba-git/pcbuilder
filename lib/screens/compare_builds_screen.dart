import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../models/compatibility_result.dart';
import '../models/pc_build.dart';
import '../models/product.dart';
import '../providers/build_provider.dart';
import '../providers/saved_builds_provider.dart';
import '../providers/security_provider.dart';
import '../routes/app_router.dart';
import '../services/build_analysis_service.dart';
import '../services/compatibility_service.dart';
import '../themes/app_theme.dart';
import '../utils/formatters.dart';
import '../widgets/error_widget.dart';

/// Side-by-side comparison of two builds (saved builds or the current one).
class CompareBuildsScreen extends StatefulWidget {
  const CompareBuildsScreen({super.key, this.firstId, this.secondId});

  final String? firstId;
  final String? secondId;

  @override
  State<CompareBuildsScreen> createState() => _CompareBuildsScreenState();
}

class _CompareBuildsScreenState extends State<CompareBuildsScreen> {
  static const _currentId = '__current__';
  String? _a;
  String? _b;
  bool _onlyDifferences = false;

  @override
  void initState() {
    super.initState();
    _a = widget.firstId;
    _b = widget.secondId;
  }

  @override
  Widget build(BuildContext context) {
    final unlocked = context.watch<SecurityProvider>().isUnlocked;
    final saved = context.watch<SavedBuildsProvider>().builds;
    final current = context.watch<BuildProvider>().build;
    final options = <PcBuild>[if (!current.isEmpty) current.copyWith(id: _currentId, name: 'Current build'), ...saved];

    if (!unlocked) {
      return Scaffold(
        appBar: AppBar(title: const Text('Compare builds')),
        body: AppErrorWidget(
          icon: Icons.lock_outline_rounded,
          title: 'Locked',
          message: 'Unlock Saved builds with your PIN first.',
          retryLabel: 'Unlock',
          onRetry: () => context.go(AppRoutes.savedBuilds),
        ),
      );
    }
    if (options.length < 2) {
      return Scaffold(
        appBar: AppBar(title: const Text('Compare builds')),
        body: EmptyState(
          icon: Icons.compare_arrows_rounded,
          title: 'Two builds needed',
          message: 'Save at least one build, or have a current build plus one saved build, to compare them.',
          action: FilledButton(onPressed: () => context.go(AppRoutes.myBuild), child: const Text('Go to My Build')),
        ),
      );
    }

    PcBuild? find(String? id) => options.where((b) => b.id == id).firstOrNull;
    final a = find(_a) ?? options[0];
    final b = find(_b) ?? options.firstWhere((o) => o.id != a.id, orElse: () => options[1]);

    return Scaffold(
      appBar: AppBar(title: const Text('Compare builds')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(Insets.screen, 0, Insets.screen, Insets.xxl),
        children: [
          Row(
            children: [
              Expanded(
                child: _Picker(value: a, options: options, onChanged: (v) => setState(() => _a = v.id)),
              ),
              const SizedBox(width: Insets.md),
              Expanded(
                child: _Picker(value: b, options: options, onChanged: (v) => setState(() => _b = v.id)),
              ),
            ],
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Show only differences'),
            value: _onlyDifferences,
            onChanged: (v) => setState(() => _onlyDifferences = v),
          ),
          const Divider(height: 1),
          ..._rows(context, a, b),
          const SizedBox(height: Insets.lg),
          Text(
            'Tiers and the upgrade score are PCBuilder\'s rule-based estimates, not benchmarks. '
            'Highlighted values are the better side.',
            style: context.text.bodySmall,
          ),
        ],
      ),
    );
  }

  List<Widget> _rows(BuildContext context, PcBuild a, PcBuild b) {
    const service = CompatibilityService();
    const analysis = BuildAnalysisService();
    final ra = service.check(a);
    final rb = service.check(b);
    final pa = service.estimatePower(a).totalWatts;
    final pb = service.estimatePower(b).totalWatts;
    int ram(PcBuild x) => x[ComponentCategory.ram]?.specInt('capacity') ?? 0;
    int storage(PcBuild x) => x[ComponentCategory.storage]?.specInt('capacity') ?? 0;
    String part(PcBuild x, ComponentCategory c) => x[c]?.name ?? '—';
    int tier(PcBuild x, ComponentCategory c) => x[c]?.tier ?? 0;
    final ua = analysis.score(a)?.upgrade;
    final ub = analysis.score(b)?.upgrade;

    // (label, left, right, better: -1 left, 1 right, 0 none)
    final rows = <(String, String, String, int)>[
      ('Total price', Formatters.kzt(a.totalPrice), Formatters.kzt(b.totalPrice), _cmp(b.totalPrice, a.totalPrice)),
      (
        'CPU',
        part(a, ComponentCategory.cpu),
        part(b, ComponentCategory.cpu),
        _cmp(tier(a, ComponentCategory.cpu), tier(b, ComponentCategory.cpu)),
      ),
      (
        'GPU',
        part(a, ComponentCategory.gpu),
        part(b, ComponentCategory.gpu),
        _cmp(tier(a, ComponentCategory.gpu), tier(b, ComponentCategory.gpu)),
      ),
      ('RAM', ram(a) == 0 ? '—' : '${ram(a)} GB', ram(b) == 0 ? '—' : '${ram(b)} GB', _cmp(ram(a), ram(b))),
      (
        'Storage',
        storage(a) == 0 ? '—' : '${storage(a)} GB',
        storage(b) == 0 ? '—' : '${storage(b)} GB',
        _cmp(storage(a), storage(b)),
      ),
      ('Est. power', pa == 0 ? '—' : '~$pa W', pb == 0 ? '—' : '~$pb W', 0),
      (
        'Compatibility',
        CompatibilityResult.overall(ra).label,
        CompatibilityResult.overall(rb).label,
        _cmp(-CompatibilityResult.overall(ra).severity, -CompatibilityResult.overall(rb).severity),
      ),
      ('Upgrade potential', ua == null ? '—' : '$ua / 100', ub == null ? '—' : '$ub / 100', _cmp(ua ?? 0, ub ?? 0)),
      for (final c in [
        ComponentCategory.motherboard,
        ComponentCategory.psu,
        ComponentCategory.pcCase,
        ComponentCategory.cooler,
      ])
        (c.label, part(a, c), part(b, c), 0),
    ];

    final visible = _onlyDifferences ? rows.where((r) => r.$2 != r.$3).toList() : rows;
    if (visible.isEmpty) {
      return [
        Padding(
          padding: const EdgeInsets.symmetric(vertical: Insets.xxl),
          child: Text('These builds are identical.', textAlign: TextAlign.center, style: context.text.bodyMedium),
        ),
      ];
    }
    return [
      for (final r in visible) ...[
        _CompareRow(label: r.$1, left: r.$2, right: r.$3, better: r.$4),
        const Divider(height: 1),
      ],
    ];
  }

  /// -1 if [a] is better (bigger), 1 if [b] is, 0 if equal.
  static int _cmp(num a, num b) => a == b ? 0 : (a > b ? -1 : 1);
}

class _Picker extends StatelessWidget {
  const _Picker({required this.value, required this.options, required this.onChanged});

  final PcBuild value;
  final List<PcBuild> options;
  final ValueChanged<PcBuild> onChanged;

  @override
  Widget build(BuildContext context) {
    return DropdownButtonFormField<String>(
      initialValue: value.id,
      isExpanded: true,
      decoration: const InputDecoration(),
      items: [
        for (final o in options)
          DropdownMenuItem(
            value: o.id,
            child: Text(o.name, maxLines: 1, overflow: TextOverflow.ellipsis),
          ),
      ],
      onChanged: (id) => onChanged(options.firstWhere((o) => o.id == id)),
    );
  }
}

class _CompareRow extends StatelessWidget {
  const _CompareRow({required this.label, required this.left, required this.right, required this.better});

  final String label;
  final String left;
  final String right;
  final int better;

  @override
  Widget build(BuildContext context) {
    Widget cell(String text, bool highlight) => Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Text(
            text,
            style: AppText.spec(
              context,
              color: context.colors.onSurface,
            ).copyWith(fontSize: 14, fontWeight: highlight ? FontWeight.w600 : FontWeight.w400),
          ),
        ),
        if (highlight) Icon(Icons.arrow_drop_up_rounded, size: 20, color: context.tokens.success),
      ],
    );

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: Insets.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: AppText.caption(context)),
          const SizedBox(height: Insets.xs),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: cell(left, better == -1)),
              const SizedBox(width: Insets.lg),
              Expanded(child: cell(right, better == 1)),
            ],
          ),
        ],
      ),
    );
  }
}
