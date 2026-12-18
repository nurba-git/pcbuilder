import 'package:flutter/material.dart';

import '../l10n/tr.dart';
import '../models/compatibility_result.dart';
import '../models/product.dart';
import '../themes/app_theme.dart';
import '../utils/formatters.dart';
import 'compatibility_badge.dart';
import 'product_image.dart';

/// One slot of a build: selected part (thumbnail, category, model, price,
/// actions) or an empty slot with "Add". Compatibility problems that belong
/// to this slot are shown right under it.
class ComponentCard extends StatelessWidget {
  const ComponentCard({
    super.key,
    required this.category,
    required this.product,
    this.issues = const [],
    this.optional = false,
    this.onAdd,
    this.onReplace,
    this.onRemove,
    this.onTap,
    this.note,
  });

  final ComponentCategory category;
  final Product? product;
  final List<CompatibilityResult> issues;

  /// GPU with integrated graphics / cooler with a boxed one.
  final bool optional;
  final VoidCallback? onAdd;
  final VoidCallback? onReplace;
  final VoidCallback? onRemove;
  final VoidCallback? onTap;

  /// Optional extra line (e.g. Smart Builder's reason for the part).
  final String? note;

  @override
  Widget build(BuildContext context) {
    final p = product;
    final secondary = context.tokens.textSecondary;

    final row = p == null
        ? InkWell(
            onTap: onAdd,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: Insets.lg, vertical: Insets.md),
              child: Row(
                children: [
                  Container(
                    width: 52,
                    height: 52,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(Radii.sm),
                      border: Border.all(color: context.tokens.border),
                    ),
                    child: Icon(category.icon, size: 22, color: secondary),
                  ),
                  const SizedBox(width: Insets.md),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        TrText(category.label, style: context.text.labelMedium),
                        const SizedBox(height: 2),
                        TrText(
                          optional ? 'Optional' : 'Not selected',
                          style: context.text.bodyMedium?.copyWith(color: secondary),
                        ),
                      ],
                    ),
                  ),
                  if (onAdd != null)
                    TextButton.icon(
                      onPressed: onAdd,
                      icon: const Icon(Icons.add_rounded, size: 18),
                      label: const TrText('Add'),
                    ),
                ],
              ),
            ),
          )
        : InkWell(
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(Insets.lg, Insets.md, Insets.xs, Insets.md),
              child: Row(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(Radii.sm),
                    child: SizedBox(
                      width: 52,
                      height: 52,
                      child: ProductImage(url: p.imageUrl, category: p.category, iconSize: 22, padding: 4),
                    ),
                  ),
                  const SizedBox(width: Insets.md),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        TrText(category.label, style: context.text.labelMedium),
                        const SizedBox(height: 2),
                        TrText(p.name, maxLines: 2, overflow: TextOverflow.ellipsis, style: context.text.titleSmall),
                        const SizedBox(height: 2),
                        TrText(Formatters.kzt(p.price), style: AppText.spec(context, color: context.colors.onSurface)),
                      ],
                    ),
                  ),
                  if (onReplace != null || onRemove != null)
                    PopupMenuButton<String>(
                      tooltip: tr('Actions'),
                      icon: Icon(Icons.more_vert_rounded, color: secondary),
                      onSelected: (v) => v == 'replace' ? onReplace?.call() : onRemove?.call(),
                      itemBuilder: (_) => [
                        if (onReplace != null)
                          const PopupMenuItem(
                            value: 'replace',
                            child: ListTile(leading: Icon(Icons.swap_horiz_rounded), title: TrText('Replace')),
                          ),
                        if (onRemove != null)
                          const PopupMenuItem(
                            value: 'remove',
                            child: ListTile(leading: Icon(Icons.close_rounded), title: TrText('Remove')),
                          ),
                      ],
                    ),
                ],
              ),
            ),
          );

    if (issues.isEmpty && note == null) return row;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        row,
        Padding(
          padding: const EdgeInsets.fromLTRB(Insets.lg + 52 + Insets.md, 0, Insets.lg, Insets.sm),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (note != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: Insets.xs),
                  child: TrText(note!, style: context.text.bodySmall),
                ),
              for (final r in issues) CompatibilityTile(result: r, dense: true),
            ],
          ),
        ),
      ],
    );
  }
}
