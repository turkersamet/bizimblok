import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_tokens.dart';
import '../theme/app_typography.dart';

/// Responsive navigasyon hedefi.
class AppNavItem {
  const AppNavItem({
    required this.label,
    required this.icon,
    required this.selectedIcon,
    required this.route,
    this.advanced = false,
  });

  final String label;
  final IconData icon;
  final IconData selectedIcon;
  final String route;

  /// `true` ise geniş ekranda katlanabilir "Gelişmiş" grubu altında listelenir.
  final bool advanced;
}

/// Mobile-first responsive uygulama kabuğu (`docs/06-ui-screens-ux.md` §2):
/// - `< 600 px` (Mobil): Alt `NavigationBar` (en fazla `5` sekme)
/// - `600–1024 px` (Tablet): Sol `NavigationRail`
/// - `> 1024 px` (Geniş Web/Masaüstü): Katlanabilir kenar menü (`NavigationDrawer` stili)
class AppShell extends StatefulWidget {
  const AppShell({
    super.key,
    required this.title,
    required this.items,
    required this.selectedIndex,
    required this.onSelect,
    required this.body,
    this.actions,
  });

  final String title;
  final List<AppNavItem> items;
  final int selectedIndex;
  final ValueChanged<int> onSelect;
  final Widget body;
  final List<Widget>? actions;

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  bool _sidebarCollapsed = false;

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final isMobile = width < AppBreakpoints.mobileMax;
    final isTablet =
        width >= AppBreakpoints.mobileMax && width <= AppBreakpoints.tabletMax;

    // Mobilde en fazla 5 sekme kuralı
    final mobileItems = widget.items.take(5).toList(growable: false);
    final safeMobileIndex = widget.selectedIndex.clamp(
      0,
      mobileItems.isEmpty ? 0 : mobileItems.length - 1,
    );

    if (isMobile) {
      return Scaffold(
        appBar: AppBar(title: Text(widget.title), actions: widget.actions),
        body: SafeArea(child: widget.body),
        bottomNavigationBar: mobileItems.length < 2
            ? null
            : NavigationBar(
                selectedIndex: safeMobileIndex,
                onDestinationSelected: widget.onSelect,
                destinations: [
                  for (final item in mobileItems)
                    NavigationDestination(
                      icon: Icon(item.icon),
                      selectedIcon: Icon(item.selectedIcon),
                      label: item.label,
                    ),
                ],
              ),
      );
    }

    if (isTablet) {
      return Scaffold(
        appBar: AppBar(title: Text(widget.title), actions: widget.actions),
        body: SafeArea(
          child: Row(
            children: [
              NavigationRail(
                selectedIndex: widget.selectedIndex.clamp(
                  0,
                  widget.items.isEmpty ? 0 : widget.items.length - 1,
                ),
                onDestinationSelected: widget.onSelect,
                labelType: NavigationRailLabelType.all,
                destinations: [
                  for (final item in widget.items)
                    NavigationRailDestination(
                      icon: Icon(item.icon),
                      selectedIcon: Icon(item.selectedIcon),
                      label: Text(item.label),
                    ),
                ],
              ),
              const VerticalDivider(width: 1),
              Expanded(child: widget.body),
            ],
          ),
        ),
      );
    }

    // Geniş Web / Masaüstü (> 1024 px): Katlanabilir kenar menü
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          tooltip: _sidebarCollapsed ? 'Menüyü Genişlet' : 'Menüyü Daralt',
          icon: Icon(_sidebarCollapsed ? Icons.menu_open : Icons.menu),
          onPressed: () {
            setState(() => _sidebarCollapsed = !_sidebarCollapsed);
          },
        ),
        title: Text(widget.title),
        actions: widget.actions,
      ),
      body: SafeArea(
        child: Row(
          children: [
            _CollapsibleSidebar(
              items: widget.items,
              selectedIndex: widget.selectedIndex,
              collapsed: _sidebarCollapsed,
              onSelect: widget.onSelect,
            ),
            const VerticalDivider(width: 1),
            Expanded(child: widget.body),
          ],
        ),
      ),
    );
  }
}

class _CollapsibleSidebar extends StatelessWidget {
  const _CollapsibleSidebar({
    required this.items,
    required this.selectedIndex,
    required this.collapsed,
    required this.onSelect,
  });

  final List<AppNavItem> items;
  final int selectedIndex;
  final bool collapsed;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) {
    final c = context.appColors;
    final scheme = Theme.of(context).colorScheme;
    final primaryWidth = collapsed ? 76.0 : 248.0;

    return AnimatedContainer(
      duration: const Duration(milliseconds: 180),
      curve: Curves.easeOutCubic,
      width: primaryWidth,
      color: c.cardSurface,
      child: ListView(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.xs,
          vertical: AppSpacing.sm,
        ),
        children: [
          for (var i = 0; i < items.length; i++)
            _SidebarTile(
              item: items[i],
              selected: i == selectedIndex,
              collapsed: collapsed,
              primaryColor: scheme.primary,
              onTap: () => onSelect(i),
            ),
        ],
      ),
    );
  }
}

class _SidebarTile extends StatelessWidget {
  const _SidebarTile({
    required this.item,
    required this.selected,
    required this.collapsed,
    required this.primaryColor,
    required this.onTap,
  });

  final AppNavItem item;
  final bool selected;
  final bool collapsed;
  final Color primaryColor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.appColors;
    final fg = selected ? primaryColor : c.secondaryText;
    final bg = selected
        ? primaryColor.withValues(alpha: 0.12)
        : Colors.transparent;

    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.xxs),
      child: Material(
        color: bg,
        borderRadius: AppRadius.controlBorder,
        child: InkWell(
          borderRadius: AppRadius.controlBorder,
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              minHeight: AppSpacing.minTapTarget,
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
              child: Row(
                mainAxisAlignment: collapsed
                    ? MainAxisAlignment.center
                    : MainAxisAlignment.start,
                children: [
                  Icon(
                    selected ? item.selectedIcon : item.icon,
                    color: fg,
                    size: 22,
                  ),
                  if (!collapsed) ...[
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: Text(
                        item.label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.body(
                          fg,
                          weight: selected ? FontWeight.w700 : FontWeight.w500,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
