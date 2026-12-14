import 'package:flutter/material.dart';

import '../models/compatibility_result.dart';
import '../themes/app_theme.dart';

/// Small, reusable building blocks of the PCBuilder design system.

/// Status color that keeps contrast in light and dark themes.
Color statusColor(BuildContext context, CompatibilityStatus status) => switch (status) {
  CompatibilityStatus.compatible => context.tokens.success,
  CompatibilityStatus.warning => context.tokens.warning,
  CompatibilityStatus.incompatible => context.tokens.error,
};

/// Section title with an optional text action on the right.
class SectionHeader extends StatelessWidget {
  const SectionHeader(this.title, {super.key, this.action, this.onAction, this.padding});

  final String title;
  final String? action;
  final VoidCallback? onAction;
  final EdgeInsetsGeometry? padding;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: padding ?? const EdgeInsets.fromLTRB(Insets.screen, Insets.xxl, Insets.screen, Insets.sm),
      child: Row(
        children: [
          Expanded(child: Text(title, style: context.text.titleMedium)),
          if (action != null)
            TextButton(
              onPressed: onAction,
              style: TextButton.styleFrom(
                visualDensity: VisualDensity.compact,
                padding: const EdgeInsets.symmetric(horizontal: Insets.sm),
              ),
              child: Text(action!),
            ),
        ],
      ),
    );
  }
}

/// Bordered surface used for grouped content. Not for every element:
/// prefer dividers and whitespace inside it.
class Panel extends StatelessWidget {
  const Panel({super.key, required this.child, this.padding = const EdgeInsets.all(Insets.lg), this.onTap});

  final Widget child;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final content = Padding(padding: padding, child: child);
    return Card(
      clipBehavior: Clip.antiAlias,
      child: onTap == null ? content : InkWell(onTap: onTap, child: content),
    );
  }
}

/// "Label ........ value" row used for specifications and summaries.
class KeyValueRow extends StatelessWidget {
  const KeyValueRow({super.key, required this.label, required this.value, this.valueColor, this.emphasize = false});

  final String label;
  final String value;
  final Color? valueColor;
  final bool emphasize;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: Insets.sm + 2),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            flex: 5,
            child: Text(label, style: context.text.bodyMedium?.copyWith(color: context.tokens.textSecondary)),
          ),
          const SizedBox(width: Insets.md),
          Expanded(
            flex: 6,
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: AppText.spec(
                context,
                color: valueColor ?? context.colors.onSurface,
              ).copyWith(fontSize: 14, fontWeight: emphasize ? FontWeight.w600 : FontWeight.w500),
            ),
          ),
        ],
      ),
    );
  }
}

/// Rows separated by thin dividers.
class DividedColumn extends StatelessWidget {
  const DividedColumn({super.key, required this.children, this.indent = 0});

  final List<Widget> children;
  final double indent;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < children.length; i++) ...[if (i > 0) Divider(height: 1, indent: indent), children[i]],
      ],
    );
  }
}

/// Dot + text status indicator (no pill, no glow).
class StatusLabel extends StatelessWidget {
  const StatusLabel({super.key, required this.status, required this.label, this.size = 13});

  final CompatibilityStatus status;
  final String label;
  final double size;

  @override
  Widget build(BuildContext context) {
    final color = statusColor(context, status);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: Insets.sm - 2),
        Flexible(
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontSize: size, fontWeight: FontWeight.w500, color: color),
          ),
        ),
      ],
    );
  }
}

/// Caption above a value ("Total" / "1 250 000 ₸").
class Metric extends StatelessWidget {
  const Metric({super.key, required this.label, required this.value, this.valueColor, this.large = false});

  final String label;
  final String value;
  final Color? valueColor;
  final bool large;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(label, style: AppText.caption(context), maxLines: 1, overflow: TextOverflow.ellipsis),
        const SizedBox(height: 2),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(
            value,
            style: AppText.price(context, size: large ? 22 : 16).copyWith(color: valueColor),
          ),
        ),
      ],
    );
  }
}

/// Thin progress bar with an animated value (budget, scores).
class ThinBar extends StatelessWidget {
  const ThinBar({super.key, required this.value, this.color, this.height = 6});

  final double value;
  final Color? color;
  final double height;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(height),
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: value.clamp(0, 1).toDouble()),
        duration: Motion.slow,
        curve: Motion.curve,
        builder: (context, v, _) => LinearProgressIndicator(
          value: v,
          minHeight: height,
          color: color ?? context.colors.primary,
          backgroundColor: context.tokens.surfaceAlt,
        ),
      ),
    );
  }
}

/// Bottom action area that stays visible (product details, wizard steps).
class StickyActionBar extends StatelessWidget {
  const StickyActionBar({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: context.colors.surface,
        border: Border(top: BorderSide(color: context.tokens.border)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(Insets.screen, Insets.md, Insets.screen, Insets.md),
          child: child,
        ),
      ),
    );
  }
}

/// Placeholder block for skeleton loading (gently pulses).
class SkeletonBox extends StatefulWidget {
  const SkeletonBox({super.key, this.width, this.height = 14, this.radius = Radii.sm});

  final double? width;
  final double height;
  final double radius;

  @override
  State<SkeletonBox> createState() => _SkeletonBoxState();
}

class _SkeletonBoxState extends State<SkeletonBox> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 900))
    ..repeat(reverse: true);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FadeTransition(
      opacity: Tween(begin: 0.55, end: 1.0).animate(_c),
      child: Container(
        width: widget.width,
        height: widget.height,
        decoration: BoxDecoration(color: context.tokens.surfaceAlt, borderRadius: BorderRadius.circular(widget.radius)),
      ),
    );
  }
}

/// Square icon tile used for categories and quick actions.
class IconTile extends StatelessWidget {
  const IconTile({super.key, required this.icon, this.size = 40});

  final IconData icon;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(color: context.tokens.surfaceAlt, borderRadius: BorderRadius.circular(Radii.sm)),
      child: Icon(icon, size: size * 0.5, color: context.colors.onSurface),
    );
  }
}

/// Subtle one-line notice (offline cache, info).
class InlineNotice extends StatelessWidget {
  const InlineNotice({super.key, required this.icon, required this.text, this.action, this.onAction, this.color});

  final IconData icon;
  final String text;
  final String? action;
  final VoidCallback? onAction;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final c = color ?? context.tokens.textSecondary;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: Insets.screen, vertical: Insets.xs),
      child: Row(
        children: [
          Icon(icon, size: 16, color: c),
          const SizedBox(width: Insets.sm),
          Expanded(
            child: Text(text, style: TextStyle(fontSize: 13, color: c)),
          ),
          if (action != null)
            TextButton(
              onPressed: onAction,
              style: TextButton.styleFrom(visualDensity: VisualDensity.compact),
              child: Text(action!),
            ),
        ],
      ),
    );
  }
}
