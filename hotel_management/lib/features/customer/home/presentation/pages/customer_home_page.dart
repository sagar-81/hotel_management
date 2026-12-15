import 'package:flutter/material.dart';
import 'package:hotel_management/app/router/app_routes.dart';
import 'package:hotel_management/core/localization/app_localizations.dart';
import 'package:hotel_management/core/theme/app_colors.dart';
import 'package:hotel_management/core/theme/app_spacing.dart';
import 'package:hotel_management/core/widgets/app_button.dart';
import 'package:hotel_management/core/widgets/app_card.dart';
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
          constraints: const BoxConstraints(maxWidth: 960),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Signature Electric-Blue Hero Gradient Card (matches Vendor Dashboard)
              Container(
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      Color(0xFF0F172A),
                      Color(0xFF1E3A8A),
                      Color(0xFF1D4ED8),
                    ],
                  ),
                  borderRadius: BorderRadius.circular(24),
                  boxShadow: const [
                    BoxShadow(
                      color: Color(0x331E3A8A),
                      blurRadius: 24,
                      offset: Offset(0, 12),
                    ),
                  ],
                ),
                clipBehavior: Clip.antiAlias,
                child: Stack(
                  children: [
                    Positioned(
                      top: -40,
                      right: -30,
                      child: Container(
                        width: 170,
                        height: 170,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: Colors.white.withValues(alpha: 0.08),
                        ),
                      ),
                    ),
                    Positioned(
                      bottom: -50,
                      left: -20,
                      child: Container(
                        width: 130,
                        height: 130,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: Colors.white.withValues(alpha: 0.06),
                        ),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.all(AppSpacing.lg),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                  color: Colors.white.withValues(alpha: 0.16),
                                  borderRadius: BorderRadius.circular(16),
                                  border: Border.all(
                                    color: Colors.white.withValues(alpha: 0.25),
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
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 10,
                                        vertical: 3,
                                      ),
                                      decoration: BoxDecoration(
                                        color: Colors.white.withValues(
                                          alpha: 0.16,
                                        ),
                                        borderRadius: BorderRadius.circular(20),
                                      ),
                                      child: Text(
                                        'Instant Table Ordering',
                                        style: textTheme.labelSmall?.copyWith(
                                          color: Colors.white,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(height: 6),
                                    Text(
                                      context.tr('scan_table_qr'),
                                      style: textTheme.headlineSmall?.copyWith(
                                        color: Colors.white,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: AppSpacing.sm),
                          Text(
                            context.tr('scan_qr_subtitle'),
                            style: textTheme.bodyMedium?.copyWith(
                              color: Colors.white.withValues(alpha: 0.88),
                            ),
                          ),
                          const SizedBox(height: AppSpacing.lg),
                          Wrap(
                            spacing: AppSpacing.sm,
                            runSpacing: AppSpacing.sm,
                            children: [
                              ElevatedButton.icon(
                                onPressed: _scanWithCamera,
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: Colors.white,
                                  foregroundColor: const Color(0xFF1E3A8A),
                                  elevation: 0,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 20,
                                    vertical: 14,
                                  ),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(14),
                                  ),
                                ),
                                icon: const Icon(Icons.qr_code_scanner_rounded),
                                label: const Text(
                                  'Scan Table QR with Camera',
                                  style: TextStyle(fontWeight: FontWeight.w800),
                                ),
                              ),
                              if (widget.qrData != null)
                                OutlinedButton.icon(
                                  onPressed: () =>
                                      widget.onNavigate(AppRoutes.customerMenu),
                                  style: OutlinedButton.styleFrom(
                                    foregroundColor: Colors.white,
                                    side: BorderSide(
                                      color: Colors.white.withValues(
                                        alpha: 0.55,
                                      ),
                                    ),
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 18,
                                      vertical: 14,
                                    ),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(14),
                                    ),
                                  ),
                                  icon: const Icon(Icons.restaurant_menu),
                                  label: Text(
                                    'Continue Table (${widget.qrData!.tableId})',
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.md),

              // Simple Quick Link / Token Card
              AppCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Have a Table Link or Code?',
                      style: textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Expanded(
                          child: AppTextField(
                            controller: _qrController,
                            label: 'Paste QR Link or Table Token',
                            hintText: 'e.g. /qr/grand-horizon-hotel/table-1',
                            prefixIcon: Icons.qr_code_2,
                            onFieldSubmitted: _openQr,
                          ),
                        ),
                        const SizedBox(width: AppSpacing.sm),
                        AppButton(
                          label: context.tr('open_menu'),
                          icon: Icons.arrow_forward_rounded,
                          fullWidth: false,
                          onPressed: () => _openQr(_qrController.text),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.lg),

              // Simple 3-Step Gradient Highlights (matches Dashboard KPI style)
              Text(
                'How It Works',
                style: textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              LayoutBuilder(
                builder: (context, constraints) {
                  final cols = constraints.maxWidth >= 760
                      ? 3
                      : constraints.maxWidth >= 480
                      ? 2
                      : 1;
                  final cards = [
                    const _CustomerFeatureCard(
                      step: 'STEP 1',
                      title: 'Scan Table QR',
                      subtitle:
                          'Point your camera at the table QR to open the hotel menu instantly.',
                      icon: Icons.qr_code_2_rounded,
                      gradientColors: [Color(0xFF2563EB), Color(0xFF1E40AF)],
                    ),
                    const _CustomerFeatureCard(
                      step: 'STEP 2',
                      title: 'Order Easily',
                      subtitle:
                          'Browse Veg / Non-Veg dishes, select portions & apply hotel coupons.',
                      icon: Icons.restaurant_menu_rounded,
                      gradientColors: [Color(0xFF059669), Color(0xFF0D9488)],
                    ),
                    const _CustomerFeatureCard(
                      step: 'STEP 3',
                      title: 'Live Track & Pay',
                      subtitle:
                          'Watch live kitchen status, add more items anytime & pay via UPI.',
                      icon: Icons.verified_rounded,
                      gradientColors: [Color(0xFF7C3AED), Color(0xFF5B21B6)],
                    ),
                  ];
                  return GridView.builder(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: cols,
                      crossAxisSpacing: AppSpacing.sm,
                      mainAxisSpacing: AppSpacing.sm,
                      mainAxisExtent: 132,
                    ),
                    itemCount: cards.length,
                    itemBuilder: (_, i) => cards[i],
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CustomerFeatureCard extends StatelessWidget {
  const _CustomerFeatureCard({
    required this.step,
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.gradientColors,
  });

  final String step;
  final String title;
  final String subtitle;
  final IconData icon;
  final List<Color> gradientColors;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: gradientColors,
        ),
        borderRadius: BorderRadius.circular(18),
        boxShadow: [
          BoxShadow(
            color: gradientColors.last.withValues(alpha: 0.25),
            blurRadius: 14,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  step,
                  style: textTheme.labelSmall?.copyWith(
                    color: Colors.white,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.5,
                  ),
                ),
              ),
              Icon(icon, color: Colors.white.withValues(alpha: 0.92), size: 22),
            ],
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: textTheme.titleSmall?.copyWith(
                  color: Colors.white,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                subtitle,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: textTheme.bodySmall?.copyWith(
                  color: Colors.white.withValues(alpha: 0.88),
                  height: 1.25,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
