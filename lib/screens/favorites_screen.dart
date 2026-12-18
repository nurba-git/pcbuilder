import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../l10n/tr.dart';
import '../providers/favorites_provider.dart';
import '../routes/app_router.dart';
import '../themes/app_theme.dart';
import '../widgets/error_widget.dart';
import '../widgets/product_card.dart';

/// Screen 7 — Favorites. Reuses the catalog's list rows for consistency.
class FavoritesScreen extends StatelessWidget {
  const FavoritesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final favorites = context.watch<FavoritesProvider>();
    final items = favorites.items;

    return Scaffold(
      appBar: AppBar(
        title: const TrText('Favorites'),
        actions: [
          if (items.isNotEmpty)
            TextButton(
              onPressed: () async {
                final ok = await showDialog<bool>(
                  context: context,
                  builder: (context) => AlertDialog(
                    title: const TrText('Remove all favorites?'),
                    actions: [
                      TextButton(onPressed: () => Navigator.pop(context, false), child: const TrText('Cancel')),
                      FilledButton(onPressed: () => Navigator.pop(context, true), child: const TrText('Remove all')),
                    ],
                  ),
                );
                if (ok == true && context.mounted) context.read<FavoritesProvider>().clear();
              },
              child: const TrText('Clear'),
            ),
          const SizedBox(width: Insets.xs),
        ],
      ),
      body: items.isEmpty
          ? EmptyState(
              icon: Icons.favorite_border_rounded,
              title: 'No favorites yet',
              message: 'Tap the heart on any component to keep it here.',
              action: FilledButton(
                onPressed: () => context.go(AppRoutes.catalog),
                child: const TrText('Browse catalog'),
              ),
            )
          : ListView.separated(
              padding: const EdgeInsets.only(bottom: Insets.xxl),
              itemCount: items.length,
              separatorBuilder: (_, _) => const Divider(height: 1, indent: Insets.screen),
              itemBuilder: (context, i) => Dismissible(
                key: ValueKey(items[i].id),
                direction: DismissDirection.endToStart,
                background: Container(
                  alignment: Alignment.centerRight,
                  padding: const EdgeInsets.only(right: Insets.xxl),
                  color: context.tokens.error,
                  child: const Icon(Icons.delete_outline_rounded, color: Colors.white),
                ),
                onDismissed: (_) {
                  final product = items[i];
                  final provider = context.read<FavoritesProvider>()..remove(product.id);
                  ScaffoldMessenger.of(context)
                    ..hideCurrentSnackBar()
                    ..showSnackBar(
                      SnackBar(
                        persist: false,
                        content: TrText(tr('Removed {0}', [product.name])),
                        action: SnackBarAction(label: 'Undo', onPressed: () => provider.toggle(product)),
                      ),
                    );
                },
                child: ProductListTile(product: items[i], heroPrefix: 'fav'),
              ),
            ),
    );
  }
}
