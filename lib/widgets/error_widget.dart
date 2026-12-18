import 'package:flutter/material.dart';

import '../l10n/tr.dart';
import '../themes/app_theme.dart';

/// The "Error" UI state: short explanation and one working action.
///
/// Named AppErrorWidget to avoid clashing with Flutter's own ErrorWidget.
class AppErrorWidget extends StatelessWidget {
  const AppErrorWidget({
    super.key,
    required this.message,
    this.onRetry,
    this.retryLabel = 'Retry',
    this.icon = Icons.wifi_off_rounded,
    this.title = 'Couldn’t load data',
  });

  final String message;
  final VoidCallback? onRetry;
  final String retryLabel;
  final IconData icon;
  final String title;

  @override
  Widget build(BuildContext context) {
    return _StateMessage(
      icon: icon,
      title: title,
      message: message,
      action: onRetry == null ? null : FilledButton(onPressed: onRetry, child: TrText(retryLabel)),
    );
  }
}

/// Empty state with one clear primary action.
class EmptyState extends StatelessWidget {
  const EmptyState({super.key, required this.icon, required this.title, required this.message, this.action});

  final IconData icon;
  final String title;
  final String message;
  final Widget? action;

  @override
  Widget build(BuildContext context) => _StateMessage(icon: icon, title: title, message: message, action: action);
}

class _StateMessage extends StatelessWidget {
  const _StateMessage({required this.icon, required this.title, required this.message, this.action});

  final IconData icon;
  final String title;
  final String message;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(Insets.x3),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 360),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 32, color: context.tokens.textSecondary),
              const SizedBox(height: Insets.lg),
              TrText(title, style: context.text.titleMedium, textAlign: TextAlign.center),
              const SizedBox(height: Insets.sm),
              TrText(
                message,
                textAlign: TextAlign.center,
                style: context.text.bodyMedium?.copyWith(color: context.tokens.textSecondary),
              ),
              if (action != null) ...[const SizedBox(height: Insets.xxl), action!],
            ],
          ),
        ),
      ),
    );
  }
}
