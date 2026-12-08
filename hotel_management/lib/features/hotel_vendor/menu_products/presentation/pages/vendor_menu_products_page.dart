import 'package:flutter/material.dart';
import 'package:hotel_management/core/widgets/app_state_view.dart';

class VendorMenuProductsPage extends StatelessWidget {
  const VendorMenuProductsPage({super.key});

  @override
  Widget build(BuildContext context) {
    return const AppEmptyState(
      icon: Icons.restaurant_menu_outlined,
      title: 'Menu & Products',
      message:
          'Create dishes, manage categories, and toggle item availability once connected to the backend.',
    );
  }
}
