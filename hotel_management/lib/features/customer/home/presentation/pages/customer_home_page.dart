import 'package:flutter/material.dart';
import 'package:hotel_management/app/router/app_routes.dart';
import 'package:hotel_management/core/localization/app_localizations.dart';
import 'package:hotel_management/core/theme/app_colors.dart';
import 'package:hotel_management/core/theme/app_spacing.dart';
import 'package:hotel_management/core/widgets/app_button.dart';
import 'package:hotel_management/core/widgets/app_card.dart';
import 'package:hotel_management/core/widgets/app_state_view.dart';
import 'package:hotel_management/core/widgets/app_text_field.dart';
import 'package:hotel_management/features/authentication/domain/entities/auth_user.dart';
import 'package:hotel_management/features/customer/home/presentation/pages/qr_scanner_page.dart';

/// QR-first Customer home screen:
/// - Does NOT show all hotels.
/// - Starts with Table QR Scanner / QR Token entry.
/// - Shows only the scanned hotel's past order history on this device.
class CustomerHomePage extends StatefulWidget {
  const CustomerHomePage({
    required this.user,
    required this.onNavigate,
    super.key,
    this.qrData,
  });

  final AuthUser user;
  final QrDeepLinkData? qrData;
  final ValueChanged<String> onNavigate;

  @override
  State<CustomerHomePage> createState() => _CustomerHomePageState();
}

class _CustomerHomePageState extends State<CustomerHomePage> {
  final _qrController = TextEditingController();

  @override
  void dispose() {
    _qrController.dispose();
    super.dispose();
  }

  void _openQr(String rawInput) {
    final trimmed = rawInput.trim();
    if (trimmed.isEmpty) return;
    final uri = Uri.tryParse(trimmed);
    if (uri != null) {
      if (uri.fragment.isNotEmpty) {
        final fragPath = uri.fragment.startsWith('/')
            ? uri.fragment
            : '/${uri.fragment}';
        if (AppRoutes.isQrRoute(fragPath)) {
          widget.onNavigate(fragPath);
          return;
        }
      }
      if (AppRoutes.isQrRoute(uri.path)) {
        widget.onNavigate(uri.path);
        return;
      }
    }
    // Treat direct token or hotelSlug as /qr/<token>
    widget.onNavigate('${AppRoutes.qrPrefix}/$trimmed');
  }

  Future<void> _scanWithCamera() async {
    final scanned = await Navigator.of(context).push<String>(
      MaterialPageRoute<String>(builder: (_) => const QrScannerPage()),
    );
    if (scanned != null && scanned.isNotEmpty && mounted) {
      _qrController.text = scanned;
      _openQr(scanned);
    }
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return SingleChildScrollView(
      padding: AppSpacing.pagePaddingMobile,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 920),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              AppCard(
                backgroundColor: AppColors.primaryContainer,
                borderColor: AppColors.primary.withValues(alpha: 0.25),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: AppColors.primary,
                            borderRadius: BorderRadius.circular(
                              AppSpacing.radiusMd,
                            ),
                          ),
                          child: const Icon(
                            Icons.qr_code_scanner_rounded,
                            color: Colors.white,
                            size: 28,
                          ),
                        ),
                        const SizedBox(width: AppSpacing.md),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                context.tr('scan_table_qr'),
                                style: textTheme.headlineSmall,
                              ),
                              const SizedBox(height: 2),
                              Text(
                                context.tr('scan_qr_subtitle'),
                                style: textTheme.bodySmall,
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.md),
                    AppButton(
                      label: 'Scan Table QR with Camera',
                      icon: Icons.qr_code_scanner_rounded,
                      onPressed: _scanWithCamera,
                    ),
                    const SizedBox(height: AppSpacing.md),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Expanded(
                          child: AppTextField(
                            controller: _qrController,
                            label: 'Paste QR Link or Table QR Token',
                            hintText: 'e.g. /qr/grand-horizon-hotel/table-1',
                            prefixIcon: Icons.qr_code_2,
                            onFieldSubmitted: _openQr,
                          ),
                        ),
                        const SizedBox(width: AppSpacing.sm),
                        AppButton(
                          label: context.tr('open_menu'),
                          icon: Icons.arrow_forward,
                          fullWidth: false,
                          onPressed: () => _openQr(_qrController.text),
                        ),
                      ],
                    ),
                    if (widget.qrData != null) ...[
                      const SizedBox(height: AppSpacing.md),
                      AppButton(
                        label:
                            'Continue Active Table (${widget.qrData!.tableId})',
                        icon: Icons.restaurant_menu,
                        fullWidth: false,
                        onPressed: () =>
                            widget.onNavigate(AppRoutes.customerMenu),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.lg),
              const AppEmptyState(
                icon: Icons.qr_code_2_rounded,
                title: 'Scan a Hotel Table QR',
                message:
                    'Scan the QR code on your table to view that hotel\'s menu, place orders, track live status, and view your past orders, Terms, Privacy Policy & FAQs for that hotel.',
              ),
            ],
          ),
        ),
      ),
    );
  }
}
