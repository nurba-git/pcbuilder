import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../l10n/tr.dart';
import '../models/compatibility_result.dart';
import '../models/product.dart';
import '../providers/build_provider.dart';
import '../providers/favorites_provider.dart';
import '../routes/app_router.dart';
import '../themes/app_theme.dart';
import '../utils/formatters.dart';
import 'product_image.dart';
import 'ui.dart';

/// Compatibility of [product] with the current build, only when relevant:
/// null when the build has nothing to compare with or everything fits.
CompatibilityResult? _relevantIssue(BuildProvider build, Product product) {
  if (build.build.isEmpty || build.contains(product)) return null;
  final problems = build.checkCandidate(product).where((r) => r.isProblem).toList()
    ..sort((a, b) => b.status.severity.compareTo(a.status.severity));
  return problems.isEmpty ? null : problems.first;
}

String _specLine(Product p) => p.keySpecs.join(' · ');

/// Grid card: photo, manufacturer, model, key specs, price, favorite, add.
class ProductCard extends StatelessWidget {
  const ProductCard({super.key, required this.product, required this.heroPrefix});

  final Product product;

  /// Makes Hero tags unique per screen (e.g. "catalog", "home").
  final String heroPrefix;

  /// Fixed height used by grids, so cards never overflow.
  static const double height = 300;

  String get heroTag => '$heroPrefix-${product.id}';

  @override
  Widget build(BuildContext context) {
    final buildProvider = context.watch<BuildProvider>();
    final inBuild = buildProvider.contains(product);
    final issue = _relevantIssue(buildProvider, product);

    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => context.push(AppRoutes.product(product.id), extra: heroTag),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(
              height: 140,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  Hero(
                    tag: heroTag,
                    child: ProductImage(url: product.imageUrl, category: product.category),
                  ),
                  Positioned(top: 2, right: 2, child: FavoriteButton(product: product, onImage: true)),
                ],
              ),
            ),
            const Divider(height: 1),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(Insets.md, Insets.md, Insets.sm, Insets.sm),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    TrText(
                      product.brand,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: context.text.labelMedium,
                    ),
                    const SizedBox(height: 2),
                    TrText(
                      product.name,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: context.text.titleSmall?.copyWith(fontSize: 14, height: 1.25),
                    ),
                    const SizedBox(height: Insets.xs),
                    TrText(
                      _specLine(product),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppText.spec(context),
                    ),
                    const Spacer(),
                    if (issue != null) ...[
                      StatusLabel(status: issue.status, label: issue.title, size: 12),
                      const SizedBox(height: Insets.xs),
                    ],
                    Row(
                      children: [
                        Expanded(
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.centerLeft,
                            child: TrText(Formatters.kzt(product.price), style: AppText.price(context, size: 16)),
                          ),
                        ),
                        AddToBuildButton(product: product, inBuild: inBuild),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Dense list row with the same information as [ProductCard].
class ProductListTile extends StatelessWidget {
  const ProductListTile({super.key, required this.product, required this.heroPrefix});

  final Product product;
  final String heroPrefix;

  String get heroTag => '$heroPrefix-${product.id}';

  @override
  Widget build(BuildContext context) {
    final buildProvider = context.watch<BuildProvider>();
    final inBuild = buildProvider.contains(product);
    final issue = _relevantIssue(buildProvider, product);

    return InkWell(
      onTap: () => context.push(AppRoutes.product(product.id), extra: heroTag),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: Insets.screen, vertical: Insets.md),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(Radii.sm),
              child: SizedBox(
                width: 84,
                height: 84,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    border: Border.all(color: context.tokens.border),
                    borderRadius: BorderRadius.circular(Radii.sm),
                  ),
                  child: Hero(
                    tag: heroTag,
                    child: ProductImage(url: product.imageUrl, category: product.category, iconSize: 28),
                  ),
                ),
              ),
            ),
            const SizedBox(width: Insets.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  TrText(product.brand, maxLines: 1, overflow: TextOverflow.ellipsis, style: context.text.labelMedium),
                  const SizedBox(height: 2),
                  TrText(product.name, maxLines: 2, overflow: TextOverflow.ellipsis, style: context.text.titleSmall),
                  const SizedBox(height: Insets.xs),
                  TrText(
                    _specLine(product),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: AppText.spec(context),
                  ),
                  if (issue != null) ...[
                    const SizedBox(height: Insets.xs),
                    StatusLabel(status: issue.status, label: issue.title, size: 12),
                  ],
                  const SizedBox(height: Insets.sm),
                  TrText(Formatters.kzt(product.price), style: AppText.price(context, size: 16)),
                ],
              ),
            ),
            Column(
              children: [
                FavoriteButton(product: product),
                AddToBuildButton(product: product, inBuild: inBuild),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Heart toggle with a short scale animation.
class FavoriteButton extends StatelessWidget {
  const FavoriteButton({super.key, required this.product, this.onImage = false});

  final Product product;

  /// On the white photo area: always use a dark icon for contrast.
  final bool onImage;

  @override
  Widget build(BuildContext context) {
    final isFavorite = context.watch<FavoritesProvider>().isFavorite(product.id);
    final idle = onImage ? const Color(0xFF667085) : context.tokens.textSecondary;
    return IconButton(
      tooltip: tr(isFavorite ? 'Remove from favorites' : 'Add to favorites'),
      visualDensity: VisualDensity.compact,
      onPressed: () => context.read<FavoritesProvider>().toggle(product),
      icon: AnimatedSwitcher(
        duration: Motion.fast,
        transitionBuilder: (child, a) => ScaleTransition(scale: a, child: child),
        child: Icon(
          isFavorite ? Icons.favorite_rounded : Icons.favorite_border_rounded,
          key: ValueKey(isFavorite),
          size: 20,
          color: isFavorite ? context.tokens.error : idle,
        ),
      ),
    );
  }
}

/// Square "+" button; shows a check when the part is already in the build.
class AddToBuildButton extends StatelessWidget {
  const AddToBuildButton({super.key, required this.product, required this.inBuild});

  final Product product;
  final bool inBuild;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 40,
      height: 40,
      child: inBuild
          ? IconButton.outlined(
              tooltip: tr('In your build — tap to remove'),
              style: IconButton.styleFrom(side: BorderSide(color: context.tokens.border)),
              onPressed: () => context.read<BuildProvider>().removeComponent(product.category),
              icon: Icon(Icons.check_rounded, size: 20, color: context.colors.primary),
            )
          : IconButton.filled(
              tooltip: tr('Add to Build'),
              onPressed: () => addToBuildWithFeedback(context, product),
              icon: const Icon(Icons.add_rounded, size: 20),
            ),
    );
  }
}

/// Adds a product to the current build and confirms with a SnackBar that
/// mentions a replaced part and any new compatibility problem.
void addToBuildWithFeedback(BuildContext context, Product product) {
  final buildProvider = context.read<BuildProvider>();
  final replaced = buildProvider.addComponent(product);
  final problems = buildProvider.checkCandidate(product).where((r) => r.isProblem).toList();

  final message = StringBuffer(
    replaced != null ? tr('Replaced {0}', [replaced.name]) : tr('Added to build: {0}', [product.name]),
  );
  if (problems.isNotEmpty) message.write(' · ${problems.first.title}');

  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        persist: false,
        duration: const Duration(seconds: 3),
        content: TrText(message.toString()),
        action: SnackBarAction(label: 'View', onPressed: () => context.go(AppRoutes.myBuild)),
      ),
    );
}
