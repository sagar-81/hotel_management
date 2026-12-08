import 'package:flutter/material.dart';
import 'package:hotel_management/core/widgets/app_state_view.dart';

/// Customer payment methods & checkout placeholder screen.
class PaymentPage extends StatelessWidget {
  const PaymentPage({super.key});

  @override
  Widget build(BuildContext context) {
    return const AppEmptyState(
      icon: Icons.credit_card_outlined,
      title: 'Payments & Checkout',
      message:
          'Saved payment methods and secure checkout integration will be connected in a future backend release.',
    );
  }
}
