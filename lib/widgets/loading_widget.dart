import 'package:flutter/material.dart';

import '../l10n/tr.dart';
import '../themes/app_theme.dart';

/// Centered spinner with a short message: the "Loading" UI state.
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
            TrText(message, textAlign: TextAlign.center, style: context.text.bodySmall),
          ],
        ),
      ),
    );
  }
}
