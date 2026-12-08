import 'package:flutter/material.dart';
import 'package:hotel_management/core/widgets/app_state_view.dart';

class VendorPaymentsPage extends StatelessWidget {
  const VendorPaymentsPage({super.key});

  @override
  Widget build(BuildContext context) {
    return const AppEmptyState(
      icon: Icons.account_balance_wallet_outlined,
      title: 'Payments & Settlements',
      message:
          'Daily settlements, payout history, and refund logs will be available here.',
    );
  }
}
