import 'package:flutter/material.dart';
import 'package:hotel_management/core/constants/app_constants.dart';
import 'package:hotel_management/core/responsive/responsive_breakpoints.dart';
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
/// - Web/Desktop (>=1024px): Persistent sidebar navigation.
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

class _DesktopScaffold extends StatelessWidget {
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
  Widget build(BuildContext context) {
    return Scaffold(
      body: Row(
        children: [
          _GradientDrawerContainer(
            width: 268,
            portalLabel: portalLabel,
            userName: userName,
            userSubtitle: userSubtitle,
            destinations: destinations,
            selectedRoute: selectedRoute,
            onSelectRoute: onSelectRoute,
            onLogout: onLogout,
          ),
          Expanded(
            child: Column(
              children: [
                AppBar(
                  title: Text(title),
                  actions: [
                    if (extraActions != null) ...extraActions!,
                    const Padding(
                      padding: EdgeInsets.only(right: AppSpacing.xs),
                      child: Center(child: LanguageSwitcher()),
                    ),
                    Padding(
                      padding: const EdgeInsets.only(right: AppSpacing.md),
                      child: Center(
                        child: AnimatedLogoutButton(
                          tooltip: 'Logout & Exit',
                          onTap: onLogout,
                        ),
                      ),
                    ),
                  ],
                ),
                const Divider(height: 1),
                Expanded(child: body),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _GradientDrawerContainer extends StatelessWidget {
  const _GradientDrawerContainer({
    required this.portalLabel,
    required this.userName,
    required this.userSubtitle,
    required this.destinations,
    required this.selectedRoute,
    required this.onSelectRoute,
    required this.onLogout,
    this.width,
    this.compactLogout = true,
    this.closeDrawerOnTap = false,
  });

  final double? width;
  final String portalLabel;
  final String userName;
  final String userSubtitle;
  final List<ResponsiveNavDestination> destinations;
  final String selectedRoute;
  final ValueChanged<String> onSelectRoute;
  final VoidCallback onLogout;
  final bool compactLogout;
  final bool closeDrawerOnTap;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Container(
      width: width,
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF0F172A), Color(0xFF1E3A8A), Color(0xFF1D4ED8)],
        ),
        boxShadow: [
          BoxShadow(
            color: Color(0x331E3A8A),
            blurRadius: 24,
            offset: Offset(4, 0),
          ),
        ],
      ),
      child: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.all(AppSpacing.md),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(4),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: const AppBrandIcon(size: 34),
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      Expanded(
                        child: Text(
                          AppConstants.appName,
                          style: textTheme.titleLarge?.copyWith(
                            color: Colors.white,
                            fontWeight: FontWeight.w800,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.25),
                      ),
                    ),
                    child: Text(
                      portalLabel,
                      style: textTheme.labelSmall?.copyWith(
                        color: Colors.white,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Divider(height: 1, color: Colors.white.withValues(alpha: 0.15)),
            Expanded(
              child: ListView.builder(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.sm,
                  vertical: AppSpacing.sm,
                ),
                itemCount: destinations.length,
                itemBuilder: (context, index) {
                  final item = destinations[index];
                  final selected = item.route == selectedRoute;
                  return Padding(
                    padding: const EdgeInsets.only(bottom: AppSpacing.xs),
                    child: Container(
                      decoration: selected
                          ? BoxDecoration(
                              gradient: LinearGradient(
                                colors: [
                                  Colors.white.withValues(alpha: 0.24),
                                  Colors.white.withValues(alpha: 0.12),
                                ],
                              ),
                              borderRadius: BorderRadius.circular(
                                AppSpacing.radiusMd,
                              ),
                              border: Border.all(
                                color: Colors.white.withValues(alpha: 0.35),
                              ),
                            )
                          : null,
                      child: ListTile(
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(
                            AppSpacing.radiusMd,
                          ),
                        ),
                        selected: selected,
                        selectedTileColor: Colors.transparent,
                        leading: item.svgAsset != null
                            ? AppSvgIcon(
                                assetPath: item.svgAsset!,
                                size: 28,
                                selected: selected,
                              )
                            : Icon(
                                selected
                                    ? (item.selectedIcon ?? item.icon)
                                    : item.icon,
                                color: Colors.white,
                              ),
                        title: Text(
                          item.label,
                          style: TextStyle(
                            fontWeight: selected
                                ? FontWeight.w700
                                : FontWeight.w500,
                            color: selected
                                ? Colors.white
                                : Colors.white.withValues(alpha: 0.85),
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                        trailing: item.badgeCount > 0
                            ? Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 3,
                                ),
                                decoration: BoxDecoration(
                                  gradient: const LinearGradient(
                                    colors: [
                                      Color(0xFFEF4444),
                                      Color(0xFFF97316),
                                    ],
                                  ),
                                  borderRadius: BorderRadius.circular(20),
                                  boxShadow: [
                                    BoxShadow(
                                      color: const Color(0xFFEF4444)
                                          .withValues(alpha: 0.45),
                                      blurRadius: 8,
                                      offset: const Offset(0, 2),
                                    ),
                                  ],
                                ),
                                child: Text(
                                  item.badgeCount > 99
                                      ? '99+'
                                      : '${item.badgeCount}',
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              )
                            : null,
                        onTap: () {
                          if (closeDrawerOnTap) {
                            Navigator.of(context).pop();
                          }
                          onSelectRoute(item.route);
                        },
                      ),
                    ),
                  );
                },
              ),
            ),
            Divider(height: 1, color: Colors.white.withValues(alpha: 0.15)),
            Container(
              color: Colors.black.withValues(alpha: 0.14),
              padding: const EdgeInsets.all(AppSpacing.md),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          userName,
                          style: textTheme.titleSmall?.copyWith(
                            color: Colors.white,
                            fontWeight: FontWeight.w700,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                        Text(
                          userSubtitle,
                          style: textTheme.bodySmall?.copyWith(
                            color: Colors.white.withValues(alpha: 0.78),
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                  AnimatedLogoutButton(
                    compact: compactLogout,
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
          ],
        ),
      ),
    );
  }
}

class _TabletScaffold extends StatelessWidget {
  const _TabletScaffold({
    required this.title,
    required this.destinations,
    required this.selectedIndex,
    required this.onSelectRoute,
    required this.onLogout,
    required this.body,
    this.extraActions,
  });

  final String title;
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
                                        size: 26,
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
                                        size: 28,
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
              child: _GradientDrawerContainer(
                portalLabel: portalLabel,
                userName: userName,
                userSubtitle: userSubtitle,
                destinations: destinations,
                selectedRoute: selectedRoute,
                onSelectRoute: onSelectRoute,
                onLogout: onLogout,
                compactLogout: true,
                closeDrawerOnTap: true,
              ),
            )
          : null,
      body: body,
      bottomNavigationBar: NavigationBar(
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
                          size: 26,
                          selected: true,
                        )
                      : Icon(item.selectedIcon ?? item.icon),
                ),
                label: item.label,
              ),
            )
            .toList(),
      ),
    );
  }
}
