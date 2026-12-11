import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:hotel_management/app/di/injection_container.dart';
import 'package:hotel_management/app/router/app_routes.dart';
import 'package:hotel_management/core/responsive/responsive_scaffold.dart';
import 'package:hotel_management/features/admin/presentation/bloc/admin_dashboard_cubit.dart';
import 'package:hotel_management/features/admin/presentation/pages/admin_audit_logs_page.dart';
import 'package:hotel_management/features/admin/presentation/pages/admin_dashboard_page.dart';
import 'package:hotel_management/features/admin/presentation/pages/admin_hotels_page.dart';
import 'package:hotel_management/features/admin/presentation/pages/admin_orders_page.dart';
import 'package:hotel_management/features/admin/presentation/pages/admin_payments_subscriptions_page.dart';
import 'package:hotel_management/features/admin/presentation/pages/admin_plans_page.dart';
import 'package:hotel_management/features/admin/presentation/pages/admin_support_page.dart';
import 'package:hotel_management/features/authentication/domain/entities/auth_user.dart';

class AdminShell extends StatefulWidget {
  const AdminShell({
    required this.location,
    required this.user,
    required this.onNavigate,
    required this.onLogout,
    super.key,
  });

  final String location;
  final AuthUser user;
  final ValueChanged<String> onNavigate;
  final VoidCallback onLogout;

  static const List<ResponsiveNavDestination> _destinations = [
    ResponsiveNavDestination(
      route: AppRoutes.adminDashboard,
      label: 'Dashboard',
      icon: Icons.dashboard_outlined,
      selectedIcon: Icons.dashboard,
      svgAsset: 'assets/icons/nav_dashboard.svg',
    ),
    ResponsiveNavDestination(
      route: AppRoutes.adminHotels,
      label: 'Hotels',
      icon: Icons.apartment_outlined,
      selectedIcon: Icons.apartment,
      svgAsset: 'assets/icons/nav_hotels.svg',
    ),
    ResponsiveNavDestination(
      route: AppRoutes.adminOrders,
      label: 'All Orders',
      icon: Icons.receipt_long_outlined,
      selectedIcon: Icons.receipt_long,
      svgAsset: 'assets/icons/nav_orders.svg',
    ),
    ResponsiveNavDestination(
      route: AppRoutes.adminPaymentsSubscriptions,
      label: 'Payments & Plans',
      icon: Icons.payments_outlined,
      selectedIcon: Icons.payments,
      svgAsset: 'assets/icons/nav_payments.svg',
    ),
    ResponsiveNavDestination(
      route: AppRoutes.adminAuditLogs,
      label: 'Audit Logs',
      icon: Icons.history_outlined,
      selectedIcon: Icons.history,
      svgAsset: 'assets/icons/nav_audit.svg',
    ),
    ResponsiveNavDestination(
      route: AppRoutes.adminSupport,
      label: 'Support & Chat',
      icon: Icons.support_agent_outlined,
      selectedIcon: Icons.support_agent,
      svgAsset: 'assets/icons/nav_support.svg',
    ),
  ];

  @override
  State<AdminShell> createState() => _AdminShellState();
}

class _AdminShellState extends State<AdminShell> {
  late final AdminDashboardCubit _dashboardCubit;
  final List<String> _tabRoutes = [
    AppRoutes.adminDashboard,
    AppRoutes.adminHotels,
    AppRoutes.adminOrders,
    AppRoutes.adminPaymentsSubscriptions,
    AppRoutes.adminSubscriptionPlans,
    AppRoutes.adminAuditLogs,
    AppRoutes.adminSupport,
  ];
  final Set<String> _visitedRoutes = {AppRoutes.adminDashboard};

  @override
  void initState() {
    super.initState();
    _dashboardCubit = sl<AdminDashboardCubit>();
    _visitedRoutes.add(_normalizedRoute(widget.location));
  }

  @override
  void didUpdateWidget(covariant AdminShell oldWidget) {
    super.didUpdateWidget(oldWidget);
    _visitedRoutes.add(_normalizedRoute(widget.location));
  }

  @override
  void dispose() {
    _dashboardCubit.close();
    super.dispose();
  }

  String _normalizedRoute(String location) {
    return _tabRoutes.contains(location) ? location : AppRoutes.adminDashboard;
  }

  String get _title {
    final match = AdminShell._destinations
        .where((d) => d.route == widget.location)
        .firstOrNull;
    return match?.label ?? 'Super Admin';
  }

  Widget _buildTabPage(String route) {
    return switch (route) {
      AppRoutes.adminHotels => const AdminHotelsPage(),
      AppRoutes.adminOrders => const AdminOrdersPage(),
      AppRoutes.adminPaymentsSubscriptions =>
        const AdminPaymentsSubscriptionsPage(),
      AppRoutes.adminSubscriptionPlans => const AdminPlansPage(),
      AppRoutes.adminAuditLogs => const AdminAuditLogsPage(),
      AppRoutes.adminSupport => const AdminSupportPage(),
      _ => const AdminDashboardPage(),
    };
  }

  @override
  Widget build(BuildContext context) {
    final currentRoute = _normalizedRoute(widget.location);
    final currentIndex = _tabRoutes.indexOf(currentRoute);

    return BlocProvider<AdminDashboardCubit>.value(
      value: _dashboardCubit,
      child: ResponsiveScaffold(
        title: _title,
        portalLabel: 'Super Admin',
        userName: widget.user.fullName,
        userSubtitle: widget.user.email,
        destinations: AdminShell._destinations,
        selectedRoute: widget.location,
        onSelectRoute: widget.onNavigate,
        onLogout: widget.onLogout,
        body: IndexedStack(
          index: currentIndex < 0 ? 0 : currentIndex,
          children: _tabRoutes
              .map(
                (route) => _visitedRoutes.contains(route)
                    ? _buildTabPage(route)
                    : const SizedBox.shrink(),
              )
              .toList(),
        ),
      ),
    );
  }
}
