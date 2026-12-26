import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:hotel_management/app/di/injection_container.dart';
import 'package:hotel_management/app/router/app_routes.dart';
import 'package:hotel_management/core/responsive/responsive_scaffold.dart';
import 'package:hotel_management/core/services/realtime_socket_service.dart';
import 'package:hotel_management/core/services/voice_alert_service.dart';
import 'package:hotel_management/core/theme/app_colors.dart';
import 'package:hotel_management/features/authentication/domain/entities/auth_user.dart';
import 'package:hotel_management/features/hotel_vendor/dashboard/presentation/bloc/vendor_dashboard_cubit.dart';
import 'package:hotel_management/features/hotel_vendor/dashboard/presentation/pages/vendor_dashboard_page.dart';
import 'package:hotel_management/features/hotel_vendor/galla/presentation/pages/vendor_galla_page.dart';
import 'package:hotel_management/features/hotel_vendor/guest_recall/presentation/pages/vendor_guest_recall_page.dart';
import 'package:hotel_management/features/hotel_vendor/khata/presentation/pages/vendor_khata_page.dart';
import 'package:hotel_management/features/hotel_vendor/staff_payroll/presentation/pages/vendor_staff_payroll_page.dart';
import 'package:hotel_management/features/hotel_vendor/menu_products/presentation/pages/vendor_menu_products_page.dart';
import 'package:hotel_management/features/hotel_vendor/notifications/presentation/bloc/vendor_notifications_cubit.dart';
import 'package:hotel_management/features/hotel_vendor/notifications/presentation/pages/vendor_notifications_page.dart';
import 'package:hotel_management/features/hotel_vendor/orders/presentation/pages/vendor_orders_page.dart';
import 'package:hotel_management/features/hotel_vendor/payments/presentation/pages/vendor_payments_page.dart';
import 'package:hotel_management/features/hotel_vendor/reports/presentation/pages/vendor_reports_page.dart';
import 'package:hotel_management/features/hotel_vendor/settings/presentation/pages/vendor_settings_page.dart';
import 'package:hotel_management/features/hotel_vendor/sub_vendors/presentation/pages/vendor_sub_vendors_page.dart';
import 'package:hotel_management/features/hotel_vendor/support/presentation/pages/vendor_support_page.dart';
import 'package:hotel_management/features/hotel_vendor/tables_qr/presentation/pages/vendor_table_analytics_page.dart';
import 'package:hotel_management/features/hotel_vendor/tables_qr/presentation/pages/vendor_tables_qr_page.dart';
import 'package:hotel_management/features/hotel_vendor/waiters/presentation/pages/staff_profile_page.dart';
import 'package:hotel_management/features/hotel_vendor/waiters/presentation/pages/vendor_waiters_page.dart';
import 'package:hotel_management/features/hotel_vendor/waiters/presentation/pages/waiter_dashboard_page.dart';
import 'package:hotel_management/shared/enums/user_role.dart';

/// Adaptive navigation shell for the Hotel Vendor portal with global live
/// Socket.IO order sound/voice ring and live pending order badge on the drawer.
class VendorShell extends StatefulWidget {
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

  static const List<ResponsiveNavDestination> _baseDestinations = [
    ResponsiveNavDestination(
      route: AppRoutes.vendorDashboard,
      label: 'Dashboard',
      icon: Icons.dashboard_outlined,
      selectedIcon: Icons.dashboard,
      svgAsset: 'assets/icons/nav_dashboard.svg',
    ),
    ResponsiveNavDestination(
      route: AppRoutes.vendorMenuProducts,
      label: 'Menu',
      icon: Icons.restaurant_menu_outlined,
      selectedIcon: Icons.restaurant_menu,
      svgAsset: 'assets/icons/nav_menu.svg',
    ),
    ResponsiveNavDestination(
      route: AppRoutes.vendorTablesQr,
      label: 'Tables & QR',
      icon: Icons.qr_code_2_outlined,
      selectedIcon: Icons.qr_code_2,
      svgAsset: 'assets/icons/nav_qr.svg',
    ),
    ResponsiveNavDestination(
      route: AppRoutes.vendorOrders,
      label: 'Orders',
      icon: Icons.kitchen_outlined,
      selectedIcon: Icons.kitchen,
      svgAsset: 'assets/icons/nav_orders.svg',
    ),
    ResponsiveNavDestination(
      route: AppRoutes.vendorPayments,
      label: 'Payments',
      icon: Icons.account_balance_wallet_outlined,
      selectedIcon: Icons.account_balance_wallet,
      svgAsset: 'assets/icons/nav_payments.svg',
    ),
    ResponsiveNavDestination(
      route: AppRoutes.vendorReports,
      label: 'Reports',
      icon: Icons.bar_chart_outlined,
      selectedIcon: Icons.bar_chart,
      svgAsset: 'assets/icons/nav_reports.svg',
    ),
    ResponsiveNavDestination(
      route: AppRoutes.vendorSettings,
      label: 'Settings',
      icon: Icons.settings_outlined,
      selectedIcon: Icons.settings,
      svgAsset: 'assets/icons/nav_settings.svg',
    ),
    ResponsiveNavDestination(
      route: AppRoutes.vendorSupport,
      label: 'Support & Policies',
      icon: Icons.support_agent_outlined,
      selectedIcon: Icons.support_agent,
      svgAsset: 'assets/icons/nav_support.svg',
    ),
    ResponsiveNavDestination(
      route: AppRoutes.vendorNotifications,
      label: 'Alerts',
      icon: Icons.notifications_outlined,
      selectedIcon: Icons.notifications,
      svgAsset: 'assets/icons/nav_alerts.svg',
    ),
    ResponsiveNavDestination(
      route: AppRoutes.vendorTableAnalytics,
      label: 'Table Earnings',
      icon: Icons.table_restaurant_outlined,
      selectedIcon: Icons.table_restaurant,
      svgAsset: 'assets/icons/nav_tables.svg',
    ),
    ResponsiveNavDestination(
      route: AppRoutes.vendorWaiters,
      label: 'Waiters',
      icon: Icons.badge_outlined,
      selectedIcon: Icons.badge,
    ),
    ResponsiveNavDestination(
      route: AppRoutes.vendorKhata,
      label: 'Khata / Udhar',
      icon: Icons.menu_book_outlined,
      selectedIcon: Icons.menu_book_rounded,
    ),
    ResponsiveNavDestination(
      route: AppRoutes.vendorGalla,
      label: 'Galla & Profit',
      icon: Icons.savings_outlined,
      selectedIcon: Icons.savings_rounded,
    ),
    ResponsiveNavDestination(
      route: AppRoutes.vendorStaffPayroll,
      label: 'Staff Pagar',
      icon: Icons.event_available_outlined,
      selectedIcon: Icons.event_available_rounded,
    ),
    ResponsiveNavDestination(
      route: AppRoutes.vendorGuestRecall,
      label: 'Guest Recall',
      icon: Icons.campaign_outlined,
      selectedIcon: Icons.campaign_rounded,
    ),
    ResponsiveNavDestination(
      route: AppRoutes.vendorSubVendors,
      label: 'Sub-Vendors',
      icon: Icons.manage_accounts_outlined,
      selectedIcon: Icons.manage_accounts_rounded,
    ),
    ResponsiveNavDestination(
      route: AppRoutes.vendorStaffProfile,
      label: 'My Profile',
      icon: Icons.account_circle_outlined,
      selectedIcon: Icons.account_circle,
    ),
  ];

  @override
  State<VendorShell> createState() => _VendorShellState();
}

class _VendorShellState extends State<VendorShell> {
  int _pendingOrdersCount = 0;
  bool _soundArmed = true;
  StreamSubscription<Map<String, dynamic>>? _pendingSub;
  StreamSubscription<Map<String, dynamic>>? _orderCreatedSub;
  StreamSubscription<Map<String, dynamic>>? _waiterCallSub;

  @override
  void initState() {
    super.initState();
    _initRealtimeSocket();
  }

  void _initRealtimeSocket() {
    RealtimeSocketService.connect(hotelId: widget.user.hotelId);

    _pendingSub = RealtimeSocketService.pendingOrderCountUpdates.listen((data) {
      final eventHotelId = data['hotelId']?.toString();
      if (widget.user.hotelId != null &&
          eventHotelId != null &&
          eventHotelId != widget.user.hotelId) {
        return;
      }
      final count = (data['pendingCount'] as num?)?.toInt();
      if (count != null && mounted) {
        setState(() => _pendingOrdersCount = count);
      }
    });

    _orderCreatedSub = RealtimeSocketService.orderCreated.listen((event) async {
      final eventHotelId = event['hotelId']?.toString();
      if (widget.user.hotelId != null &&
          eventHotelId != null &&
          eventHotelId != widget.user.hotelId) {
        return;
      }
      if (widget.user.role == UserRole.waiter) {
        final assignedUserId = event['waiterUserId']?.toString();
        if (assignedUserId == null || assignedUserId != widget.user.id) {
          return;
        }
      }
      final orderId = event['orderId']?.toString() ?? '';
      final orderNumber = event['orderNumber']?.toString() ?? 'New';
      final tableNumber = event['tableNumber']?.toString();
      final tableText = (tableNumber != null && tableNumber.isNotEmpty)
          ? 'Table $tableNumber'
          : 'Counter';
      final speech =
          event['voiceAnnouncement']?.toString() ??
          'New order $orderNumber for $tableText';

      if (_soundArmed) {
        await VoiceAlertService.playRingAndAnnounce(
          orderId: orderId,
          message: speech,
        );
      }

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          duration: const Duration(seconds: 6),
          backgroundColor: AppColors.primaryDark,
          content: Row(
            children: [
              const Icon(Icons.notifications_active, color: Colors.white),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'New Order #$orderNumber ($tableText)',
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          action: SnackBarAction(
            label: 'VIEW',
            textColor: Colors.amberAccent,
            onPressed: () => widget.onNavigate(AppRoutes.vendorOrders),
          ),
        ),
      );
    });

    _waiterCallSub = RealtimeSocketService.tableCallWaiter.listen((
      event,
    ) async {
      final eventHotelId = event['hotelId']?.toString();
      if (widget.user.hotelId != null &&
          eventHotelId != null &&
          eventHotelId != widget.user.hotelId) {
        return;
      }
      final tableNum = event['tableNumber']?.toString() ?? '-';
      final label = event['label']?.toString() ?? 'Assistance Needed';
      final speech =
          event['voiceAnnouncement']?.toString() ??
          'Attention! Table $tableNum requested $label.';
      if (_soundArmed) {
        await VoiceAlertService.announceNewOrder(speech);
      }
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          duration: const Duration(seconds: 7),
          backgroundColor: const Color(0xFFD97706),
          content: Row(
            children: [
              const Icon(Icons.room_service_rounded, color: Colors.white),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Table $tableNum Alert: $label',
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    });
  }

  @override
  void dispose() {
    _pendingSub?.cancel();
    _orderCreatedSub?.cancel();
    _waiterCallSub?.cancel();
    super.dispose();
  }

  String get _title {
    final match = VendorShell._baseDestinations
        .where((d) => d.route == widget.location)
        .firstOrNull;
    return match?.label ?? 'Dashboard';
  }

  List<ResponsiveNavDestination> get _destinationsWithBadges {
    final role = widget.user.role;
    final filtered = VendorShell._baseDestinations.where((d) {
      if (role == UserRole.waiter) {
        return d.route == AppRoutes.vendorDashboard ||
            d.route == AppRoutes.vendorOrders ||
            d.route == AppRoutes.vendorStaffProfile;
      }
      if (role == UserRole.kitchenStaff) {
        return d.route == AppRoutes.vendorOrders ||
            d.route == AppRoutes.vendorStaffProfile;
      }
      if (d.route == AppRoutes.vendorStaffProfile) return false;
      return widget.user.canView(_moduleKeyForRoute(d.route));
    });

    return filtered.map((d) {
      if (d.route == AppRoutes.vendorOrders) {
        return ResponsiveNavDestination(
          route: d.route,
          label: role == UserRole.kitchenStaff
              ? 'Kitchen Queue'
              : role == UserRole.waiter
              ? 'My Orders'
              : d.label,
          icon: d.icon,
          selectedIcon: d.selectedIcon,
          svgAsset: d.svgAsset,
          badgeCount: role == UserRole.waiter ? 0 : _pendingOrdersCount,
        );
      }
      return d;
    }).toList();
  }

  String _moduleKeyForRoute(String route) {
    return switch (route) {
      AppRoutes.vendorMenuProducts => 'menu',
      AppRoutes.vendorTablesQr => 'tables',
      AppRoutes.vendorOrders => 'orders',
      AppRoutes.vendorPayments => 'payments',
      AppRoutes.vendorReports => 'reports',
      AppRoutes.vendorSettings => 'settings',
      AppRoutes.vendorSupport => 'support',
      AppRoutes.vendorNotifications => 'notifications',
      AppRoutes.vendorTableAnalytics => 'tableAnalytics',
      AppRoutes.vendorWaiters => 'waiters',
      AppRoutes.vendorKhata => 'khata',
      AppRoutes.vendorGalla => 'galla',
      AppRoutes.vendorStaffPayroll => 'staffPayroll',
      AppRoutes.vendorGuestRecall => 'guestRecall',
      AppRoutes.vendorSubVendors => 'subVendors',
      _ => 'dashboard',
    };
  }

  @override
  Widget build(BuildContext context) {
    final role = widget.user.role;
    final Widget body;
    if (role == UserRole.kitchenStaff) {
      body = widget.location == AppRoutes.vendorStaffProfile
          ? StaffProfilePage(user: widget.user)
          : VendorOrdersPage(userRole: role, currentUserId: widget.user.id);
    } else if (role == UserRole.waiter) {
      final effectiveLocation =
          (role == UserRole.hotelVendor &&
                  !widget.user.canView(_moduleKeyForRoute(widget.location)) &&
                  _destinationsWithBadges.isNotEmpty)
              ? _destinationsWithBadges.first.route
              : widget.location;

      body = switch (effectiveLocation) {
        AppRoutes.vendorOrders => VendorOrdersPage(
          userRole: role,
          currentUserId: widget.user.id,
        ),
        AppRoutes.vendorStaffProfile => StaffProfilePage(user: widget.user),
        _ => WaiterDashboardPage(
          user: widget.user,
          onNavigate: widget.onNavigate,
        ),
      };
    } else {
      final effectiveLocation =
          (role == UserRole.hotelVendor &&
                  !widget.user.canView(_moduleKeyForRoute(widget.location)) &&
                  _destinationsWithBadges.isNotEmpty)
              ? _destinationsWithBadges.first.route
              : widget.location;

      body = switch (effectiveLocation) {
        AppRoutes.vendorMenuProducts => VendorMenuProductsPage(
          canAdd: widget.user.canAdd('menu'),
          canEdit: widget.user.canEdit('menu'),
          canDelete: widget.user.canDelete('menu'),
        ),
        AppRoutes.vendorTablesQr => const VendorTablesQrPage(),
        AppRoutes.vendorOrders => VendorOrdersPage(
          userRole: role,
          currentUserId: widget.user.id,
        ),
        AppRoutes.vendorPayments => const VendorPaymentsPage(),
        AppRoutes.vendorReports => const VendorReportsPage(),
        AppRoutes.vendorSettings => VendorSettingsPage(
          user: widget.user,
          onLogout: widget.onLogout,
        ),
        AppRoutes.vendorSupport => const VendorSupportPage(),
        AppRoutes.vendorNotifications => const VendorNotificationsPage(),
        AppRoutes.vendorTableAnalytics => const VendorTableAnalyticsPage(),
        AppRoutes.vendorWaiters => const VendorWaitersPage(),
        AppRoutes.vendorKhata => const VendorKhataPage(),
        AppRoutes.vendorGalla => const VendorGallaPage(),
        AppRoutes.vendorStaffPayroll => const VendorStaffPayrollPage(),
        AppRoutes.vendorGuestRecall => const VendorGuestRecallPage(),
        AppRoutes.vendorSubVendors => VendorSubVendorsPage(user: widget.user),
        AppRoutes.vendorStaffProfile => StaffProfilePage(user: widget.user),
        _ => VendorDashboardPage(
          user: widget.user,
          onNavigate: widget.onNavigate,
        ),
      };
    }

    final portalLabel = switch (role) {
      UserRole.waiter => 'Waiter Portal',
      UserRole.kitchenStaff => 'Kitchen Display',
      _ => 'Hotel Vendor',
    };

    return Listener(
      onPointerDown: (_) => VoiceAlertService.unlockAudio(),
      child: MultiBlocProvider(
        providers: [
          BlocProvider<VendorDashboardCubit>(
            create: (_) {
              final cubit = sl<VendorDashboardCubit>();
              if (role == UserRole.hotelVendor || role == UserRole.superAdmin) {
                cubit.loadDashboard();
              }
              return cubit;
            },
          ),
          BlocProvider<VendorNotificationsCubit>(
            create: (_) => sl<VendorNotificationsCubit>(),
          ),
        ],
        child: ResponsiveScaffold(
          title: _title,
          portalLabel: portalLabel,
          userName: widget.user.hotelName ?? widget.user.fullName,
          userSubtitle: widget.user.email,
          destinations: _destinationsWithBadges,
          selectedRoute: widget.location,
          onSelectRoute: widget.onNavigate,
          onLogout: widget.onLogout,
          extraActions: [
            Padding(
              padding: const EdgeInsets.only(right: 4),
              child: TextButton.icon(
                style: TextButton.styleFrom(
                  backgroundColor: _soundArmed
                      ? const Color(0xFFECFDF5)
                      : const Color(0xFFFFFBEB),
                  foregroundColor: _soundArmed
                      ? const Color(0xFF047857)
                      : const Color(0xFFB45309),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
                onPressed: () async {
                  setState(() => _soundArmed = true);
                  VoiceAlertService.voiceEnabled = true;
                  await VoiceAlertService.playTestBell();
                  if (!context.mounted) return;
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      duration: Duration(seconds: 2),
                      content: Text('Order Bell Ring active & tested!'),
                    ),
                  );
                },
                icon: Icon(
                  _soundArmed
                      ? Icons.notifications_active_rounded
                      : Icons.volume_up_rounded,
                  size: 18,
                ),
                label: Text(
                  _soundArmed ? 'Bell Active' : 'Enable Sound',
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 12,
                  ),
                ),
              ),
            ),
          ],
          body: body,
        ),
      ),
    );
  }
}
