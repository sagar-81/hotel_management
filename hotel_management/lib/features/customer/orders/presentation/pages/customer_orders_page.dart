import 'package:flutter/material.dart';
import 'package:hotel_management/app/router/app_routes.dart';
import 'package:hotel_management/core/widgets/app_state_view.dart';

/// Customer orders tracking placeholder screen.
class CustomerOrdersPage extends StatelessWidget {
  const CustomerOrdersPage({required this.onNavigate, super.key});

  final ValueChanged<String> onNavigate;

  @override
  Widget build(BuildContext context) {
    return AppEmptyState(
      icon: Icons.receipt_long_outlined,
      title: 'No active orders yet',
      message:
          'Live kitchen status, table service updates, and past orders will appear here.',
      actionLabel: 'Explore Menus',
      onAction: () => onNavigate(AppRoutes.customerMenu),
    );
  }
}
