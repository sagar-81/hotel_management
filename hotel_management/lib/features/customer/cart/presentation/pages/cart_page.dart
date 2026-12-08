import 'package:flutter/material.dart';
import 'package:hotel_management/app/router/app_routes.dart';
import 'package:hotel_management/core/widgets/app_state_view.dart';

/// Customer cart placeholder screen.
class CartPage extends StatelessWidget {
  const CartPage({required this.onNavigate, super.key});

  final ValueChanged<String> onNavigate;

  @override
  Widget build(BuildContext context) {
    return AppEmptyState(
      icon: Icons.shopping_cart_outlined,
      title: 'Your cart is empty',
      message:
          'Add dishes or room-service items from a hotel menu to start an order.',
      actionLabel: 'Browse Menu',
      onAction: () => onNavigate(AppRoutes.customerMenu),
    );
  }
}
