import 'package:flutter/material.dart';
import 'package:hotel_management/core/widgets/app_state_view.dart';

/// Customer digital receipts placeholder screen.
class ReceiptsPage extends StatelessWidget {
  const ReceiptsPage({super.key});

  @override
  Widget build(BuildContext context) {
    return const AppEmptyState(
      icon: Icons.description_outlined,
      title: 'Digital Receipts',
      message:
          'Downloadable PDF and itemized dining receipts will appear here after completed orders.',
    );
  }
}
