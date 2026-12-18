import 'package:flutter/material.dart';

import '../l10n/tr.dart';
import '../themes/app_theme.dart';
import '../utils/formatters.dart';
import 'ui.dart';

/// Spent vs. budget: thin bar + "Remaining" / "Over budget" line.
/// Accent while within 90%, warning above, error when exceeded.
class BudgetProgressBar extends StatelessWidget {
  const BudgetProgressBar({super.key, required this.total, required this.budget, this.onSetBudget});

  final double total;
  final double? budget;
  final VoidCallback? onSetBudget;

  @override
  Widget build(BuildContext context) {
    final b = budget;
    if (b == null || b <= 0) {
      return Row(
        children: [
          Expanded(child: TrText('No budget set', style: context.text.bodySmall)),
          if (onSetBudget != null)
            TextButton(
              onPressed: onSetBudget,
              style: TextButton.styleFrom(visualDensity: VisualDensity.compact),
              child: const TrText('Set budget'),
            ),
        ],
      );
    }
    final ratio = total / b;
    final remaining = b - total;
    final color = ratio > 1
        ? context.tokens.error
        : ratio > 0.9
        ? context.tokens.warning
        : context.colors.primary;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ThinBar(value: ratio, color: color),
        const SizedBox(height: Insets.sm),
        Row(
          children: [
            Expanded(
              child: TrText(
                remaining >= 0
                    ? tr('{0} left of {1}', [Formatters.kzt(remaining), Formatters.kzt(b)])
                    : tr('Over budget by {0}', [Formatters.kzt(-remaining)]),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppText.spec(context, color: remaining >= 0 ? null : context.tokens.error),
              ),
            ),
            if (onSetBudget != null)
              InkWell(
                onTap: onSetBudget,
                borderRadius: BorderRadius.circular(Radii.sm),
                child: Padding(
                  padding: const EdgeInsets.all(Insets.xs),
                  child: Icon(Icons.edit_outlined, size: 16, color: context.tokens.textSecondary),
                ),
              ),
          ],
        ),
      ],
    );
  }
}
