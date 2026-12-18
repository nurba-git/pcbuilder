import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../l10n/tr.dart';
import '../models/compatibility_result.dart';
import '../models/pc_build.dart';
import '../models/product.dart';
import '../providers/build_provider.dart';
import '../providers/saved_builds_provider.dart';
import '../providers/security_provider.dart';
import '../providers/service_provider.dart';
import '../routes/app_router.dart';
import '../services/compatibility_service.dart';
import '../themes/app_theme.dart';
import '../utils/formatters.dart';
import '../widgets/error_widget.dart';
import '../widgets/ui.dart';
import 'my_build_screen.dart' show showNameDialog;

/// Screen 6 — Saved builds (bottom tab). Protected by the optional PIN.
class SavedBuildsScreen extends StatelessWidget {
  const SavedBuildsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    if (!context.watch<SecurityProvider>().isUnlocked) return const _PinGate();
    final builds = context.watch<SavedBuildsProvider>().builds;

    return Scaffold(
      appBar: AppBar(
        title: const TrText('Saved builds'),
        actions: [
          if (builds.length >= 2)
            TextButton.icon(
              onPressed: () => context.push(AppRoutes.compare),
              icon: const Icon(Icons.compare_arrows_rounded, size: 18),
              label: const TrText('Compare'),
            ),
          const SizedBox(width: Insets.xs),
        ],
      ),
      body: builds.isEmpty
          ? EmptyState(
              icon: Icons.bookmark_border_rounded,
              title: 'No saved builds',
              message:
                  'Save a configuration from My Build or Smart Builder. Saved builds stay after restarting the app.',
              action: FilledButton(
                onPressed: () => context.go(AppRoutes.myBuild),
                child: const TrText('Go to My Build'),
              ),
            )
          : ListView.separated(
              padding: const EdgeInsets.only(bottom: Insets.xxl),
              itemCount: builds.length,
              separatorBuilder: (_, _) => const Divider(height: 1, indent: Insets.screen),
              itemBuilder: (context, i) => _SavedBuildRow(pcBuild: builds[i]),
            ),
    );
  }
}

class _SavedBuildRow extends StatelessWidget {
  const _SavedBuildRow({required this.pcBuild});

  final PcBuild pcBuild;

  @override
  Widget build(BuildContext context) {
    final status = CompatibilityResult.overall(const CompatibilityService().check(pcBuild));
    final key = [
      pcBuild[ComponentCategory.cpu]?.name,
      pcBuild[ComponentCategory.gpu]?.name,
    ].whereType<String>().join(' · ');

    return InkWell(
      onTap: () => context.push(AppRoutes.savedBuild(pcBuild.id)),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(Insets.screen, Insets.md, Insets.xs, Insets.md),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  TrText(pcBuild.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: context.text.titleSmall),
                  const SizedBox(height: 2),
                  TrText(
                    key.isEmpty ? tr('{0} of 8 parts', [pcBuild.componentCount]) : key,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: context.text.bodySmall,
                  ),
                  const SizedBox(height: Insets.sm),
                  Row(
                    children: [
                      TrText(Formatters.kzt(pcBuild.totalPrice), style: AppText.price(context, size: 15)),
                      const SizedBox(width: Insets.md),
                      Flexible(
                        child: StatusLabel(status: status, label: status.label, size: 12),
                      ),
                    ],
                  ),
                  const SizedBox(height: 2),
                  TrText(tr('Edited {0}', [Formatters.dateTime(pcBuild.updatedAt)]), style: context.text.labelSmall),
                ],
              ),
            ),
            SavedBuildMenu(pcBuild: pcBuild),
          ],
        ),
      ),
    );
  }
}

/// Contextual actions for a saved build.
class SavedBuildMenu extends StatelessWidget {
  const SavedBuildMenu({super.key, required this.pcBuild, this.includeOpen = true});

  final PcBuild pcBuild;
  final bool includeOpen;

  @override
  Widget build(BuildContext context) {
    return PopupMenuButton<String>(
      tooltip: tr('Actions'),
      icon: Icon(Icons.more_vert_rounded, color: context.tokens.textSecondary),
      onSelected: (value) => handleSavedBuildAction(context, value, pcBuild),
      itemBuilder: (_) => [
        if (includeOpen) const PopupMenuItem(value: 'open', child: TrText('Open')),
        const PopupMenuItem(value: 'edit', child: TrText('Edit in My Build')),
        const PopupMenuItem(value: 'rename', child: TrText('Rename')),
        const PopupMenuItem(value: 'duplicate', child: TrText('Duplicate')),
        const PopupMenuItem(value: 'compare', child: TrText('Compare with…')),
        const PopupMenuItem(value: 'share', child: TrText('Copy as text')),
        if (context.read<ServiceProvider>().isAvailable)
          const PopupMenuItem(value: 'request', child: TrText('Request assembly')),
        const PopupMenuItem(value: 'delete', child: TrText('Delete')),
      ],
    );
  }
}

/// Plain-text summary used by "Copy as text".
String buildAsText(PcBuild b) {
  final lines = [
    tr('PCBuilder — {0}', [b.name]),
    for (final c in ComponentCategory.values)
      if (b[c] != null) '${c.label}: ${b[c]!.name} — ${Formatters.kzt(b[c]!.price)}',
    tr('Total: {0} (demo prices)', [Formatters.kzt(b.totalPrice)]),
  ];
  return lines.join('\n');
}

/// Shared handler for saved-build actions.
Future<void> handleSavedBuildAction(BuildContext context, String action, PcBuild pcBuild) async {
  final saved = context.read<SavedBuildsProvider>();
  final messenger = ScaffoldMessenger.of(context);
  switch (action) {
    case 'open':
      context.push(AppRoutes.savedBuild(pcBuild.id));
    case 'edit':
      // Same id → "Save build" on My Build updates this saved build.
      context.read<BuildProvider>().loadBuild(pcBuild);
      context.go(AppRoutes.myBuild);
      messenger.showSnackBar(SnackBar(content: TrText(tr('Editing “{0}”', [pcBuild.name]))));
    case 'rename':
      final name = await showNameDialog(context, title: 'Rename build', initial: pcBuild.name);
      if (name != null) saved.rename(pcBuild.id, name);
    case 'duplicate':
      final copy = saved.duplicate(pcBuild.id);
      if (copy != null) messenger.showSnackBar(SnackBar(content: TrText(tr('Created “{0}”', [copy.name]))));
    case 'compare':
      context.push(AppRoutes.compareBuilds(pcBuild.id));
    case 'share':
      await Clipboard.setData(ClipboardData(text: buildAsText(pcBuild)));
      messenger.showSnackBar(const SnackBar(content: TrText('Build copied as text')));
    case 'request':
      // A build that was already sent opens its request instead.
      final open = context.read<ServiceProvider>().openRequestFor(pcBuild.id);
      context.push(open == null ? AppRoutes.requestAssembly(pcBuild.id) : AppRoutes.serviceRequest(open.id));
    case 'delete':
      saved.delete(pcBuild.id);
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            persist: false,
            content: TrText(tr('Deleted “{0}”', [pcBuild.name])),
            action: SnackBarAction(label: 'Undo', onPressed: () => saved.restore(pcBuild)),
          ),
        );
  }
}

/// PIN entry shown when the private profile PIN is enabled.
class _PinGate extends StatefulWidget {
  const _PinGate();

  @override
  State<_PinGate> createState() => _PinGateState();
}

class _PinGateState extends State<_PinGate> {
  final _controller = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final ok = await context.read<SecurityProvider>().unlock(_controller.text);
    if (!mounted) return;
    if (!ok) {
      setState(() => _error = 'Wrong PIN');
      _controller.clear();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const TrText('Saved builds')),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(Insets.x3),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 320),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.lock_outline_rounded, size: 32, color: context.tokens.textSecondary),
                const SizedBox(height: Insets.lg),
                TrText('Private profile', style: context.text.titleMedium),
                const SizedBox(height: Insets.xs),
                TrText(
                  'Enter your 4-digit PIN to view saved builds.',
                  textAlign: TextAlign.center,
                  style: context.text.bodySmall,
                ),
                const SizedBox(height: Insets.xl),
                TextField(
                  controller: _controller,
                  autofocus: true,
                  obscureText: true,
                  maxLength: 4,
                  textAlign: TextAlign.center,
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  style: AppText.price(context, size: 22).copyWith(letterSpacing: 12),
                  decoration: InputDecoration(errorText: _error, counterText: ''),
                  onChanged: (v) {
                    if (v.length == 4) _submit();
                  },
                ),
                const SizedBox(height: Insets.md),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(onPressed: _submit, child: const TrText('Unlock')),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
