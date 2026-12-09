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

class AdminShell extends StatelessWidget {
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

  String get _title {
    final match = _destinations.where((d) => d.route == location).firstOrNull;
    return match?.label ?? 'Super Admin';
  }

  @override
  Widget build(BuildContext context) {
    final body = switch (location) {
      AppRoutes.adminHotels => const AdminHotelsPage(),
      AppRoutes.adminOrders => const AdminOrdersPage(),
      AppRoutes.adminPaymentsSubscriptions =>
        const AdminPaymentsSubscriptionsPage(),
      AppRoutes.adminSubscriptionPlans => const AdminPlansPage(),
      AppRoutes.adminAuditLogs => const AdminAuditLogsPage(),
      AppRoutes.adminSupport => const AdminSupportPage(),
      _ => const AdminDashboardPage(),
    };

    return BlocProvider<AdminDashboardCubit>(
      create: (_) => sl<AdminDashboardCubit>(),
      child: ResponsiveScaffold(
        title: _title,
        portalLabel: 'Super Admin',
        userName: user.fullName,
        userSubtitle: user.email,
        destinations: _destinations,
        selectedRoute: location,
        onSelectRoute: onNavigate,
        onLogout: onLogout,
        body: body,
      ),
    );
  }
}
