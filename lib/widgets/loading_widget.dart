import 'package:flutter/material.dart';

import '../themes/app_theme.dart';
import 'product_card.dart';
import 'ui.dart';

/// Centered spinner with a short message (used for quick operations).
class LoadingWidget extends StatelessWidget {
  const LoadingWidget({super.key, this.message = 'Loading components…'});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(Insets.xxl),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(width: 24, height: 24, child: CircularProgressIndicator(strokeWidth: 2.5)),
            const SizedBox(height: Insets.lg),
            Text(message, textAlign: TextAlign.center, style: context.text.bodySmall),
          ],
        ),
      ),
    );
  }
}

/// Skeleton of one product card (catalog/home while the API loads).
class ProductCardSkeleton extends StatelessWidget {
  const ProductCardSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    return const SizedBox(
      height: ProductCard.height,
      child: Card(
        clipBehavior: Clip.antiAlias,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SkeletonBox(height: 140, radius: 0),
            Padding(
              padding: EdgeInsets.all(Insets.md),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SkeletonBox(width: 60, height: 10),
                  SizedBox(height: Insets.sm),
                  SkeletonBox(height: 14),
                  SizedBox(height: Insets.xs),
                  SkeletonBox(width: 110, height: 14),
                  SizedBox(height: Insets.md),
                  SkeletonBox(width: 130, height: 10),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Grid of skeleton cards.
class ProductGridSkeleton extends StatelessWidget {
  const ProductGridSkeleton({super.key, this.count = 6});

  final int count;

  @override
  Widget build(BuildContext context) {
    return GridView.builder(
      padding: const EdgeInsets.all(Insets.screen),
      physics: const NeverScrollableScrollPhysics(),
      gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
        maxCrossAxisExtent: 220,
        mainAxisExtent: ProductCard.height,
        crossAxisSpacing: Insets.md,
        mainAxisSpacing: Insets.md,
      ),
      itemCount: count,
      itemBuilder: (_, _) => const ProductCardSkeleton(),
    );
  }
}
