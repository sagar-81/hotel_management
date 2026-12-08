import 'package:flutter/material.dart';
import 'package:hotel_management/core/widgets/app_state_view.dart';

class VendorReportsPage extends StatelessWidget {
  const VendorReportsPage({super.key});

  @override
  Widget build(BuildContext context) {
    return const AppEmptyState(
      icon: Icons.bar_chart_outlined,
      title: 'Sales & Kitchen Reports',
      message:
          'Revenue trends, top-selling dishes, and peak-hour reports will render here.',
    );
  }
}
