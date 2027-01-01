import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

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

  /// `true` ise geniş ekranda katlanabilir "Gelişmiş" grubu altında,
  /// mobil/tablette ise "Gelişmiş" alt sheet içinde listelenir.
  final bool advanced;
}

/// Mobile-first kalıcı sol navigasyon kabuğu:
/// - `< 600 px` (Dar / Mobil): Daraltılmış sol ikon rayı (`NavigationRail`, `minWidth: 52`, tooltip)
/// - `600–1024 px` (Tablet): Etiketli sol `NavigationRail`
/// - `> 1024 px` (Geniş Web/Masaüstü): Katlanabilir sol kenar menü (`240 / 76 px`)
class AppShell extends StatefulWidget {
  const AppShell({
    super.key,
    required this.items,
    required this.selectedIndex,
    required this.onSelect,
    required this.body,
    this.title,
    this.titleWidget,
    this.actions,
    this.isOffline = false,
    this.onOpenSearch,
  });

  final String? title;
  final Widget? titleWidget;
  final List<AppNavItem> items;
  final int selectedIndex;
  final ValueChanged<int> onSelect;
  final Widget body;
  final List<Widget>? actions;
  final bool isOffline;
  final VoidCallback? onOpenSearch;

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  bool _sidebarCollapsed = false;
  bool _advancedExpanded = false;

  @override
  void initState() {
    super.initState();
    _syncAdvancedExpanded();
  }

  @override
  void didUpdateWidget(covariant AppShell oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.selectedIndex != widget.selectedIndex) {
      _syncAdvancedExpanded();
    }
  }

  void _syncAdvancedExpanded() {
    if (widget.selectedIndex >= 0 &&
        widget.selectedIndex < widget.items.length &&
        widget.items[widget.selectedIndex].advanced) {
      _advancedExpanded = true;
    }
  }

  void _openAdvancedSheet(BuildContext context, List<int> advancedIndices) {
    showModalBottomSheet<void>(
      context: context,
      useSafeArea: true,
      builder: (sheetCtx) {
        return Padding(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Gelişmiş Modüller',
                  style: AppTypography.cardTitle(context.appColors.brandText),
                ),
                const SizedBox(height: AppSpacing.xs),
                for (final idx in advancedIndices)
                  ListTile(
                    leading: Icon(
                      idx == widget.selectedIndex
                          ? widget.items[idx].selectedIcon
                          : widget.items[idx].icon,
                    ),
                    title: Text(widget.items[idx].label),
                    selected: idx == widget.selectedIndex,
                    onTap: () {
                      Navigator.of(sheetCtx).pop();
                      widget.onSelect(idx);
                    },
                  ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _wrapWithShortcuts(Widget child) {
    if (widget.onOpenSearch == null) return child;
    return CallbackShortcuts(
      bindings: <ShortcutActivator, VoidCallback>{
        const SingleActivator(LogicalKeyboardKey.keyK, control: true):
            widget.onOpenSearch!,
        const SingleActivator(LogicalKeyboardKey.keyK, meta: true):
            widget.onOpenSearch!,
      },
      child: Focus(autofocus: false, child: child),
    );
  }

  Widget _buildBodyWithOfflineBanner(BuildContext context) {
    if (!widget.isOffline) return widget.body;
    final c = context.appColors;
    return Column(
      children: [
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.md,
            vertical: AppSpacing.xs,
          ),
          color: c.warningContainer,
          child: Wrap(
            spacing: AppSpacing.xs,
            runSpacing: AppSpacing.xxs,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Icon(Icons.wifi_off, size: 16, color: c.warningText),
              Text(
                'Çevrimdışısınız — saha kayıtları geçici korunuyor, finansal işlemler kilitlendi.',
                style: AppTypography.meta(
                  c.warningText,
                ).copyWith(fontWeight: FontWeight.w600),
              ),
            ],
          ),
        ),
        Expanded(child: widget.body),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final isMobile = width < AppBreakpoints.mobileMax;
    final isTablet =
        width >= AppBreakpoints.mobileMax && width <= AppBreakpoints.tabletMax;

    final primaryIndices = <int>[];
    final advancedIndices = <int>[];
    for (var i = 0; i < widget.items.length; i++) {
      if (widget.items[i].advanced) {
        advancedIndices.add(i);
      } else {
        primaryIndices.add(i);
      }
    }

    final hasTopBar =
        widget.title != null ||
        widget.titleWidget != null ||
        (widget.actions?.isNotEmpty ?? false);

    if (isMobile || isTablet) {
      final hasAdvanced = advancedIndices.isNotEmpty;
      final selectedPrimaryPos = primaryIndices.indexOf(widget.selectedIndex);
      final railSelectedIndex = selectedPrimaryPos >= 0
          ? selectedPrimaryPos
          : (hasAdvanced ? primaryIndices.length : 0);

      final destinations = <NavigationRailDestination>[
        for (final idx in primaryIndices)
          NavigationRailDestination(
            icon: Tooltip(
              message: widget.items[idx].label,
              child: Icon(widget.items[idx].icon),
            ),
            selectedIcon: Tooltip(
              message: widget.items[idx].label,
              child: Icon(widget.items[idx].selectedIcon),
            ),
            label: Text(widget.items[idx].label),
          ),
        if (hasAdvanced)
          const NavigationRailDestination(
            icon: Tooltip(message: 'Gelişmiş', child: Icon(Icons.more_horiz)),
            selectedIcon: Tooltip(
              message: 'Gelişmiş',
              child: Icon(Icons.more_horiz),
            ),
            label: Text('Gelişmiş'),
          ),
      ];

      return _wrapWithShortcuts(
        Scaffold(
          appBar: hasTopBar
              ? AppBar(
                  title:
                      widget.titleWidget ??
                      (widget.title != null ? Text(widget.title!) : null),
                  actions: widget.actions,
                )
              : null,
          body: SafeArea(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (destinations.length >= 2)
                  NavigationRail(
                    minWidth: isMobile ? 52 : 76,
                    selectedIndex: railSelectedIndex.clamp(
                      0,
                      destinations.length - 1,
                    ),
                    onDestinationSelected: (pos) {
                      if (hasAdvanced && pos == primaryIndices.length) {
                        _openAdvancedSheet(context, advancedIndices);
                      } else if (pos >= 0 && pos < primaryIndices.length) {
                        widget.onSelect(primaryIndices[pos]);
                      }
                    },
                    labelType: isMobile
                        ? NavigationRailLabelType.none
                        : NavigationRailLabelType.all,
                    destinations: destinations,
                  ),
                if (destinations.length >= 2) const VerticalDivider(width: 1),
                Expanded(child: _buildBodyWithOfflineBanner(context)),
              ],
            ),
          ),
        ),
      );
    }

    // Geniş Web / Masaüstü (> 1024 px): Katlanabilir sol kenar menü + "Gelişmiş" grubu
    return _wrapWithShortcuts(
      Scaffold(
        appBar: hasTopBar
            ? AppBar(
                leading: IconButton(
                  tooltip: _sidebarCollapsed
                      ? 'Menüyü Genişlet'
                      : 'Menüyü Daralt',
                  icon: Icon(_sidebarCollapsed ? Icons.menu_open : Icons.menu),
                  onPressed: () {
                    setState(() => _sidebarCollapsed = !_sidebarCollapsed);
                  },
                ),
                title:
                    widget.titleWidget ??
                    (widget.title != null ? Text(widget.title!) : null),
                actions: widget.actions,
              )
            : null,
        body: SafeArea(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _CollapsibleSidebar(
                items: widget.items,
                primaryIndices: primaryIndices,
                advancedIndices: advancedIndices,
                selectedIndex: widget.selectedIndex,
                collapsed: _sidebarCollapsed,
                advancedExpanded: _advancedExpanded,
                onToggleAdvanced: () {
                  setState(() => _advancedExpanded = !_advancedExpanded);
                },
                onSelect: widget.onSelect,
                showToggleButton: !hasTopBar,
                onToggleCollapse: () {
                  setState(() => _sidebarCollapsed = !_sidebarCollapsed);
                },
              ),
              const VerticalDivider(width: 1),
              Expanded(child: _buildBodyWithOfflineBanner(context)),
            ],
          ),
        ),
      ),
    );
  }
}

class _CollapsibleSidebar extends StatelessWidget {
  const _CollapsibleSidebar({
    required this.items,
    required this.primaryIndices,
    required this.advancedIndices,
    required this.selectedIndex,
    required this.collapsed,
    required this.advancedExpanded,
    required this.onToggleAdvanced,
    required this.onSelect,
    this.showToggleButton = false,
    this.onToggleCollapse,
  });

  final List<AppNavItem> items;
  final List<int> primaryIndices;
  final List<int> advancedIndices;
  final int selectedIndex;
  final bool collapsed;
  final bool advancedExpanded;
  final VoidCallback onToggleAdvanced;
  final ValueChanged<int> onSelect;
  final bool showToggleButton;
  final VoidCallback? onToggleCollapse;

  @override
  Widget build(BuildContext context) {
    final c = context.appColors;
    final scheme = Theme.of(context).colorScheme;
    final primaryWidth = collapsed ? 76.0 : 240.0;

    return AnimatedContainer(
      duration: const Duration(milliseconds: 180),
      curve: Curves.easeOutCubic,
      width: primaryWidth,
      color: c.cardSurface,
      child: Column(
        children: [
          if (showToggleButton) ...[
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.xs,
                AppSpacing.xs,
                AppSpacing.xs,
                0,
              ),
              child: Align(
                alignment: collapsed ? Alignment.center : Alignment.centerRight,
                child: IconButton(
                  tooltip: collapsed ? 'Menüyü Genişlet' : 'Menüyü Daralt',
                  icon: Icon(collapsed ? Icons.menu_open : Icons.menu),
                  onPressed: onToggleCollapse,
                ),
              ),
            ),
          ],
          Expanded(
            child: ListView(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.xs,
                vertical: AppSpacing.sm,
              ),
              children: [
                for (final i in primaryIndices)
                  _SidebarTile(
                    item: items[i],
                    selected: i == selectedIndex,
                    collapsed: collapsed,
                    primaryColor: scheme.primary,
                    onTap: () => onSelect(i),
                  ),
                if (advancedIndices.isNotEmpty) ...[
                  const Divider(height: AppSpacing.md),
                  if (!collapsed)
                    InkWell(
                      borderRadius: AppRadius.controlBorder,
                      onTap: onToggleAdvanced,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: AppSpacing.sm,
                          vertical: AppSpacing.xs,
                        ),
                        child: Row(
                          children: [
                            Icon(
                              advancedExpanded
                                  ? Icons.expand_more
                                  : Icons.chevron_right,
                              size: 18,
                              color: c.secondaryText,
                            ),
                            const SizedBox(width: AppSpacing.xs),
                            Expanded(
                              child: Text(
                                'Gelişmiş',
                                style: AppTypography.meta(
                                  c.secondaryText,
                                ).copyWith(fontWeight: FontWeight.w700),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  if (collapsed || advancedExpanded)
                    for (final i in advancedIndices)
                      _SidebarTile(
                        item: items[i],
                        selected: i == selectedIndex,
                        collapsed: collapsed,
                        primaryColor: scheme.primary,
                        onTap: () => onSelect(i),
                      ),
                ],
              ],
            ),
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
                  Tooltip(
                    message: item.label,
                    child: Icon(
                      selected ? item.selectedIcon : item.icon,
                      color: fg,
                      size: 22,
                    ),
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
