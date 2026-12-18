import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../l10n/tr.dart';
import '../models/product.dart';
import '../providers/saved_builds_provider.dart';
import '../providers/security_provider.dart';
import '../providers/service_provider.dart';
import '../routes/app_router.dart';
import '../services/compatibility_service.dart';
import '../themes/app_theme.dart';
import '../widgets/build_summary.dart';
import '../widgets/component_card.dart';
import '../widgets/error_widget.dart';
import '../widgets/ui.dart';
import 'saved_builds_screen.dart' show SavedBuildMenu, handleSavedBuildAction;

/// Read-only view of one saved build with its compatibility report.
class SavedBuildDetailsScreen extends StatelessWidget {
  const SavedBuildDetailsScreen({super.key, required this.buildId});

  final String buildId;

  @override
  Widget build(BuildContext context) {
    if (!context.watch<SecurityProvider>().isUnlocked) {
      // Never show a protected build through a direct route.
      return Scaffold(
        appBar: AppBar(),
        body: AppErrorWidget(
          icon: Icons.lock_outline_rounded,
          title: 'Locked',
          message: 'Unlock Saved builds with your PIN first.',
          retryLabel: 'Unlock',
          onRetry: () => context.go(AppRoutes.savedBuilds),
        ),
      );
    }
    final pcBuild = context.watch<SavedBuildsProvider>().findById(buildId);
    if (pcBuild == null) {
      return Scaffold(
        appBar: AppBar(),
        body: const EmptyState(
          icon: Icons.search_off_rounded,
          title: 'Build not found',
          message: 'This build was deleted.',
        ),
      );
    }
    const service = CompatibilityService();
    final results = service.check(pcBuild);
    final power = service.estimatePower(pcBuild);
    final center = context.watch<ServiceProvider>();
    final request = center.openRequestFor(pcBuild.id);

    return Scaffold(
      appBar: AppBar(
        title: TrText(pcBuild.name, overflow: TextOverflow.ellipsis),
        actions: [SavedBuildMenu(pcBuild: pcBuild, includeOpen: false)],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(Insets.screen, 0, Insets.screen, Insets.xxl),
        children: [
          BuildSummaryCard(pcBuild: pcBuild, results: results, power: power),
          if (center.isAvailable) ...[
            const SizedBox(height: Insets.md),
            Card(
              clipBehavior: Clip.antiAlias,
              child: ListTile(
                leading: const Icon(Icons.build_outlined),
                title: TrText(request == null ? 'Request assembly' : tr('Assembly request {0}', [request.displayId])),
                subtitle: TrText(request == null ? 'A technician builds this PC for you' : request.statusLabel),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: () => handleSavedBuildAction(context, 'request', pcBuild),
              ),
            ),
          ],
          const SizedBox(height: Insets.xl),
          TrText('Components', style: context.text.titleMedium),
          const SizedBox(height: Insets.sm),
          Card(
            clipBehavior: Clip.antiAlias,
            child: DividedColumn(
              children: [
                for (final category in ComponentCategory.values)
                  ComponentCard(
                    category: category,
                    product: pcBuild[category],
                    onTap: pcBuild[category] == null
                        ? null
                        : () => context.push(AppRoutes.product(pcBuild[category]!.id)),
                  ),
              ],
            ),
          ),
          const SizedBox(height: Insets.xl),
          TrText('Compatibility', style: context.text.titleMedium),
          CompatibilityList(results: results),
        ],
      ),
      bottomNavigationBar: StickyActionBar(
        child: FilledButton(
          onPressed: () => handleSavedBuildAction(context, 'edit', pcBuild),
          child: const TrText('Edit in My Build'),
        ),
      ),
    );
  }
}
