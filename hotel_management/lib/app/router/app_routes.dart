import 'package:equatable/equatable.dart';
import 'package:hotel_management/features/authentication/presentation/bloc/auth_state.dart';
import 'package:hotel_management/shared/enums/user_role.dart';

/// Centralized route paths for HotelFlow.
abstract final class AppRoutes {
  static const String splash = '/';
  static const String login = '/login';
  static const String customerRegister = '/customer/register';
  static const String forgotPassword = '/forgot-password';

  // Customer routes
  static const String customerHome = '/customer/home';
  static const String customerMenu = '/customer/menu';
  static const String customerCart = '/customer/cart';
  static const String customerOrders = '/customer/orders';
  static const String customerPayment = '/customer/payment';
  static const String customerReceipts = '/customer/receipts';
  static const String customerProfile = '/customer/profile';
  static const String customerSupport = '/customer/support';

  // Hotel vendor routes
  static const String vendorDashboard = '/vendor/dashboard';
  static const String vendorMenuProducts = '/vendor/menu-products';
  static const String vendorTablesQr = '/vendor/tables-qr';
  static const String vendorOrders = '/vendor/orders';
  static const String vendorPayments = '/vendor/payments';
  static const String vendorReports = '/vendor/reports';
  static const String vendorSettings = '/vendor/settings';
  static const String vendorSupport = '/vendor/support';
  static const String vendorNotifications = '/vendor/notifications';
  static const String vendorTableAnalytics = '/vendor/table-analytics';
  static const String vendorWaiters = '/vendor/waiters';
  static const String vendorKhata = '/vendor/khata';
  static const String vendorGalla = '/vendor/galla';
  static const String vendorStaffPayroll = '/vendor/staff-payroll';
  static const String vendorGuestRecall = '/vendor/guest-recall';
  static const String vendorSubVendors = '/vendor/sub-vendors';
  static const String vendorStaffProfile = '/vendor/staff-profile';

  // Super Admin routes
  static const String adminDashboard = '/admin/dashboard';
  static const String adminHotels = '/admin/hotels';
  static const String adminOrders = '/admin/orders';
  static const String adminPaymentsSubscriptions =
      '/admin/payments-subscriptions';
  static const String adminSubscriptionPlans = '/admin/subscription-plans';
  static const String adminAuditLogs = '/admin/audit-logs';
  static const String adminSupport = '/admin/support';

  // QR ordering deep-link prefix: /qr/:hotelId/:tableId and masked session route /dine
  static const String qrPrefix = '/qr';
  static const String dineSession = '/dine';

  static bool isAuthRoute(String path) {
    return path == login || path == customerRegister || path == forgotPassword;
  }

  static bool isCustomerRoute(String path) => path.startsWith('/customer/');

  static bool isVendorRoute(String path) => path.startsWith('/vendor/');

  static bool isAdminRoute(String path) => path.startsWith('/admin/');

  static bool isQrRoute(String path) =>
      path == qrPrefix || path.startsWith('$qrPrefix/');

  static bool isDineRoute(String path) => path == dineSession;

  static String homeForRole(UserRole role) {
    return switch (role) {
      UserRole.customer => customerHome,
      UserRole.hotelVendor => vendorDashboard,
      UserRole.waiter => vendorDashboard,
      UserRole.kitchenStaff => vendorOrders,
      UserRole.superAdmin => adminDashboard,
    };
  }
}

/// Parsed QR table ordering deep-link parameters.
class QrDeepLinkData extends Equatable {
  const QrDeepLinkData({
    required this.hotelId,
    required this.tableId,
    this.publicToken,
  });

  final String hotelId;
  final String tableId;
  final String? publicToken;

  static QrDeepLinkData? tryParse(Uri uri) {
    if (!AppRoutes.isQrRoute(uri.path)) return null;

    // Support /qr/<hotelId>/<tableId>
    final segments = uri.pathSegments;
    if (segments.length >= 3 && segments[0] == 'qr') {
      final hotelId = segments[1].trim();
      final tableId = segments[2].trim();
      if (hotelId.isNotEmpty && tableId.isNotEmpty) {
        return QrDeepLinkData(hotelId: hotelId, tableId: tableId);
      }
    }

    // Support /qr/<publicToken> (opaque token from backend QR generator)
    if (segments.length == 2 && segments[0] == 'qr') {
      final token = segments[1].trim();
      if (token.isNotEmpty) {
        return QrDeepLinkData(
          hotelId: '',
          tableId: '',
          publicToken: token,
        );
      }
    }

    // Support /qr?hotelId=...&tableId=...
    final hotelId = uri.queryParameters['hotelId']?.trim() ?? '';
    final tableId = uri.queryParameters['tableId']?.trim() ?? '';
    if (hotelId.isNotEmpty && tableId.isNotEmpty) {
      return QrDeepLinkData(hotelId: hotelId, tableId: tableId);
    }

    return null;
  }

  @override
  List<Object?> get props => [hotelId, tableId, publicToken];
}

/// Pure, testable route guard resolving authentication & role redirects.
abstract final class AppRouteGuard {
  static String? resolveRedirect({
    required String location,
    required AuthState authState,
  }) {
    if (authState is AuthInitial) {
      return location == AppRoutes.splash ? null : AppRoutes.splash;
    }

    final isAuthenticated = authState is AuthAuthenticated;
    if (!isAuthenticated) {
      if (AppRoutes.isAuthRoute(location) ||
          AppRoutes.isQrRoute(location) ||
          AppRoutes.isDineRoute(location)) {
        return null;
      }
      return AppRoutes.login;
    }

    final userRole = authState.user.role;
    final roleHome = AppRoutes.homeForRole(userRole);

    if (location == AppRoutes.splash || AppRoutes.isAuthRoute(location)) {
      return roleHome;
    }

    if (AppRoutes.isCustomerRoute(location) && userRole != UserRole.customer) {
      return roleHome;
    }

    if (AppRoutes.isVendorRoute(location) && !userRole.isHotelPortalRole) {
      return roleHome;
    }

    if (AppRoutes.isAdminRoute(location) && userRole != UserRole.superAdmin) {
      return roleHome;
    }

    return null;
  }
}
