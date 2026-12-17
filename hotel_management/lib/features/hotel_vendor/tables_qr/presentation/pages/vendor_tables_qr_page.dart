import 'package:flutter/material.dart';
import 'package:hotel_management/features/hotel_vendor/tables_qr/presentation/pages/vendor_table_analytics_page.dart';

/// Tables & QR Ordering view sharing the 3D gradient Table & QR management screen.
class VendorTablesQrPage extends StatelessWidget {
  const VendorTablesQrPage({this.isReadOnly = false, super.key});

  final bool isReadOnly;

  @override
  Widget build(BuildContext context) {
    return VendorTableAnalyticsPage(isReadOnly: isReadOnly);
  }
}
