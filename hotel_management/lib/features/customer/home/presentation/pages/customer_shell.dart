import 'package:flutter/material.dart';
import 'package:hotel_management/app/router/app_routes.dart';
import 'package:hotel_management/core/responsive/responsive_scaffold.dart';
import 'package:hotel_management/features/authentication/domain/entities/auth_user.dart';
import 'package:hotel_management/features/customer/cart/presentation/pages/cart_page.dart';
import 'package:hotel_management/features/customer/home/presentation/pages/customer_home_page.dart';
import 'package:hotel_management/features/customer/hotel_menu/presentation/pages/hotel_menu_page.dart';
import 'package:hotel_management/features/customer/orders/presentation/pages/customer_orders_page.dart';
import 'package:hotel_management/features/customer/payment/presentation/pages/payment_page.dart';
import 'package:hotel_management/features/customer/profile/presentation/pages/customer_profile_page.dart';
import 'package:hotel_management/features/customer/receipts/presentation/pages/receipts_page.dart';
import 'package:hotel_management/features/customer/support/presentation/pages/customer_support_page.dart';

/// Adaptive navigation shell for the Customer portal.
class CustomerShell extends StatelessWidget {
  const CustomerShell({
    required this.location,
    required this.user,
    required this.onNavigate,
    required this.onLogout,
    super.key,
    this.qrData,
  });

  final String location;
  final AuthUser user;
  final QrDeepLinkData? qrData;
  final ValueChanged<String> onNavigate;
  final VoidCallback onLogout;

  static const List<ResponsiveNavDestination> _destinations = [
    ResponsiveNavDestination(
      route: AppRoutes.customerHome,
      label: 'Home',
      icon: Icons.home_outlined,
      selectedIcon: Icons.home,
      svgAsset: 'assets/icons/nav_home.svg',
    ),
    ResponsiveNavDestination(
      route: AppRoutes.customerMenu,
      label: 'Menu',
      icon: Icons.restaurant_menu_outlined,
      selectedIcon: Icons.restaurant_menu,
      svgAsset: 'assets/icons/nav_menu.svg',
    ),
    ResponsiveNavDestination(
      route: AppRoutes.customerCart,
      label: 'Cart',
      icon: Icons.shopping_cart_outlined,
      selectedIcon: Icons.shopping_cart,
      svgAsset: 'assets/icons/nav_cart.svg',
    ),
    ResponsiveNavDestination(
      route: AppRoutes.customerOrders,
      label: 'Orders',
      icon: Icons.receipt_long_outlined,
      selectedIcon: Icons.receipt_long,
      svgAsset: 'assets/icons/nav_orders.svg',
    ),
    ResponsiveNavDestination(
      route: AppRoutes.customerProfile,
      label: 'Profile',
      icon: Icons.person_outline,
      selectedIcon: Icons.person,
      svgAsset: 'assets/icons/nav_profile.svg',
    ),
    ResponsiveNavDestination(
      route: AppRoutes.customerSupport,
      label: 'Help & Support',
      icon: Icons.support_agent_outlined,
      selectedIcon: Icons.support_agent,
      svgAsset: 'assets/icons/nav_support.svg',
    ),
  ];

  String get _effectiveRoute {
    if (location == AppRoutes.customerPayment ||
        location == AppRoutes.customerReceipts) {
      return AppRoutes.customerProfile;
    }
    return location;
  }

  String get _title {
    return switch (location) {
      AppRoutes.customerMenu => 'Hotel Menu',
      AppRoutes.customerCart => 'Cart',
      AppRoutes.customerOrders => 'My Orders',
      AppRoutes.customerPayment => 'Payments',
      AppRoutes.customerReceipts => 'Receipts',
      AppRoutes.customerProfile => 'Profile',
      AppRoutes.customerSupport => 'Help & Support',
      _ => 'HotelFlow',
    };
  }

  @override
  Widget build(BuildContext context) {
    final body = switch (location) {
      AppRoutes.customerMenu => HotelMenuPage(
        qrData: qrData,
        onNavigate: onNavigate,
      ),
      AppRoutes.customerCart => CartPage(onNavigate: onNavigate),
      AppRoutes.customerOrders => CustomerOrdersPage(onNavigate: onNavigate),
      AppRoutes.customerPayment => const PaymentPage(),
      AppRoutes.customerReceipts => const ReceiptsPage(),
      AppRoutes.customerSupport => const CustomerSupportPage(),
      AppRoutes.customerProfile => CustomerProfilePage(
        user: user,
        onNavigate: onNavigate,
        onLogout: onLogout,
      ),
      _ => CustomerHomePage(user: user, qrData: qrData, onNavigate: onNavigate),
    };

    return ResponsiveScaffold(
      title: _title,
      portalLabel: 'Customer Portal',
      userName: user.fullName,
      userSubtitle: user.email,
      destinations: _destinations,
      selectedRoute: _effectiveRoute,
      onSelectRoute: onNavigate,
      onLogout: onLogout,
      body: body,
    );
  }
}
