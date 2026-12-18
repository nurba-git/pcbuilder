import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../l10n/tr.dart';
import '../providers/build_provider.dart';
import '../themes/app_theme.dart';

/// Bottom navigation with four primary destinations (a navigation rail on
/// wide screens). The My Build badge shows the live part count.
class MainShell extends StatelessWidget {
  const MainShell({super.key, required this.navigationShell});

  final StatefulNavigationShell navigationShell;

  void _onSelect(int index) => navigationShell.goBranch(
    index,
    // Tapping the active tab returns to its first page.
    initialLocation: index == navigationShell.currentIndex,
  );

  @override
  Widget build(BuildContext context) {
    // Real-time sync: the badge updates as soon as any screen changes the build.
    final buildCount = context.watch<BuildProvider>().componentCount;

    final destinations = [
      const _Dest('Home', Icons.home_outlined, Icons.home_rounded, 0),
      const _Dest('Catalog', Icons.search_rounded, Icons.search_rounded, 0),
      _Dest('My Build', Icons.memory_outlined, Icons.memory_rounded, buildCount),
      const _Dest('Saved', Icons.bookmark_border_rounded, Icons.bookmark_rounded, 0),
    ];

    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth >= 840) {
          return Scaffold(
            body: Row(
              children: [
                NavigationRail(
                  selectedIndex: navigationShell.currentIndex,
                  onDestinationSelected: _onSelect,
                  labelType: NavigationRailLabelType.all,
                  destinations: [
                    for (final d in destinations)
                      NavigationRailDestination(
                        icon: d.badged(context, d.icon),
                        selectedIcon: d.badged(context, d.selectedIcon),
                        label: TrText(d.label),
                      ),
                  ],
                ),
                const VerticalDivider(width: 1),
                Expanded(child: navigationShell),
              ],
            ),
          );
        }
        return Scaffold(
          body: navigationShell,
          bottomNavigationBar: DecoratedBox(
            decoration: BoxDecoration(
              border: Border(top: BorderSide(color: context.tokens.border)),
            ),
            child: NavigationBar(
              selectedIndex: navigationShell.currentIndex,
              onDestinationSelected: _onSelect,
              destinations: [
                for (final d in destinations)
                  NavigationDestination(
                    icon: d.badged(context, d.icon),
                    selectedIcon: d.badged(context, d.selectedIcon),
                    label: tr(d.label),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _Dest {
  const _Dest(this.label, this.icon, this.selectedIcon, this.count);

  final String label;
  final IconData icon;
  final IconData selectedIcon;
  final int count;

  Widget badged(BuildContext context, IconData data) => Badge(
    isLabelVisible: count > 0,
    backgroundColor: context.colors.primary,
    label: TrText('$count'),
    child: Icon(data),
  );
}
