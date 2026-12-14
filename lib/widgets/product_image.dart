import 'package:flutter/material.dart';

import '../models/product.dart';
import '../themes/app_theme.dart';

/// Product image with a consistent white studio background.
///
/// * Product photos are shown whole (`BoxFit.contain`) on white, so every
///   card looks the same regardless of the original photo.
/// * Our own artwork (drawn illustrations / spec cards in `api/images/`,
///   not `photos/`) fills the frame.
/// * While loading or on error a neutral category icon is shown.
class ProductImage extends StatelessWidget {
  const ProductImage({super.key, required this.url, required this.category, this.iconSize = 36, this.padding = 12});

  final String url;
  final ComponentCategory category;
  final double iconSize;
  final double padding;

  bool get _isOwnArtwork => (url.contains('api/images/') || url.startsWith('images/')) && !url.contains('/photos/');

  @override
  Widget build(BuildContext context) {
    final placeholder = ColoredBox(
      color: context.tokens.surfaceAlt,
      child: Center(
        child: Icon(category.icon, size: iconSize, color: context.tokens.textSecondary),
      ),
    );
    if (url.isEmpty) return placeholder;

    final image = Image.network(
      url,
      fit: _isOwnArtwork ? BoxFit.cover : BoxFit.contain,
      width: double.infinity,
      height: double.infinity,
      // Web only: if the host does not allow CORS, fall back to <img>.
      webHtmlElementStrategy: WebHtmlElementStrategy.fallback,
      errorBuilder: (context, error, stack) => placeholder,
      // Category icon while loading, then a short fade-in.
      frameBuilder: (context, child, frame, sync) {
        if (sync) return child;
        return AnimatedSwitcher(duration: Motion.normal, child: frame == null ? placeholder : child);
      },
    );
    if (_isOwnArtwork) return image;
    return ColoredBox(
      color: Colors.white,
      child: Padding(padding: EdgeInsets.all(padding), child: image),
    );
  }
}
