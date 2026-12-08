import 'package:flutter/material.dart';
import 'package:hotel_management/core/widgets/app_state_view.dart';

class VendorOrdersPage extends StatelessWidget {
  const VendorOrdersPage({super.key});

  @override
  Widget build(BuildContext context) {
    return const AppEmptyState(
      icon: Icons.kitchen_outlined,
      title: 'Vendor Orders',
      message:
          'Incoming dine-in and room-service orders with status transitions will appear here.',
    );
  }
}
