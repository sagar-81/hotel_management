import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:hotel_management/app/di/injection_container.dart';
import 'package:hotel_management/app/router/app_routes.dart';
import 'package:hotel_management/core/responsive/responsive_scaffold.dart';
import 'package:hotel_management/features/authentication/domain/entities/auth_user.dart';
import 'package:hotel_management/features/hotel_vendor/dashboard/presentation/bloc/vendor_dashboard_cubit.dart';
import 'package:hotel_management/features/hotel_vendor/notifications/presentation/bloc/vendor_notifications_cubit.dart';
import 'package:hotel_management/features/hotel_vendor/notifications/presentation/pages/vendor_notifications_page.dart';
import 'package:hotel_management/features/hotel_vendor/dashboard/presentation/pages/vendor_dashboard_page.dart';
import 'package:hotel_management/features/hotel_vendor/menu_products/presentation/pages/vendor_menu_products_page.dart';
import 'package:hotel_management/features/hotel_vendor/orders/presentation/pages/vendor_orders_page.dart';
import 'package:hotel_management/features/hotel_vendor/payments/presentation/pages/vendor_payments_page.dart';
import 'package:hotel_management/features/hotel_vendor/reports/presentation/pages/vendor_reports_page.dart';
import 'package:hotel_management/features/hotel_vendor/settings/presentation/pages/vendor_settings_page.dart';
import 'package:hotel_management/features/hotel_vendor/support/presentation/pages/vendor_support_page.dart';
import 'package:hotel_management/features/hotel_vendor/tables_qr/presentation/pages/vendor_table_analytics_page.dart';
import 'package:hotel_management/features/hotel_vendor/tables_qr/presentation/pages/vendor_tables_qr_page.dart';

/// Adaptive navigation shell for the Hotel Vendor portal.
class VendorShell extends StatelessWidget {
  const VendorShell({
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
      route: AppRoutes.vendorDashboard,
      label: 'Dashboard',
      icon: Icons.dashboard_outlined,
      selectedIcon: Icons.dashboard,
    ),
    ResponsiveNavDestination(
      route: AppRoutes.vendorMenuProducts,
      label: 'Menu',
      icon: Icons.restaurant_menu_outlined,
      selectedIcon: Icons.restaurant_menu,
    ),
    ResponsiveNavDestination(
      route: AppRoutes.vendorTablesQr,
      label: 'Tables & QR',
      icon: Icons.qr_code_2_outlined,
      selectedIcon: Icons.qr_code_2,
    ),
    ResponsiveNavDestination(
      route: AppRoutes.vendorOrders,
      label: 'Orders',
      icon: Icons.kitchen_outlined,
      selectedIcon: Icons.kitchen,
    ),
    ResponsiveNavDestination(
      route: AppRoutes.vendorPayments,
      label: 'Payments',
      icon: Icons.account_balance_wallet_outlined,
      selectedIcon: Icons.account_balance_wallet,
    ),
    ResponsiveNavDestination(
      route: AppRoutes.vendorReports,
      label: 'Reports',
      icon: Icons.bar_chart_outlined,
      selectedIcon: Icons.bar_chart,
    ),
    ResponsiveNavDestination(
      route: AppRoutes.vendorSettings,
      label: 'Settings',
      icon: Icons.settings_outlined,
      selectedIcon: Icons.settings,
    ),
    ResponsiveNavDestination(
      route: AppRoutes.vendorSupport,
      label: 'Support & Policies',
      icon: Icons.support_agent_outlined,
      selectedIcon: Icons.support_agent,
    ),
    ResponsiveNavDestination(
      route: AppRoutes.vendorNotifications,
      label: 'Alerts',
      icon: Icons.notifications_outlined,
      selectedIcon: Icons.notifications,
    ),
    ResponsiveNavDestination(
      route: AppRoutes.vendorTableAnalytics,
      label: 'Table Earnings',
      icon: Icons.table_restaurant_outlined,
      selectedIcon: Icons.table_restaurant,
    ),
  ];

  String get _title {
    final match = _destinations.where((d) => d.route == location).firstOrNull;
    return match?.label ?? 'Dashboard';
  }

  @override
  Widget build(BuildContext context) {
    final body = switch (location) {
      AppRoutes.vendorMenuProducts => const VendorMenuProductsPage(),
      AppRoutes.vendorTablesQr => const VendorTablesQrPage(),
      AppRoutes.vendorOrders => const VendorOrdersPage(),
      AppRoutes.vendorPayments => const VendorPaymentsPage(),
      AppRoutes.vendorReports => const VendorReportsPage(),
      AppRoutes.vendorSettings => VendorSettingsPage(
        user: user,
        onLogout: onLogout,
      ),
      AppRoutes.vendorSupport => const VendorSupportPage(),
      AppRoutes.vendorNotifications => const VendorNotificationsPage(),
      AppRoutes.vendorTableAnalytics => const VendorTableAnalyticsPage(),
      _ => VendorDashboardPage(user: user, onNavigate: onNavigate),
    };

    return MultiBlocProvider(
      providers: [
        BlocProvider<VendorDashboardCubit>(
          create: (_) => sl<VendorDashboardCubit>()..loadDashboard(),
        ),
        BlocProvider<VendorNotificationsCubit>(
          create: (_) => sl<VendorNotificationsCubit>(),
        ),
      ],
      child: ResponsiveScaffold(
        title: _title,
        portalLabel: 'Hotel Vendor',
        userName: user.hotelName ?? user.fullName,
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
