import 'package:flutter/material.dart';
import 'package:hotel_management/core/constants/app_constants.dart';
import 'package:hotel_management/core/responsive/responsive_breakpoints.dart';
import 'package:hotel_management/core/theme/app_colors.dart';
import 'package:hotel_management/core/theme/app_spacing.dart';
import 'package:hotel_management/core/widgets/animated_logout_button.dart';
import 'package:hotel_management/core/widgets/app_brand_icon.dart';
import 'package:hotel_management/core/widgets/app_status_badge.dart';
import 'package:hotel_management/core/widgets/app_svg_icon.dart';
import 'package:hotel_management/core/widgets/language_switcher.dart';

class ResponsiveNavDestination {
  const ResponsiveNavDestination({
    required this.route,
    required this.label,
    required this.icon,
    this.selectedIcon,
    this.svgAsset,
  });

  final String route;
  final String label;
  final IconData icon;
  final IconData? selectedIcon;
  final String? svgAsset;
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
        body: body,
      ),
      ScreenSize.tablet => _TabletScaffold(
        title: title,
        destinations: destinations,
        selectedIndex: _selectedIndex,
        onSelectRoute: onSelectRoute,
        onLogout: confirmLogout,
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

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      body: Row(
        children: [
          Container(
            width: 264,
            decoration: const BoxDecoration(
              color: AppColors.surface,
              border: Border(right: BorderSide(color: AppColors.border)),
              boxShadow: [
                BoxShadow(
                  color: Color(0x0D1E3A8A),
                  blurRadius: 20,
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
                            const AppBrandIcon(size: 36),
                            const SizedBox(width: AppSpacing.sm),
                            Expanded(
                              child: Text(
                                AppConstants.appName,
                                style: textTheme.titleLarge?.copyWith(
                                  color: AppColors.primary,
                                ),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: AppSpacing.sm),
                        AppStatusBadge(
                          label: portalLabel,
                          tone: AppStatusTone.info,
                        ),
                      ],
                    ),
                  ),
                  const Divider(height: 1),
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
                          padding: const EdgeInsets.only(
                            bottom: AppSpacing.xs,
                          ),
                          child: Container(
                            decoration: selected
                                ? BoxDecoration(
                                    gradient: AppColors.primaryGradient,
                                    borderRadius: BorderRadius.circular(
                                      AppSpacing.radiusMd,
                                    ),
                                    boxShadow: const [
                                      BoxShadow(
                                        color: Color(0x2E2447FF),
                                        blurRadius: 12,
                                        offset: Offset(0, 4),
                                      ),
                                    ],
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
                              selectedColor: Colors.white,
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
                                    ),
                              title: Text(
                                item.label,
                                style: TextStyle(
                                  fontWeight: selected
                                      ? FontWeight.w600
                                      : FontWeight.w500,
                                  color: selected
                                      ? Colors.white
                                      : AppColors.textPrimary,
                                ),
                                overflow: TextOverflow.ellipsis,
                              ),
                              onTap: () => onSelectRoute(item.route),
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                  const Divider(height: 1),
                  Padding(
                    padding: const EdgeInsets.all(AppSpacing.md),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                userName,
                                style: textTheme.titleSmall,
                                overflow: TextOverflow.ellipsis,
                              ),
                              Text(
                                userSubtitle,
                                style: textTheme.bodySmall,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ],
                          ),
                        ),
                        AnimatedLogoutButton(
                          tooltip: 'Logout & Exit',
                          onTap: onLogout,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          Expanded(
            child: Column(
              children: [
                AppBar(
                  title: Text(title),
                  actions: const [
                    Padding(
                      padding: EdgeInsets.only(right: AppSpacing.md),
                      child: Center(child: LanguageSwitcher()),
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

class _TabletScaffold extends StatelessWidget {
  const _TabletScaffold({
    required this.title,
    required this.destinations,
    required this.selectedIndex,
    required this.onSelectRoute,
    required this.onLogout,
    required this.body,
  });

  final String title;
  final List<ResponsiveNavDestination> destinations;
  final int selectedIndex;
  final ValueChanged<String> onSelectRoute;
  final VoidCallback onLogout;
  final Widget body;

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
                              icon: d.svgAsset != null
                                  ? AppSvgIcon(
                                      assetPath: d.svgAsset!,
                                      size: 26,
                                      selected: false,
                                    )
                                  : Icon(d.icon),
                              selectedIcon: d.svgAsset != null
                                  ? AppSvgIcon(
                                      assetPath: d.svgAsset!,
                                      size: 28,
                                      selected: true,
                                    )
                                  : Icon(d.selectedIcon ?? d.icon),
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
              child: SafeArea(
                child: Column(
                  children: [
                    ListTile(
                      leading: const AppBrandIcon(size: 36),
                      title: Text(
                        userName,
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      subtitle: Text('$portalLabel • $userSubtitle'),
                    ),
                    const Divider(),
                    Expanded(
                      child: ListView(
                        children: [
                          for (final item in destinations)
                            ListTile(
                              leading: item.svgAsset != null
                                  ? AppSvgIcon(
                                      assetPath: item.svgAsset!,
                                      size: 26,
                                      selected: item.route == selectedRoute,
                                    )
                                  : Icon(item.icon),
                              title: Text(item.label),
                              selected: item.route == selectedRoute,
                              onTap: () {
                                Navigator.of(context).pop();
                                onSelectRoute(item.route);
                              },
                            ),
                        ],
                      ),
                    ),
                    const Divider(),
                    Padding(
                      padding: const EdgeInsets.all(AppSpacing.md),
                      child: AnimatedLogoutButton(
                        compact: false,
                        tooltip: 'Logout & Exit',
                        onTap: () {
                          Navigator.of(context).pop();
                          onLogout();
                        },
                      ),
                    ),
                  ],
                ),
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
                icon: item.svgAsset != null
                    ? AppSvgIcon(
                        assetPath: item.svgAsset!,
                        size: 24,
                        selected: false,
                      )
                    : Icon(item.icon),
                selectedIcon: item.svgAsset != null
                    ? AppSvgIcon(
                        assetPath: item.svgAsset!,
                        size: 26,
                        selected: true,
                      )
                    : Icon(item.selectedIcon ?? item.icon),
                label: item.label,
              ),
            )
            .toList(),
      ),
    );
  }
}
