import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../models/compatibility_result.dart';
import '../models/product.dart';
import '../models/user_preferences.dart';
import '../providers/build_provider.dart';
import '../providers/favorites_provider.dart';
import '../providers/product_provider.dart';
import '../routes/app_router.dart';
import '../themes/app_theme.dart';
import '../utils/formatters.dart';
import '../widgets/budget_progress_bar.dart';
import '../widgets/build_summary.dart';
import '../widgets/loading_widget.dart';
import '../widgets/product_card.dart';
import '../widgets/ui.dart';

/// Screen 1 — Home: a functional dashboard. The current build is the first
/// thing the user sees, then quick actions, categories, recommendations.
class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final products = context.watch<ProductProvider>();

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: RefreshIndicator(
          // Pull-to-Refresh reloads the catalog from the REST API.
          onRefresh: () => context.read<ProductProvider>().loadProducts(),
          child: CustomScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            slivers: [
              const SliverToBoxAdapter(child: _TopBar()),
              if (products.isFromCache && products.errorMessage != null)
                SliverToBoxAdapter(
                  child: OfflineBanner(
                    cacheTime: products.cacheTime,
                    onRetry: () => context.read<ProductProvider>().loadProducts(),
                  ),
                ),
              const SliverPadding(
                padding: EdgeInsets.fromLTRB(Insets.screen, Insets.sm, Insets.screen, 0),
                sliver: SliverToBoxAdapter(child: _CurrentBuildPanel()),
              ),
              const SliverToBoxAdapter(child: SectionHeader('Quick actions')),
              const SliverPadding(
                padding: EdgeInsets.symmetric(horizontal: Insets.screen),
                sliver: _QuickActions(),
              ),
              SliverToBoxAdapter(
                child: SectionHeader('Categories', action: 'All parts', onAction: () => context.go(AppRoutes.catalog)),
              ),
              SliverToBoxAdapter(child: _Categories(provider: products)),
              const SliverToBoxAdapter(child: SectionHeader('Recommended builds')),
              const SliverPadding(
                padding: EdgeInsets.symmetric(horizontal: Insets.screen),
                sliver: SliverToBoxAdapter(child: _Recommended()),
              ),
              SliverToBoxAdapter(
                child: SectionHeader(
                  'Featured components',
                  action: 'See all',
                  onAction: () => context.go(AppRoutes.catalog),
                ),
              ),
              SliverToBoxAdapter(child: _Featured(provider: products)),
              const SliverToBoxAdapter(child: SizedBox(height: Insets.x3)),
            ],
          ),
        ),
      ),
    );
  }
}

class _TopBar extends StatelessWidget {
  const _TopBar();

  @override
  Widget build(BuildContext context) {
    final favorites = context.watch<FavoritesProvider>().count;
    return Padding(
      padding: const EdgeInsets.fromLTRB(Insets.screen, Insets.sm, Insets.sm, Insets.sm),
      child: Row(
        children: [
          Icon(Icons.memory_rounded, size: 22, color: context.colors.primary),
          const SizedBox(width: Insets.sm),
          Expanded(
            child: Text(
              'PCBuilder',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: context.text.titleMedium?.copyWith(letterSpacing: -0.3),
            ),
          ),
          IconButton(
            tooltip: 'Search components',
            icon: const Icon(Icons.search_rounded),
            onPressed: () => context.go(AppRoutes.catalog),
          ),
          IconButton(
            tooltip: 'Favorites',
            icon: Badge(
              isLabelVisible: favorites > 0,
              backgroundColor: context.colors.primary,
              label: Text('$favorites'),
              child: const Icon(Icons.favorite_border_rounded),
            ),
            onPressed: () => context.push(AppRoutes.favorites),
          ),
          IconButton(
            tooltip: 'Settings',
            icon: const Icon(Icons.settings_outlined),
            onPressed: () => context.push(AppRoutes.settings),
          ),
        ],
      ),
    );
  }
}

class _CurrentBuildPanel extends StatelessWidget {
  const _CurrentBuildPanel();

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<BuildProvider>();
    final build = provider.build;

    if (build.isEmpty) {
      return Panel(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Start a new build', style: context.text.titleMedium),
            const SizedBox(height: Insets.xs),
            Text(
              'Pick parts from the catalog, or let Smart Builder choose a compatible set for your budget.',
              style: context.text.bodyMedium?.copyWith(color: context.tokens.textSecondary),
            ),
            const SizedBox(height: Insets.lg),
            Row(
              children: [
                Expanded(
                  child: FilledButton(
                    onPressed: () => context.go(AppRoutes.catalog),
                    child: const Text('Start building'),
                  ),
                ),
                const SizedBox(width: Insets.sm),
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => context.push(AppRoutes.smartBuilder),
                    child: const Text('Smart Builder'),
                  ),
                ),
              ],
            ),
          ],
        ),
      );
    }

    final status = provider.overallStatus;
    final problems = provider.problems.length;
    return Panel(
      onTap: () => context.go(AppRoutes.myBuild),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(child: Text('Current build', style: AppText.caption(context))),
              StatusLabel(
                status: status,
                label: status == CompatibilityStatus.compatible
                    ? 'Compatible'
                    : '$problems ${problems == 1 ? 'issue' : 'issues'}',
              ),
            ],
          ),
          const SizedBox(height: Insets.xs),
          Text(build.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: context.text.titleMedium),
          const SizedBox(height: Insets.md),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(child: Text(Formatters.kzt(build.totalPrice), style: AppText.price(context, size: 22))),
              Text('${build.componentCount} of 8 components', style: AppText.spec(context)),
            ],
          ),
          if (build.budget != null) ...[
            const SizedBox(height: Insets.md),
            BudgetProgressBar(total: build.totalPrice, budget: build.budget),
          ],
          const SizedBox(height: Insets.lg),
          FilledButton(onPressed: () => context.go(AppRoutes.myBuild), child: const Text('Continue building')),
        ],
      ),
    );
  }
}

class _QuickActions extends StatelessWidget {
  const _QuickActions();

  @override
  Widget build(BuildContext context) {
    final actions = [
      (Icons.auto_fix_high_outlined, 'Smart Builder', 'Budget → full build', AppRoutes.smartBuilder),
      (Icons.sports_esports_outlined, 'Build for games', 'From game requirements', AppRoutes.gameBuilder),
      (Icons.trending_up_rounded, 'Upgrade PC', 'Best next upgrade', AppRoutes.upgradeAdvisor),
      (Icons.compare_arrows_rounded, 'Compare builds', 'Side by side', AppRoutes.compare),
    ];
    // Icon on top, label below: labels get the full tile width.
    final scale = MediaQuery.textScalerOf(context).scale(14) / 14;
    return SliverGrid(
      gridDelegate: SliverGridDelegateWithMaxCrossAxisExtent(
        maxCrossAxisExtent: 260,
        mainAxisExtent: 52 + 40 * scale,
        crossAxisSpacing: Insets.sm,
        mainAxisSpacing: Insets.sm,
      ),
      delegate: SliverChildBuilderDelegate(childCount: actions.length, (context, i) {
        final (icon, title, subtitle, route) = actions[i];
        return Card(
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: () => context.push(route),
            child: Padding(
              padding: const EdgeInsets.all(Insets.md),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(icon, size: 20, color: context.colors.onSurface),
                  const Spacer(),
                  Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: context.text.labelLarge),
                  Text(subtitle, maxLines: 1, overflow: TextOverflow.ellipsis, style: context.text.labelMedium),
                ],
              ),
            ),
          ),
        );
      }),
    );
  }
}

class _Categories extends StatelessWidget {
  const _Categories({required this.provider});

  final ProductProvider provider;

  @override
  Widget build(BuildContext context) {
    // Height grows with the system text size, so labels never overflow.
    final textHeight = MediaQuery.textScalerOf(context).scale(13) + MediaQuery.textScalerOf(context).scale(11);
    return SizedBox(
      height: 64 + textHeight * 1.45,
      child: ListView.separated(
        padding: const EdgeInsets.symmetric(horizontal: Insets.screen),
        scrollDirection: Axis.horizontal,
        itemCount: ComponentCategory.values.length,
        separatorBuilder: (_, _) => const SizedBox(width: Insets.sm),
        itemBuilder: (context, i) {
          final c = ComponentCategory.values[i];
          final count = provider.countFor(c);
          return InkWell(
            onTap: () => context.go(AppRoutes.catalogFor(c)),
            borderRadius: BorderRadius.circular(Radii.card),
            child: SizedBox(
              width: 76,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const SizedBox(height: Insets.xs),
                  IconTile(icon: c.icon, size: 48),
                  const SizedBox(height: Insets.sm - 2),
                  Text(
                    c.apiName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: context.text.labelLarge?.copyWith(fontSize: 13),
                  ),
                  Text(count > 0 ? '$count' : ' ', style: context.text.labelSmall),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

class _Recommended extends StatelessWidget {
  const _Recommended();

  static const _presets = [
    (BuildPurpose.gaming, 500000.0, '1080p/1440p gaming'),
    (BuildPurpose.programming, 350000.0, 'Developer workstation'),
    (BuildPurpose.office, 250000.0, 'Study and office'),
    (BuildPurpose.video, 750000.0, 'Video editing'),
  ];

  @override
  Widget build(BuildContext context) {
    return Card(
      clipBehavior: Clip.antiAlias,
      child: DividedColumn(
        indent: Insets.lg + 36 + Insets.md,
        children: [
          for (final (purpose, budget, title) in _presets)
            InkWell(
              onTap: () => context.push(
                AppRoutes.smartBuilder,
                extra: UserPreferences(budget: budget, purpose: purpose),
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: Insets.lg, vertical: Insets.md),
                child: Row(
                  children: [
                    IconTile(icon: purpose.icon, size: 36),
                    const SizedBox(width: Insets.md),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(title, style: context.text.titleSmall),
                          Text('Up to ${Formatters.kzt(budget)}', style: AppText.spec(context)),
                        ],
                      ),
                    ),
                    Icon(Icons.chevron_right_rounded, color: context.tokens.textSecondary),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _Featured extends StatelessWidget {
  const _Featured({required this.provider});

  final ProductProvider provider;

  @override
  Widget build(BuildContext context) {
    Widget row(Widget Function(int) item, int count) => SizedBox(
      height: ProductCard.height,
      child: ListView.separated(
        padding: const EdgeInsets.symmetric(horizontal: Insets.screen),
        scrollDirection: Axis.horizontal,
        itemCount: count,
        separatorBuilder: (_, _) => const SizedBox(width: Insets.md),
        itemBuilder: (context, i) => SizedBox(width: 184, child: item(i)),
      ),
    );

    switch (provider.state) {
      case LoadState.initial:
      case LoadState.loading:
        return const SizedBox(height: ProductCard.height, child: LoadingWidget());
      case LoadState.error:
        return InlineNotice(
          icon: Icons.wifi_off_rounded,
          text: provider.errorMessage ?? 'Could not load components.',
          action: 'Retry',
          onAction: () => context.read<ProductProvider>().loadProducts(),
        );
      case LoadState.success:
        final featured = provider.featured;
        return row((i) => ProductCard(product: featured[i], heroPrefix: 'home'), featured.length);
    }
  }
}
