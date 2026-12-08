import 'package:flutter/material.dart';
import 'package:hotel_management/core/widgets/app_state_view.dart';

class VendorTablesQrPage extends StatelessWidget {
  const VendorTablesQrPage({super.key});

  @override
  Widget build(BuildContext context) {
    return const AppEmptyState(
      icon: Icons.qr_code_2_outlined,
      title: 'Tables & QR Ordering',
      message:
          'Generate and print table-specific QR deep links (/qr/:hotelId/:tableId) for contactless dining.',
    );
  }
}
