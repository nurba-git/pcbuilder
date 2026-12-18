import 'package:flutter/material.dart';

import '../l10n/tr.dart';
import '../models/compatibility_result.dart';
import '../themes/app_theme.dart';
import 'ui.dart';

/// Overall compatibility label, e.g. "● 1 issue".
class CompatibilityBadge extends StatelessWidget {
  const CompatibilityBadge({super.key, required this.status, this.label});

  final CompatibilityStatus status;
  final String? label;

  @override
  Widget build(BuildContext context) => StatusLabel(status: status, label: label ?? status.label);
}

/// Compact, expandable explanation of one finding:
///   ● Incompatible socket                           ▾
///     The selected CPU uses AM5, but the motherboard supports AM4.
///     Suggested action: Select a motherboard with the AM5 socket.
class CompatibilityTile extends StatefulWidget {
  const CompatibilityTile({super.key, required this.result, this.initiallyExpanded = false, this.dense = false});

  final CompatibilityResult result;
  final bool initiallyExpanded;

  /// Dense = shown inside a component row.
  final bool dense;

  @override
  State<CompatibilityTile> createState() => _CompatibilityTileState();
}

class _CompatibilityTileState extends State<CompatibilityTile> {
  late bool _expanded = widget.initiallyExpanded;

  @override
  Widget build(BuildContext context) {
    final r = widget.result;
    final color = statusColor(context, r.status);
    final canExpand = r.description.isNotEmpty || r.solution != null;
    return InkWell(
      onTap: canExpand ? () => setState(() => _expanded = !_expanded) : null,
      borderRadius: BorderRadius.circular(Radii.sm),
      child: Padding(
        padding: EdgeInsets.symmetric(vertical: widget.dense ? Insets.xs + 2 : Insets.sm + 2),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(r.status.icon, size: 16, color: color),
                const SizedBox(width: Insets.sm),
                Expanded(
                  child: TrText(
                    r.title,
                    style: TextStyle(
                      fontSize: widget.dense ? 13 : 14,
                      fontWeight: FontWeight.w600,
                      color: r.status == CompatibilityStatus.compatible ? context.colors.onSurface : color,
                    ),
                  ),
                ),
                if (canExpand)
                  AnimatedRotation(
                    turns: _expanded ? 0.5 : 0,
                    duration: Motion.fast,
                    child: Icon(Icons.expand_more_rounded, size: 18, color: context.tokens.textSecondary),
                  ),
              ],
            ),
            AnimatedSize(
              duration: Motion.normal,
              curve: Motion.curve,
              alignment: Alignment.topCenter,
              child: !_expanded
                  ? const SizedBox(width: double.infinity)
                  : Padding(
                      padding: const EdgeInsets.only(left: 24, top: Insets.xs),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          TrText(r.description, style: context.text.bodySmall),
                          if (r.solution != null) ...[
                            const SizedBox(height: Insets.xs),
                            Text.rich(
                              TextSpan(
                                children: [
                                  TextSpan(
                                    text: 'Suggested action: ',
                                    style: TextStyle(fontWeight: FontWeight.w600, color: context.colors.onSurface),
                                  ),
                                  TextSpan(text: r.solution),
                                ],
                              ),
                              style: context.text.bodySmall,
                            ),
                          ],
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
