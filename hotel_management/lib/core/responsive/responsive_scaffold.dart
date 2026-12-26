import 'package:flutter/material.dart';
import 'package:hotel_management/core/constants/app_constants.dart';
import 'package:hotel_management/core/responsive/responsive_breakpoints.dart';
import 'package:hotel_management/core/theme/app_colors.dart';
import 'package:hotel_management/core/theme/app_spacing.dart';
import 'package:hotel_management/core/widgets/animated_logout_button.dart';
import 'package:hotel_management/core/widgets/app_brand_icon.dart';
import 'package:hotel_management/core/widgets/app_svg_icon.dart';
import 'package:hotel_management/core/widgets/language_switcher.dart';

class ResponsiveNavDestination {
  const ResponsiveNavDestination({
    required this.route,
    required this.label,
    required this.icon,
    this.selectedIcon,
    this.svgAsset,
    this.badgeCount = 0,
  });

  final String route;
  final String label;
  final IconData icon;
  final IconData? selectedIcon;
  final String? svgAsset;
  final int badgeCount;
}

/// Adaptive navigation scaffold:
/// - Mobile (<600px): Bottom [NavigationBar] (+ [Drawer] when >5 destinations).
/// - Tablet (600–1023px): [NavigationRail].
/// - Web/Desktop (>=1024px): Collapsible persistent SaaS sidebar + top bar.
class ResponsiveScaffold extends StatelessWidget {
  const ResponsiveScaffold({
    required this.title,
    required this.portalLabel,
    required this.userName,
    required this.userSubtitle,
    required this.destinations,
    required this.selectedRoute,
    required this.onSelectRoute,
    required this.onLogout,
    required this.body,
    this.extraActions,
    super.key,
  });

  final String title;
  final String portalLabel;
  final String userName;
  final String userSubtitle;
  final List<ResponsiveNavDestination> destinations;
  final String selectedRoute;
  final ValueChanged<String> onSelectRoute;
  final VoidCallback onLogout;
  final Widget body;
  final List<Widget>? extraActions;

  int get _selectedIndex {
    final idx = destinations.indexWhere((d) => d.route == selectedRoute);
    return idx >= 0 ? idx : 0;
  }

  @override
  Widget build(BuildContext context) {
    final screenSize = ResponsiveBreakpoints.of(context);
    void confirmLogout() => showLogoutConfirmationDialog(
      context,
      onLogout: onLogout,
      portalLabel: portalLabel,
      userName: userName,
    );

    final scaffold = switch (screenSize) {
      ScreenSize.desktop => _DesktopScaffold(
        title: title,
        portalLabel: portalLabel,
        userName: userName,
        userSubtitle: userSubtitle,
        destinations: destinations,
        selectedRoute: selectedRoute,
        onSelectRoute: onSelectRoute,
        onLogout: confirmLogout,
        extraActions: extraActions,
        body: body,
      ),
      ScreenSize.tablet => _TabletScaffold(
        title: title,
        portalLabel: portalLabel,
        destinations: destinations,
        selectedIndex: _selectedIndex,
        onSelectRoute: onSelectRoute,
        onLogout: confirmLogout,
        extraActions: extraActions,
        body: body,
      ),
      ScreenSize.mobile => _MobileScaffold(
        title: title,
        portalLabel: portalLabel,
        userName: userName,
        userSubtitle: userSubtitle,
        destinations: destinations,
        selectedIndex: _selectedIndex,
        selectedRoute: selectedRoute,
        onSelectRoute: onSelectRoute,
        onLogout: confirmLogout,
        extraActions: extraActions,
        body: body,
      ),
    };

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) {
          confirmLogout();
        }
      },
      child: scaffold,
    );
  }
}

class _DesktopScaffold extends StatefulWidget {
  const _DesktopScaffold({
    required this.title,
    required this.portalLabel,
    required this.userName,
    required this.userSubtitle,
    required this.destinations,
    required this.selectedRoute,
    required this.onSelectRoute,
    required this.onLogout,
    required this.body,
    this.extraActions,
  });

  final String title;
  final String portalLabel;
  final String userName;
  final String userSubtitle;
  final List<ResponsiveNavDestination> destinations;
  final String selectedRoute;
  final ValueChanged<String> onSelectRoute;
  final VoidCallback onLogout;
  final Widget body;
  final List<Widget>? extraActions;

  @override
  State<_DesktopScaffold> createState() => _DesktopScaffoldState();
}

class _DesktopScaffoldState extends State<_DesktopScaffold> {
  bool _collapsed = false;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      backgroundColor: AppColors.background,
      body: Row(
        children: [
          _SaasSidebar(
            width: _collapsed
                ? AppSpacing.sidebarCollapsedWidth
                : AppSpacing.sidebarExpandedWidth,
            collapsed: _collapsed,
            onToggleCollapse: () => setState(() => _collapsed = !_collapsed),
            portalLabel: widget.portalLabel,
            userName: widget.userName,
            userSubtitle: widget.userSubtitle,
            destinations: widget.destinations,
            selectedRoute: widget.selectedRoute,
            onSelectRoute: widget.onSelectRoute,
            onLogout: widget.onLogout,
          ),
          Expanded(
            child: Column(
              children: [
                Container(
                  height: 64,
                  padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
                  decoration: const BoxDecoration(
                    color: AppColors.surface,
                    border: Border(
                      bottom: BorderSide(color: AppColors.border, width: 1),
                    ),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Row(
                          children: [
                            Flexible(
                              child: Text(
                                widget.title,
                                style: textTheme.titleLarge?.copyWith(
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.textPrimary,
                                ),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            const SizedBox(width: AppSpacing.sm),
                            Flexible(
                              fit: FlexFit.loose,
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: AppColors.primaryContainer,
                                  borderRadius: BorderRadius.circular(
                                    AppSpacing.radiusFull,
                                  ),
                                  border: Border.all(
                                    color: const Color(0xFFBFDBFE),
                                  ),
                                ),
                                child: Text(
                                  widget.portalLabel,
                                  overflow: TextOverflow.ellipsis,
                                  style: textTheme.labelSmall?.copyWith(
                                    color: AppColors.primary,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (widget.extraActions != null)
                        Flexible(
                          fit: FlexFit.loose,
                          child: SingleChildScrollView(
                            scrollDirection: Axis.horizontal,
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: widget.extraActions!,
                            ),
                          ),
                        ),
                      const SizedBox(width: AppSpacing.xs),
                      const LanguageSwitcher(),
                      const SizedBox(width: AppSpacing.sm),
                      AnimatedLogoutButton(
                        tooltip: 'Logout & Exit',
                        onTap: widget.onLogout,
                      ),
                    ],
                  ),
                ),
                Expanded(child: widget.body),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SaasSidebar extends StatelessWidget {
  const _SaasSidebar({
    required this.width,
    required this.portalLabel,
    required this.userName,
    required this.userSubtitle,
    required this.destinations,
    required this.selectedRoute,
    required this.onSelectRoute,
    required this.onLogout,
    this.collapsed = false,
    this.onToggleCollapse,
    this.closeDrawerOnTap = false,
  });

  final double width;
  final bool collapsed;
  final VoidCallback? onToggleCollapse;
  final String portalLabel;
  final String userName;
  final String userSubtitle;
  final List<ResponsiveNavDestination> destinations;
  final String selectedRoute;
  final ValueChanged<String> onSelectRoute;
  final VoidCallback onLogout;
  final bool closeDrawerOnTap;

  String get _initials {
    final parts = userName.trim().split(RegExp(r'\s+'));
    if (parts.isEmpty || parts.first.isEmpty) return 'U';
    if (parts.length == 1) return parts.first[0].toUpperCase();
    return '${parts.first[0]}${parts.last[0]}'.toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return AnimatedContainer(
      duration: const Duration(milliseconds: 200),
      curve: Curves.easeOutCubic,
      width: width,
      decoration: const BoxDecoration(
        color: AppColors.surface,
        border: Border(right: BorderSide(color: AppColors.border, width: 1)),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final isNarrow = collapsed || constraints.maxWidth < 160;
          return SafeArea(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Container(
                  height: 64,
                  padding: EdgeInsets.symmetric(
                    horizontal: isNarrow ? 8 : AppSpacing.md,
                  ),
                  decoration: const BoxDecoration(
                    border: Border(
                      bottom: BorderSide(color: AppColors.border, width: 1),
                    ),
                  ),
                  child: Row(
                    mainAxisAlignment: isNarrow
                        ? MainAxisAlignment.center
                        : MainAxisAlignment.start,
                    children: [
                      const AppBrandIcon(size: 30),
                      if (!isNarrow) ...[
                        const SizedBox(width: AppSpacing.sm),
                        Expanded(
                          child: Text(
                            AppConstants.appName,
                            style: textTheme.titleLarge?.copyWith(
                              color: AppColors.textPrimary,
                              fontWeight: FontWeight.w800,
                              letterSpacing: -0.3,
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                      if (onToggleCollapse != null)
                        InkWell(
                          onTap: onToggleCollapse,
                          borderRadius: BorderRadius.circular(8),
                          child: Tooltip(
                            message: isNarrow
                                ? 'Expand sidebar'
                                : 'Collapse sidebar',
                            child: Padding(
                              padding: const EdgeInsets.all(4),
                              child: Icon(
                                isNarrow
                                    ? Icons.keyboard_double_arrow_right_rounded
                                    : Icons.keyboard_double_arrow_left_rounded,
                                size: 18,
                                color: AppColors.textSecondary,
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                Expanded(
                  child: ListView.builder(
                    padding: EdgeInsets.symmetric(
                      horizontal: isNarrow ? 8 : AppSpacing.sm,
                      vertical: AppSpacing.sm,
                    ),
                    itemCount: destinations.length,
                    itemBuilder: (context, index) {
                      final item = destinations[index];
                      final selected = item.route == selectedRoute;
                      return _SidebarNavItem(
                        item: item,
                        selected: selected,
                        collapsed: isNarrow,
                        onTap: () {
                          if (closeDrawerOnTap) {
                            Navigator.of(context).pop();
                          }
                          onSelectRoute(item.route);
                        },
                      );
                    },
                  ),
                ),
                const Divider(height: 1),
                Padding(
                  padding: EdgeInsets.all(isNarrow ? 8 : AppSpacing.sm),
                  child: Container(
                    padding: EdgeInsets.symmetric(
                      horizontal: isNarrow ? 4 : 10,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.surfaceSubtle,
                      borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
                      border: Border.all(color: AppColors.border),
                    ),
                    child: isNarrow
                        ? Center(
                            child: Tooltip(
                              message: '$userName ($portalLabel)',
                              child: CircleAvatar(
                                radius: 16,
                                backgroundColor: AppColors.primaryContainer,
                                child: Text(
                                  _initials,
                                  style: textTheme.labelMedium?.copyWith(
                                    color: AppColors.primary,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ),
                          )
                        : Row(
                            children: [
                              CircleAvatar(
                                radius: 16,
                                backgroundColor: AppColors.primaryContainer,
                                child: Text(
                                  _initials,
                                  style: textTheme.labelMedium?.copyWith(
                                    color: AppColors.primary,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                              const SizedBox(width: AppSpacing.xs),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      userName,
                                      style: textTheme.labelLarge?.copyWith(
                                        color: AppColors.textPrimary,
                                      ),
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                    Text(
                                      userSubtitle,
                                      style: textTheme.labelSmall?.copyWith(
                                        color: AppColors.textSecondary,
                                        fontWeight: FontWeight.w400,
                                      ),
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ],
                                ),
                              ),
                              AnimatedLogoutButton(
                                compact: true,
                                tooltip: 'Logout & Exit',
                                onTap: () {
                                  if (closeDrawerOnTap) {
                                    Navigator.of(context).pop();
                                  }
                                  onLogout();
                                },
                              ),
                            ],
                          ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _SidebarNavItem extends StatefulWidget {
  const _SidebarNavItem({
    required this.item,
    required this.selected,
    required this.collapsed,
    required this.onTap,
  });

  final ResponsiveNavDestination item;
  final bool selected;
  final bool collapsed;
  final VoidCallback onTap;

  @override
  State<_SidebarNavItem> createState() => _SidebarNavItemState();
}

class _SidebarNavItemState extends State<_SidebarNavItem> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final selected = widget.selected;
    final item = widget.item;
    final bg = selected
        ? AppColors.primaryContainer
        : _hovered
            ? AppColors.surfaceVariant
            : Colors.transparent;
    final fg = selected ? AppColors.primary : AppColors.textSecondary;

    final iconWidget = item.svgAsset != null
        ? AppSvgIcon(
            assetPath: item.svgAsset!,
            size: 22,
            selected: selected,
          )
        : Icon(
            selected ? (item.selectedIcon ?? item.icon) : item.icon,
            size: 20,
            color: fg,
          );

    final row = MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: Padding(
        padding: const EdgeInsets.only(bottom: 4),
        child: Material(
          color: bg,
          borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
          child: InkWell(
            onTap: widget.onTap,
            borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 140),
              height: 42,
              padding: EdgeInsets.symmetric(
                horizontal: widget.collapsed ? 0 : 12,
              ),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
                border: selected
                    ? Border.all(color: const Color(0xFFBFDBFE), width: 1)
                    : null,
              ),
              child: widget.collapsed
                  ? Center(
                      child: Badge.count(
                        count: item.badgeCount,
                        isLabelVisible: item.badgeCount > 0,
                        child: iconWidget,
                      ),
                    )
                  : Row(
                      children: [
                        iconWidget,
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            item.label,
                            style: TextStyle(
                              fontSize: 13.5,
                              fontWeight: selected
                                  ? FontWeight.w700
                                  : FontWeight.w500,
                              color: selected
                                  ? AppColors.primary
                                  : AppColors.textPrimary,
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        if (item.badgeCount > 0)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 7,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.error,
                              borderRadius: BorderRadius.circular(
                                AppSpacing.radiusFull,
                              ),
                            ),
                            child: Text(
                              item.badgeCount > 99
                                  ? '99+'
                                  : '${item.badgeCount}',
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                      ],
                    ),
            ),
          ),
        ),
      ),
    );

    if (widget.collapsed) {
      return Tooltip(message: item.label, child: row);
    }
    return row;
  }
}

class _TabletScaffold extends StatelessWidget {
  const _TabletScaffold({
    required this.title,
    required this.portalLabel,
    required this.destinations,
    required this.selectedIndex,
    required this.onSelectRoute,
    required this.onLogout,
    required this.body,
    this.extraActions,
  });

  final String title;
  final String portalLabel;
  final List<ResponsiveNavDestination> destinations;
  final int selectedIndex;
  final ValueChanged<String> onSelectRoute;
  final VoidCallback onLogout;
  final Widget body;
  final List<Widget>? extraActions;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        leadingWidth: 52,
        leading: const Padding(
          padding: EdgeInsets.only(left: AppSpacing.sm),
          child: Center(child: AppBrandIcon(size: 30)),
        ),
        title: Text(title),
        bottom: const PreferredSize(
          preferredSize: Size.fromHeight(1),
          child: Divider(height: 1),
        ),
        actions: [
          if (extraActions != null) ...extraActions!,
          const Padding(
            padding: EdgeInsets.only(right: AppSpacing.xs),
            child: Center(child: LanguageSwitcher()),
          ),
          Padding(
            padding: const EdgeInsets.only(right: AppSpacing.sm),
            child: Center(
              child: AnimatedLogoutButton(
                tooltip: 'Logout & Exit',
                onTap: onLogout,
              ),
            ),
          ),
        ],
      ),
      body: Row(
        children: [
          LayoutBuilder(
            builder: (context, constraints) {
              return SingleChildScrollView(
                child: ConstrainedBox(
                  constraints: BoxConstraints(minHeight: constraints.maxHeight),
                  child: IntrinsicHeight(
                    child: NavigationRail(
                      selectedIndex: selectedIndex,
                      labelType: NavigationRailLabelType.all,
                      onDestinationSelected: (index) =>
                          onSelectRoute(destinations[index].route),
                      destinations: destinations
                          .map(
                            (d) => NavigationRailDestination(
                              icon: Badge.count(
                                count: d.badgeCount,
                                isLabelVisible: d.badgeCount > 0,
                                child: d.svgAsset != null
                                    ? AppSvgIcon(
                                        assetPath: d.svgAsset!,
                                        size: 24,
                                        selected: false,
                                      )
                                    : Icon(d.icon),
                              ),
                              selectedIcon: Badge.count(
                                count: d.badgeCount,
                                isLabelVisible: d.badgeCount > 0,
                                child: d.svgAsset != null
                                    ? AppSvgIcon(
                                        assetPath: d.svgAsset!,
                                        size: 24,
                                        selected: true,
                                      )
                                    : Icon(d.selectedIcon ?? d.icon),
                              ),
                              label: Text(d.label),
                            ),
                          )
                          .toList(),
                    ),
                  ),
                ),
              );
            },
          ),
          const VerticalDivider(width: 1),
          Expanded(child: body),
        ],
      ),
    );
  }
}

class _MobileScaffold extends StatelessWidget {
  const _MobileScaffold({
    required this.title,
    required this.portalLabel,
    required this.userName,
    required this.userSubtitle,
    required this.destinations,
    required this.selectedIndex,
    required this.selectedRoute,
    required this.onSelectRoute,
    required this.onLogout,
    required this.body,
    this.extraActions,
  });

  final String title;
  final String portalLabel;
  final String userName;
  final String userSubtitle;
  final List<ResponsiveNavDestination> destinations;
  final int selectedIndex;
  final String selectedRoute;
  final ValueChanged<String> onSelectRoute;
  final VoidCallback onLogout;
  final Widget body;
  final List<Widget>? extraActions;

  @override
  Widget build(BuildContext context) {
    final bottomItems = destinations.take(5).toList();
    final hasDrawer = destinations.length > 5;
    final bottomIndex = selectedIndex < bottomItems.length ? selectedIndex : 0;

    return Scaffold(
      appBar: AppBar(
        title: Row(
          children: [
            const AppBrandIcon(size: 28),
            const SizedBox(width: AppSpacing.xs),
            Expanded(child: Text(title, overflow: TextOverflow.ellipsis)),
          ],
        ),
        bottom: const PreferredSize(
          preferredSize: Size.fromHeight(1),
          child: Divider(height: 1),
        ),
        actions: [
          if (extraActions != null) ...extraActions!,
          const Padding(
            padding: EdgeInsets.only(right: AppSpacing.xs),
            child: Center(child: LanguageSwitcher()),
          ),
          Padding(
            padding: const EdgeInsets.only(right: AppSpacing.sm),
            child: Center(
              child: AnimatedLogoutButton(
                tooltip: 'Logout & Exit',
                onTap: onLogout,
              ),
            ),
          ),
        ],
      ),
      drawer: hasDrawer
          ? Drawer(
              child: _SaasSidebar(
                width: 280,
                portalLabel: portalLabel,
                userName: userName,
                userSubtitle: userSubtitle,
                destinations: destinations,
                selectedRoute: selectedRoute,
                onSelectRoute: onSelectRoute,
                onLogout: onLogout,
                closeDrawerOnTap: true,
              ),
            )
          : null,
      body: body,
      bottomNavigationBar: Container(
        decoration: const BoxDecoration(
          border: Border(top: BorderSide(color: AppColors.border, width: 1)),
        ),
        child: NavigationBar(
          selectedIndex: bottomIndex,
          onDestinationSelected: (index) =>
              onSelectRoute(bottomItems[index].route),
          destinations: bottomItems
              .map(
                (item) => NavigationDestination(
                  icon: Badge.count(
                    count: item.badgeCount,
                    isLabelVisible: item.badgeCount > 0,
                    child: item.svgAsset != null
                        ? AppSvgIcon(
                            assetPath: item.svgAsset!,
                            size: 24,
                            selected: false,
                          )
                        : Icon(item.icon),
                  ),
                  selectedIcon: Badge.count(
                    count: item.badgeCount,
                    isLabelVisible: item.badgeCount > 0,
                    child: item.svgAsset != null
                        ? AppSvgIcon(
                            assetPath: item.svgAsset!,
                            size: 24,
                            selected: true,
                          )
                        : Icon(item.selectedIcon ?? item.icon),
                  ),
                  label: item.label,
                ),
              )
              .toList(),
        ),
      ),
    );
  }
}
