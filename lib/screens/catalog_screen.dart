import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../l10n/tr.dart';
import '../models/product.dart';
import '../providers/product_provider.dart';
import '../routes/app_router.dart';
import '../themes/app_theme.dart';
import '../utils/constants.dart';
import '../utils/formatters.dart';
import '../widgets/build_summary.dart';
import '../widgets/error_widget.dart';
import '../widgets/loading_widget.dart';
import '../widgets/product_card.dart';

/// Screen 2 — Components Catalog: debounced search, category tabs, sorting,
/// brand/price filters, grid or list view.
class CatalogScreen extends StatefulWidget {
  const CatalogScreen({super.key, this.initialCategory, this.initialQuery});

  final ComponentCategory? initialCategory;
  final String? initialQuery;

  @override
  State<CatalogScreen> createState() => _CatalogScreenState();
}

class _CatalogScreenState extends State<CatalogScreen> {
  final _searchController = TextEditingController();
  Timer? _debounce;

  String _query = '';
  ComponentCategory? _category;
  Set<String> _brands = {};
  RangeValues? _priceRange;
  SortOption _sort = SortOption.popular;
  bool _listView = false;

  @override
  void initState() {
    super.initState();
    _applyRouteParams();
  }

  @override
  void didUpdateWidget(covariant CatalogScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Navigating to /catalog?category=GPU from another tab updates filters.
    if (oldWidget.initialCategory != widget.initialCategory || oldWidget.initialQuery != widget.initialQuery) {
      _applyRouteParams();
    }
  }

  void _applyRouteParams() {
    if (widget.initialCategory != null) {
      _category = widget.initialCategory;
      _brands = {};
    }
    final q = widget.initialQuery;
    if (q != null) {
      _searchController.text = q;
      _query = q;
    }
  }

  /// Debounce: filter only after the user stops typing for 400 ms.
  void _onSearchChanged(String value) {
    _debounce?.cancel();
    _debounce = Timer(kSearchDebounce, () {
      if (mounted) setState(() => _query = value);
    });
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  int get _activeFilters => _brands.length + (_priceRange != null ? 1 : 0);

  void _clearFilters() {
    _debounce?.cancel();
    _searchController.clear();
    setState(() {
      _query = '';
      _category = null;
      _brands = {};
      _priceRange = null;
    });
  }

  void _selectCategory(ComponentCategory? c) => setState(() {
    _category = c;
    _brands = {};
  });

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<ProductProvider>();
    final products = provider.filter(
      query: _query,
      category: _category,
      brands: _brands,
      minPrice: _priceRange?.start,
      maxPrice: _priceRange?.end,
      sort: _sort,
    );

    return Scaffold(
      appBar: AppBar(
        title: const TrText('Catalog'),
        actions: [
          IconButton(
            tooltip: tr('Favorites'),
            icon: const Icon(Icons.favorite_border_rounded),
            onPressed: () => context.push(AppRoutes.favorites),
          ),
          const SizedBox(width: Insets.xs),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(Insets.screen, 0, Insets.screen, Insets.sm),
            child: TextField(
              controller: _searchController,
              onChanged: _onSearchChanged,
              textInputAction: TextInputAction.search,
              decoration: InputDecoration(
                hintText: tr('Search model, brand or spec (e.g. AM5)'),
                prefixIcon: const Icon(Icons.search_rounded, size: 20),
                suffixIcon: ValueListenableBuilder(
                  valueListenable: _searchController,
                  builder: (context, value, _) => value.text.isEmpty
                      ? const SizedBox.shrink()
                      : IconButton(
                          tooltip: tr('Clear search'),
                          icon: const Icon(Icons.close_rounded, size: 18),
                          onPressed: () {
                            _searchController.clear();
                            _onSearchChanged('');
                          },
                        ),
                ),
              ),
            ),
          ),
          _CategoryTabs(selected: _category, onSelect: _selectCategory),
          const Divider(height: 1),
          _Toolbar(
            count: provider.hasData ? products.length : null,
            sort: _sort,
            activeFilters: _activeFilters,
            listView: _listView,
            onSort: provider.hasData ? _openSort : null,
            onFilter: provider.hasData ? () => _openFilters(provider) : null,
            onToggleView: () => setState(() => _listView = !_listView),
          ),
          Expanded(child: _buildBody(provider, products)),
        ],
      ),
    );
  }

  Widget _buildBody(ProductProvider provider, List<Product> products) {
    switch (provider.state) {
      case LoadState.initial:
      case LoadState.loading:
        return const LoadingWidget();
      case LoadState.error:
        return AppErrorWidget(message: provider.errorMessage ?? 'Unknown error', onRetry: provider.loadProducts);
      case LoadState.success:
        final offline = provider.isFromCache && provider.errorMessage != null;
        return RefreshIndicator(
          onRefresh: provider.loadProducts,
          child: CustomScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            slivers: [
              if (offline)
                SliverToBoxAdapter(
                  child: OfflineBanner(cacheTime: provider.cacheTime, onRetry: provider.loadProducts),
                ),
              if (products.isEmpty)
                SliverFillRemaining(
                  hasScrollBody: false,
                  child: EmptyState(
                    icon: Icons.search_off_rounded,
                    title: 'No matching components',
                    message: _query.isEmpty
                        ? 'Nothing matches these filters.'
                        : tr('Nothing matches “{0}” with the current filters.', [_query]),
                    action: OutlinedButton(onPressed: _clearFilters, child: const TrText('Clear search and filters')),
                  ),
                )
              else if (_listView)
                SliverList.separated(
                  itemCount: products.length,
                  separatorBuilder: (_, _) => const Divider(height: 1, indent: Insets.screen),
                  itemBuilder: (context, i) => ProductListTile(product: products[i], heroPrefix: 'catalog'),
                )
              else
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(Insets.screen, Insets.sm, Insets.screen, Insets.xxl),
                  sliver: SliverGrid(
                    // Responsive: 2 columns on phones, more on tablets.
                    gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                      maxCrossAxisExtent: 220,
                      mainAxisExtent: ProductCard.height,
                      crossAxisSpacing: Insets.md,
                      mainAxisSpacing: Insets.md,
                    ),
                    delegate: SliverChildBuilderDelegate(
                      childCount: products.length,
                      (context, i) => ProductCard(product: products[i], heroPrefix: 'catalog'),
                    ),
                  ),
                ),
              if (_listView) const SliverToBoxAdapter(child: SizedBox(height: Insets.xxl)),
            ],
          ),
        );
    }
  }

  Future<void> _openSort() async {
    final picked = await showModalBottomSheet<SortOption>(
      context: context,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(Insets.screen, 0, Insets.screen, Insets.sm),
              child: Align(
                alignment: Alignment.centerLeft,
                child: TrText('Sort by', style: context.text.titleMedium),
              ),
            ),
            for (final s in SortOption.values)
              ListTile(
                title: TrText(s.label),
                trailing: s == _sort ? Icon(Icons.check_rounded, color: context.colors.primary) : null,
                onTap: () => Navigator.pop(context, s),
              ),
            const SizedBox(height: Insets.sm),
          ],
        ),
      ),
    );
    if (picked != null && mounted) setState(() => _sort = picked);
  }

  Future<void> _openFilters(ProductProvider provider) async {
    final maxPrice = provider.maxPrice <= 0 ? 1000000.0 : provider.maxPrice;
    final brands = provider.brandsFor(_category);
    var tempBrands = {..._brands};
    var tempRange = _priceRange ?? RangeValues(0, maxPrice);

    final applied = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (context) => StatefulBuilder(
        builder: (context, setSheet) => SafeArea(
          child: ConstrainedBox(
            constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.8),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Flexible(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(Insets.screen, 0, Insets.screen, Insets.lg),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        TrText('Filters', style: context.text.titleMedium),
                        const SizedBox(height: Insets.xl),
                        TrText('Price', style: context.text.labelLarge),
                        RangeSlider(
                          values: tempRange,
                          min: 0,
                          max: maxPrice,
                          divisions: 50,
                          onChanged: (v) => setSheet(() => tempRange = v),
                        ),
                        TrText(
                          '${Formatters.kzt(tempRange.start)} — ${Formatters.kzt(tempRange.end)}',
                          style: AppText.spec(context),
                        ),
                        const SizedBox(height: Insets.xl),
                        TrText(
                          _category == null ? 'Brand' : tr('Brand · {0}', [tr(_category!.label)]),
                          style: context.text.labelLarge,
                        ),
                        const SizedBox(height: Insets.sm),
                        Wrap(
                          spacing: Insets.sm,
                          runSpacing: Insets.sm,
                          children: [
                            for (final b in brands)
                              FilterChip(
                                label: TrText(b),
                                selected: tempBrands.contains(b),
                                onSelected: (v) => setSheet(() => v ? tempBrands.add(b) : tempBrands.remove(b)),
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
                const Divider(height: 1),
                Padding(
                  padding: const EdgeInsets.all(Insets.screen),
                  child: Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed: () => setSheet(() {
                            tempBrands = {};
                            tempRange = RangeValues(0, maxPrice);
                          }),
                          child: const TrText('Reset'),
                        ),
                      ),
                      const SizedBox(width: Insets.md),
                      Expanded(
                        child: FilledButton(
                          onPressed: () => Navigator.pop(context, true),
                          child: const TrText('Show results'),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );

    if (applied == true && mounted) {
      setState(() {
        _brands = tempBrands;
        final full = tempRange.start <= 0 && tempRange.end >= maxPrice;
        _priceRange = full ? null : tempRange;
      });
    }
  }
}

/// Text tabs with an underline indicator for the selected category.
class _CategoryTabs extends StatelessWidget {
  const _CategoryTabs({required this.selected, required this.onSelect});

  final ComponentCategory? selected;
  final ValueChanged<ComponentCategory?> onSelect;

  @override
  Widget build(BuildContext context) {
    final items = <(ComponentCategory?, String)>[
      (null, 'All'),
      for (final c in ComponentCategory.values) (c, c.apiName),
    ];
    return SizedBox(
      height: 42,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: Insets.sm),
        children: [
          for (final (c, label) in items)
            InkWell(
              onTap: () => onSelect(c),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: Insets.sm + 2),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    TrText(
                      label,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: c == selected ? FontWeight.w600 : FontWeight.w500,
                        color: c == selected ? context.colors.onSurface : context.tokens.textSecondary,
                      ),
                    ),
                    const SizedBox(height: Insets.sm),
                    AnimatedContainer(
                      duration: Motion.fast,
                      height: 2,
                      width: c == selected ? 24 : 0,
                      color: context.colors.primary,
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _Toolbar extends StatelessWidget {
  const _Toolbar({
    required this.count,
    required this.sort,
    required this.activeFilters,
    required this.listView,
    required this.onSort,
    required this.onFilter,
    required this.onToggleView,
  });

  final int? count;
  final SortOption sort;
  final int activeFilters;
  final bool listView;
  final VoidCallback? onSort;
  final VoidCallback? onFilter;
  final VoidCallback onToggleView;

  @override
  Widget build(BuildContext context) {
    final filterIcon = Badge(
      isLabelVisible: activeFilters > 0,
      backgroundColor: context.colors.primary,
      label: TrText('$activeFilters'),
      child: const Icon(Icons.tune_rounded, size: 18),
    );
    final buttonStyle = TextButton.styleFrom(
      foregroundColor: context.colors.onSurface,
      visualDensity: VisualDensity.compact,
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        // Narrow screens or large text: icon-only buttons with tooltips.
        final compact = constraints.maxWidth < 360 || MediaQuery.textScalerOf(context).scale(10) > 11.5;
        return Padding(
          padding: const EdgeInsets.fromLTRB(Insets.screen, Insets.xs, Insets.xs, Insets.xs),
          child: Row(
            children: [
              Expanded(
                child: TrText(
                  count == null ? ' ' : tr(compact ? 'Results: {0}' : 'Results: {0} · demo prices', [count]),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppText.spec(context),
                ),
              ),
              if (compact) ...[
                IconButton(
                  tooltip: tr('Sort'),
                  visualDensity: VisualDensity.compact,
                  onPressed: onSort,
                  icon: const Icon(Icons.swap_vert_rounded, size: 20),
                ),
                IconButton(
                  tooltip: tr('Filter'),
                  visualDensity: VisualDensity.compact,
                  onPressed: onFilter,
                  icon: filterIcon,
                ),
              ] else ...[
                TextButton.icon(
                  onPressed: onSort,
                  style: buttonStyle,
                  icon: const Icon(Icons.swap_vert_rounded, size: 18),
                  label: const TrText('Sort'),
                ),
                TextButton.icon(
                  onPressed: onFilter,
                  style: buttonStyle,
                  icon: filterIcon,
                  label: const TrText('Filter'),
                ),
              ],
              _viewToggle(context),
            ],
          ),
        );
      },
    );
  }

  Widget _viewToggle(BuildContext context) {
    return IconButton(
      tooltip: tr(listView ? 'Grid view' : 'List view'),
      visualDensity: VisualDensity.compact,
      onPressed: onToggleView,
      icon: Icon(listView ? Icons.grid_view_rounded : Icons.view_agenda_outlined, size: 20),
    );
  }
}
