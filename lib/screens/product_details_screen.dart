import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../l10n/tr.dart';
import '../models/compatibility_result.dart';
import '../models/product.dart';
import '../providers/build_provider.dart';
import '../providers/favorites_provider.dart';
import '../providers/product_provider.dart';
import '../routes/app_router.dart';
import '../themes/app_theme.dart';
import '../utils/formatters.dart';
import '../widgets/build_summary.dart';
import '../widgets/error_widget.dart';
import '../widgets/loading_widget.dart';
import '../widgets/product_card.dart';
import '../widgets/product_image.dart';
import '../widgets/ui.dart';

/// Screen 3 — Component details. Also the target of deep links
/// (`narxoz://store/product/<id>`).
class ProductDetailsScreen extends StatelessWidget {
  const ProductDetailsScreen({super.key, required this.productId, this.heroTag});

  final String productId;

  /// Hero tag of the card that was tapped (null for deep links).
  final String? heroTag;

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<ProductProvider>();
    // Fall back to favorites / current build so details work offline too.
    final product =
        provider.findById(productId) ??
        _findIn(context.watch<FavoritesProvider>().items) ??
        _findIn(context.watch<BuildProvider>().build.components.values);

    if (product == null) {
      final stillLoading = provider.state == LoadState.loading || provider.state == LoadState.initial;
      return Scaffold(
        appBar: AppBar(leading: const _BackButton()),
        body: stillLoading
            ? const LoadingWidget(message: 'Opening component…')
            : provider.state == LoadState.error
            ? AppErrorWidget(
                message: provider.errorMessage ?? 'Could not load the catalog.',
                onRetry: provider.loadProducts,
              )
            : AppErrorWidget(
                icon: Icons.search_off_rounded,
                title: 'Component not found',
                message: tr('There is no component with ID “{0}”. The link may be outdated.', [productId]),
                retryLabel: 'Open catalog',
                onRetry: () => context.go(AppRoutes.catalog),
              ),
      );
    }
    return _DetailsView(product: product, heroTag: heroTag ?? 'details-${product.id}');
  }

  Product? _findIn(Iterable<Product> items) {
    for (final p in items) {
      if (p.id == productId) return p;
    }
    return null;
  }
}

/// Back arrow, or Home when opened from a deep link (nothing to pop).
class _BackButton extends StatelessWidget {
  const _BackButton();

  @override
  Widget build(BuildContext context) {
    return context.canPop()
        ? IconButton(tooltip: tr('Back'), icon: const Icon(Icons.arrow_back_rounded), onPressed: () => context.pop())
        : IconButton(
            tooltip: tr('Home'),
            icon: const Icon(Icons.home_outlined),
            onPressed: () => context.go(AppRoutes.home),
          );
  }
}

class _DetailsView extends StatelessWidget {
  const _DetailsView({required this.product, required this.heroTag});

  final Product product;
  final String heroTag;

  @override
  Widget build(BuildContext context) {
    final buildProvider = context.watch<BuildProvider>();
    final inBuild = buildProvider.contains(product);
    final current = buildProvider.componentFor(product.category);
    final compatibility = buildProvider.checkCandidate(product);
    final wide = MediaQuery.sizeOf(context).width >= 720;

    final info = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TrText(product.brand, style: context.text.labelMedium?.copyWith(fontSize: 13)),
        const SizedBox(height: Insets.xs),
        TrText(product.name, style: context.text.titleLarge),
        const SizedBox(height: Insets.sm),
        TrText(product.keySpecs.join(' · '), style: AppText.spec(context)),
        const SizedBox(height: Insets.xxl),
        _Section(
          title: 'Compatibility with your build',
          trailing: compatibility.isEmpty
              ? null
              : StatusLabel(
                  status: CompatibilityResult.overall(compatibility),
                  label: CompatibilityResult.overall(compatibility).label,
                ),
          child: compatibility.isEmpty
              ? TrText(
                  buildProvider.build.isEmpty
                      ? 'Your build is empty — this would be its first part.'
                      : 'Nothing in your build to check against this part yet.',
                  style: context.text.bodyMedium?.copyWith(color: context.tokens.textSecondary),
                )
              : CompatibilityList(results: compatibility),
        ),
        if (current != null && !inBuild)
          Padding(
            padding: const EdgeInsets.only(bottom: Insets.lg),
            child: TrText(
              tr('Adding it replaces {0} ({1}).', [current.name, Formatters.kzt(current.price)]),
              style: context.text.bodySmall,
            ),
          ),
        for (final (title, rows) in _specGroups(product))
          _Section(
            title: title,
            child: DividedColumn(
              children: [for (final (k, v) in rows) KeyValueRow(label: k, value: v)],
            ),
          ),
        if (product.description.isNotEmpty)
          _Section(
            title: 'About',
            child: TrText(product.description, style: context.text.bodyMedium),
          ),
        if (product.tier > 0)
          TrText(
            tr('Relative performance tier {0}/10 — PCBuilder\'s editorial estimate for ranking, not a benchmark.', [
              product.tier,
            ]),
            style: context.text.bodySmall,
          ),
        const SizedBox(height: Insets.xxl),
      ],
    );

    final gallery = _Gallery(product: product, heroTag: heroTag);

    return Scaffold(
      appBar: AppBar(
        leading: const _BackButton(),
        actions: [
          FavoriteButton(product: product),
          const SizedBox(width: Insets.xs),
        ],
      ),
      body: wide
          ? Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Padding(padding: const EdgeInsets.all(Insets.screen), child: gallery),
                ),
                Expanded(
                  child: ListView(padding: const EdgeInsets.all(Insets.screen), children: [info]),
                ),
              ],
            )
          : ListView(
              padding: EdgeInsets.zero,
              children: [
                Padding(padding: const EdgeInsets.fromLTRB(Insets.screen, 0, Insets.screen, Insets.lg), child: gallery),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: Insets.screen),
                  child: info,
                ),
              ],
            ),
      bottomNavigationBar: StickyActionBar(
        child: Row(
          children: [
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: TrText(Formatters.kzt(product.price), style: AppText.price(context, size: 20)),
                  ),
                  if (product.isDemoPrice) TrText('Demo price', style: context.text.labelSmall),
                ],
              ),
            ),
            const SizedBox(width: Insets.md),
            inBuild
                ? OutlinedButton.icon(
                    onPressed: () => context.read<BuildProvider>().removeComponent(product.category),
                    icon: const Icon(Icons.check_rounded, size: 18),
                    label: const TrText('In build'),
                  )
                : FilledButton.icon(
                    onPressed: () => addToBuildWithFeedback(context, product),
                    icon: Icon(current == null ? Icons.add_rounded : Icons.swap_horiz_rounded, size: 18),
                    label: TrText(current == null ? 'Add to Build' : 'Replace'),
                  ),
          ],
        ),
      ),
    );
  }
}

/// Specifications grouped into readable sections per category.
List<(String, List<(String, String)>)> _specGroups(Product p) {
  const groups = <ComponentCategory, List<(String, List<String>)>>{
    ComponentCategory.cpu: [
      ('Platform', ['socket', 'memoryType', 'supportedChipsets', 'biosUpdateChipsets']),
      ('Cores and clocks', ['cores', 'threads', 'baseClock', 'boostClock']),
      ('Power and cooling', ['tdp', 'maxPower', 'includesCooler']),
      ('Graphics', ['integratedGraphics']),
    ],
    ComponentCategory.gpu: [
      ('Graphics', ['chipBrand', 'chipset', 'vram']),
      ('Size', ['length']),
      ('Power', ['tdp', 'recommendedPsu', 'powerConnectors']),
    ],
    ComponentCategory.motherboard: [
      ('Platform', ['socket', 'chipset', 'formFactor']),
      ('Memory', ['memoryType', 'memorySlots', 'maxMemory']),
      ('Storage', ['m2Slots', 'sataPorts']),
    ],
    ComponentCategory.ram: [
      ('Memory', ['memoryType', 'capacity', 'modules', 'speed', 'casLatency']),
    ],
    ComponentCategory.storage: [
      ('Drive', ['type', 'interface', 'formFactor', 'capacity', 'readSpeed']),
    ],
    ComponentCategory.psu: [
      ('Power', ['wattage', 'efficiency', 'formFactor', 'modular']),
      ('Connectors', ['pcie8pin', 'has12vhpwr']),
    ],
    ComponentCategory.pcCase: [
      ('Fits', ['supportedFormFactors', 'maxGpuLength', 'maxCoolerHeight', 'maxRadiator']),
    ],
    ComponentCategory.cooler: [
      ('Cooler', ['type', 'supportedSockets', 'height', 'radiatorSize', 'tdpRating']),
    ],
  };
  const labels = {
    'biosUpdateChipsets': 'BIOS update may be needed on',
    'supportedChipsets': 'Supported chipsets',
    'memoryType': 'Memory',
    'includesCooler': 'Cooler in box',
    'integratedGraphics': 'Integrated graphics',
    'maxPower': 'Max power',
    'chipBrand': 'GPU maker',
    'recommendedPsu': 'Recommended PSU',
    'pcie8pin': '8-pin PCIe cables',
    'has12vhpwr': 'Native 12V-2x6 (16-pin)',
    'uses12vhpwr': '16-pin connector',
    'm2Slots': 'M.2 slots',
    'sataPorts': 'SATA ports',
    'casLatency': 'CAS latency',
    'readSpeed': 'Read speed',
    'supportedFormFactors': 'Motherboards',
    'maxGpuLength': 'Max GPU length',
    'maxCoolerHeight': 'Max cooler height',
    'maxRadiator': 'Max radiator',
    'tdpRating': 'Cooling capacity',
    'radiatorSize': 'Radiator',
  };

  final used = <String>{'tier'};
  final result = <(String, List<(String, String)>)>[];
  String? value(String key) {
    final v = p.specifications[key];
    if (v == null || (v is List && v.isEmpty)) return null;
    return Formatters.specValue(key, v);
  }

  for (final (title, keys) in groups[p.category] ?? const <(String, List<String>)>[]) {
    final rows = <(String, String)>[];
    for (final k in keys) {
      used.add(k);
      final v = value(k);
      if (v != null) rows.add((labels[k] ?? Formatters.specLabel(k), v));
    }
    if (rows.isNotEmpty) result.add((title, rows));
  }
  final other = [
    for (final e in p.specifications.entries)
      if (!used.contains(e.key) && value(e.key) != null) (labels[e.key] ?? Formatters.specLabel(e.key), value(e.key)!),
  ];
  if (other.isNotEmpty) result.add(('Other', other));
  return result;
}

class _Section extends StatelessWidget {
  const _Section({required this.title, required this.child, this.trailing});

  final String title;
  final Widget child;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: Insets.xxl),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(child: TrText(title, style: context.text.titleMedium)),
              if (trailing != null) Flexible(child: trailing!),
            ],
          ),
          const SizedBox(height: Insets.xs),
          child,
        ],
      ),
    );
  }
}

/// Image carousel: photo first (with the Hero), then the spec card.
class _Gallery extends StatefulWidget {
  const _Gallery({required this.product, required this.heroTag});

  final Product product;
  final String heroTag;

  @override
  State<_Gallery> createState() => _GalleryState();
}

class _GalleryState extends State<_Gallery> {
  final _controller = PageController();
  int _page = 0;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final images = widget.product.allImages;
    return Column(
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(Radii.card),
          child: DecoratedBox(
            decoration: BoxDecoration(
              border: Border.all(color: context.tokens.border),
              borderRadius: BorderRadius.circular(Radii.card),
            ),
            child: AspectRatio(
              aspectRatio: 4 / 3,
              child: images.isEmpty
                  ? Hero(
                      tag: widget.heroTag,
                      child: ProductImage(url: '', category: widget.product.category, iconSize: 64),
                    )
                  : PageView.builder(
                      controller: _controller,
                      itemCount: images.length,
                      onPageChanged: (i) => setState(() => _page = i),
                      itemBuilder: (context, i) {
                        final image = ProductImage(
                          url: images[i],
                          category: widget.product.category,
                          iconSize: 64,
                          padding: 24,
                        );
                        return i == 0 ? Hero(tag: widget.heroTag, child: image) : image;
                      },
                    ),
            ),
          ),
        ),
        if (images.length > 1) ...[
          const SizedBox(height: Insets.md),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              for (var i = 0; i < images.length; i++)
                AnimatedContainer(
                  duration: Motion.normal,
                  margin: const EdgeInsets.symmetric(horizontal: 3),
                  width: i == _page ? 16 : 6,
                  height: 6,
                  decoration: BoxDecoration(
                    color: i == _page ? context.colors.onSurface : context.tokens.border,
                    borderRadius: BorderRadius.circular(3),
                  ),
                ),
            ],
          ),
        ],
      ],
    );
  }
}
