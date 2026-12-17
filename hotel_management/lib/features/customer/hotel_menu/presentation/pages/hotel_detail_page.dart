import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:hotel_management/core/theme/app_colors.dart';
import 'package:hotel_management/core/theme/app_spacing.dart';
import 'package:hotel_management/core/utils/external_launcher.dart';
import 'package:hotel_management/core/widgets/app_brand_icon.dart';
import 'package:hotel_management/core/widgets/app_card.dart';
import 'package:hotel_management/features/customer/hotel_menu/data/models/hotel_menu_models.dart';

/// Full-screen customer view of the hotel's logo, banner & gallery photos,
/// complete address, owner/contact details, billing rules, and policies.
class HotelDetailPage extends StatefulWidget {
  const HotelDetailPage({
    required this.hotel,
    this.table,
    this.faqs = const [],
    super.key,
  });

  final PublicHotelInfo hotel;
  final PublicTableInfo? table;
  final List<HotelFaqItem> faqs;

  @override
  State<HotelDetailPage> createState() => _HotelDetailPageState();
}

class _HotelDetailPageState extends State<HotelDetailPage> {
  final PageController _pageCtrl = PageController();
  int _activePhotoIndex = 0;

  @override
  void dispose() {
    _pageCtrl.dispose();
    super.dispose();
  }

  void _openFullPhotoViewer(List<String> photos, int initialIndex) {
    if (photos.isEmpty) return;
    showDialog<void>(
      context: context,
      builder: (ctx) {
        final ctrl = PageController(initialPage: initialIndex);
        return Dialog.fullscreen(
          backgroundColor: Colors.black,
          child: Stack(
            children: [
              PageView.builder(
                controller: ctrl,
                itemCount: photos.length,
                itemBuilder: (_, idx) => InteractiveViewer(
                  child: Center(
                    child: Image.network(
                      photos[idx],
                      fit: BoxFit.contain,
                      errorBuilder: (_, _, _) => const Icon(
                        Icons.broken_image_outlined,
                        color: Colors.white54,
                        size: 56,
                      ),
                    ),
                  ),
                ),
              ),
              Positioned(
                top: 16,
                right: 16,
                child: SafeArea(
                  child: IconButton.filled(
                    style: IconButton.styleFrom(
                      backgroundColor: Colors.black54,
                      foregroundColor: Colors.white,
                    ),
                    icon: const Icon(Icons.close_rounded),
                    onPressed: () => Navigator.of(ctx).pop(),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final hotel = widget.hotel;
    final photos = hotel.galleryImages;
    final phone = hotel.effectivePhone;
    final fullAddress = hotel.fullFormattedAddress;
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(
        foregroundColor: Colors.white,
        flexibleSpace: Container(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                Color(0xFF0F172A),
                Color(0xFF1E3A8A),
                Color(0xFF1D4ED8),
              ],
            ),
          ),
        ),
        title: Text(
          hotel.name,
          style: const TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.w800,
          ),
        ),
      ),
      body: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Banner & Gallery Carousel
            SizedBox(
              height: 250,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  if (photos.isNotEmpty)
                    PageView.builder(
                      controller: _pageCtrl,
                      itemCount: photos.length,
                      onPageChanged: (i) =>
                          setState(() => _activePhotoIndex = i),
                      itemBuilder: (_, idx) => GestureDetector(
                        onTap: () => _openFullPhotoViewer(photos, idx),
                        child: Image.network(
                          photos[idx],
                          fit: BoxFit.cover,
                          errorBuilder: (_, _, _) => Container(
                            decoration: const BoxDecoration(
                              gradient: AppColors.primaryGradient,
                            ),
                            child: const Center(
                              child: Icon(
                                Icons.apartment_rounded,
                                color: Colors.white70,
                                size: 64,
                              ),
                            ),
                          ),
                        ),
                      ),
                    )
                  else
                    Container(
                      decoration: const BoxDecoration(
                        gradient: AppColors.primaryGradient,
                      ),
                      child: const Center(
                        child: Icon(
                          Icons.apartment_rounded,
                          color: Colors.white70,
                          size: 64,
                        ),
                      ),
                    ),
                  if (photos.length > 1) ...[
                    Positioned(
                      left: 12,
                      top: 104,
                      child: IconButton.filled(
                        style: IconButton.styleFrom(
                          backgroundColor: Colors.black54,
                          foregroundColor: Colors.white,
                        ),
                        icon: const Icon(Icons.chevron_left_rounded),
                        onPressed: () {
                          final prev = (_activePhotoIndex - 1).clamp(
                            0,
                            photos.length - 1,
                          );
                          _pageCtrl.animateToPage(
                            prev,
                            duration: const Duration(milliseconds: 240),
                            curve: Curves.easeOut,
                          );
                        },
                      ),
                    ),
                    Positioned(
                      right: 12,
                      top: 104,
                      child: IconButton.filled(
                        style: IconButton.styleFrom(
                          backgroundColor: Colors.black54,
                          foregroundColor: Colors.white,
                        ),
                        icon: const Icon(Icons.chevron_right_rounded),
                        onPressed: () {
                          final next = (_activePhotoIndex + 1) % photos.length;
                          _pageCtrl.animateToPage(
                            next,
                            duration: const Duration(milliseconds: 240),
                            curve: Curves.easeOut,
                          );
                        },
                      ),
                    ),
                  ],
                  if (photos.isNotEmpty)
                    Positioned(
                      bottom: 12,
                      right: 12,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.65),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          '${_activePhotoIndex + 1} / ${photos.length} • Tap photo to zoom',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),

            // Thumbnail strip when multiple photos exist
            if (photos.length > 1)
              SizedBox(
                height: 76,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                  itemCount: photos.length,
                  separatorBuilder: (_, _) => const SizedBox(width: 8),
                  itemBuilder: (_, idx) {
                    final selected = idx == _activePhotoIndex;
                    return GestureDetector(
                      onTap: () => _pageCtrl.animateToPage(
                        idx,
                        duration: const Duration(milliseconds: 220),
                        curve: Curves.easeOut,
                      ),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 180),
                        width: 78,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: selected
                                ? AppColors.primary
                                : Colors.grey.shade300,
                            width: selected ? 2.5 : 1,
                          ),
                        ),
                        clipBehavior: Clip.antiAlias,
                        child: Image.network(
                          photos[idx],
                          fit: BoxFit.cover,
                          errorBuilder: (_, _, _) => Container(
                            color: Colors.grey.shade200,
                            child: const Icon(Icons.broken_image_outlined),
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),

            Padding(
              padding: AppSpacing.pagePaddingMobile,
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 900),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // Hotel Identity + Logo Card
                      AppCard(
                        borderColor: AppColors.primary.withValues(alpha: 0.25),
                        child: Row(
                          children: [
                            Container(
                              width: 74,
                              height: 74,
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(18),
                                border: Border.all(
                                  color: AppColors.primary.withValues(
                                    alpha: 0.2,
                                  ),
                                ),
                                boxShadow: const [
                                  BoxShadow(
                                    color: Color(0x140F172A),
                                    blurRadius: 10,
                                    offset: Offset(0, 4),
                                  ),
                                ],
                              ),
                              clipBehavior: Clip.antiAlias,
                              child:
                                  hotel.logoUrl != null &&
                                      hotel.logoUrl!.isNotEmpty
                                  ? Image.network(
                                      hotel.logoUrl!,
                                      fit: BoxFit.cover,
                                      errorBuilder: (_, _, _) => const Center(
                                        child: AppBrandIcon(size: 46),
                                      ),
                                    )
                                  : const Center(child: AppBrandIcon(size: 46)),
                            ),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    hotel.name,
                                    style: textTheme.headlineSmall?.copyWith(
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                  const SizedBox(height: 6),
                                  Wrap(
                                    spacing: 8,
                                    runSpacing: 6,
                                    children: [
                                      if (widget.table != null)
                                        _InfoPill(
                                          icon: Icons.table_restaurant_rounded,
                                          label:
                                              'Table ${widget.table!.tableNumber}',
                                          color: AppColors.primary,
                                        ),
                                      if (hotel.category != null &&
                                          hotel.category!.trim().isNotEmpty)
                                        _InfoPill(
                                          icon: Icons.restaurant_rounded,
                                          label: hotel.category!,
                                          color: const Color(0xFF059669),
                                        ),
                                      _InfoPill(
                                        icon: Icons.photo_library_outlined,
                                        label:
                                            '${photos.length} ${photos.length == 1 ? 'Photo' : 'Photos'}',
                                        color: const Color(0xFF7C3AED),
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

                      // Address Card
                      AppCard(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                const Icon(
                                  Icons.location_on_rounded,
                                  color: AppColors.primary,
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    'Hotel Address',
                                    style: textTheme.titleMedium?.copyWith(
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ),
                                if (fullAddress.isNotEmpty)
                                  TextButton.icon(
                                    onPressed: () {
                                      Clipboard.setData(
                                        ClipboardData(text: fullAddress),
                                      );
                                      ScaffoldMessenger.of(
                                        context,
                                      ).showSnackBar(
                                        const SnackBar(
                                          content: Text(
                                            'Hotel address copied!',
                                          ),
                                        ),
                                      );
                                    },
                                    icon: const Icon(
                                      Icons.copy_rounded,
                                      size: 16,
                                    ),
                                    label: const Text('Copy'),
                                  ),
                              ],
                            ),
                            const SizedBox(height: 6),
                            Text(
                              fullAddress.isNotEmpty
                                  ? fullAddress
                                  : 'Address not updated yet.',
                              style: textTheme.bodyMedium?.copyWith(
                                height: 1.45,
                                color: fullAddress.isNotEmpty
                                    ? AppColors.textPrimary
                                    : AppColors.textMuted,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: AppSpacing.md),

                      // Owner & Contact Card
                      AppCard(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                const Icon(
                                  Icons.contact_phone_rounded,
                                  color: AppColors.primary,
                                ),
                                const SizedBox(width: 8),
                                Text(
                                  'Contact & Management',
                                  style: textTheme.titleMedium?.copyWith(
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 10),
                            if (hotel.ownerName != null &&
                                hotel.ownerName!.trim().isNotEmpty) ...[
                              Row(
                                children: [
                                  const Icon(
                                    Icons.person_outline_rounded,
                                    size: 18,
                                    color: AppColors.textSecondary,
                                  ),
                                  const SizedBox(width: 8),
                                  Text(
                                    'Owner / Manager: ${hotel.ownerName}',
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 10),
                            ],
                            if (phone != null && phone.trim().isNotEmpty) ...[
                              Row(
                                children: [
                                  const Icon(
                                    Icons.phone_outlined,
                                    size: 18,
                                    color: AppColors.textSecondary,
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      phone,
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w700,
                                        fontSize: 15,
                                      ),
                                    ),
                                  ),
                                  FilledButton.icon(
                                    style: FilledButton.styleFrom(
                                      backgroundColor: const Color(0xFF059669),
                                      foregroundColor: Colors.white,
                                    ),
                                    onPressed: () => launchExternalContact(
                                      context,
                                      uriString: 'tel:$phone',
                                      displayValue: phone,
                                    ),
                                    icon: const Icon(
                                      Icons.call_rounded,
                                      size: 16,
                                    ),
                                    label: const Text('Call'),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 8),
                            ],
                            if (hotel.contactEmail != null &&
                                hotel.contactEmail!.trim().isNotEmpty)
                              Row(
                                children: [
                                  const Icon(
                                    Icons.email_outlined,
                                    size: 18,
                                    color: AppColors.textSecondary,
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      hotel.contactEmail!,
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                  OutlinedButton.icon(
                                    onPressed: () => launchExternalContact(
                                      context,
                                      uriString: 'mailto:${hotel.contactEmail}',
                                      displayValue: hotel.contactEmail!,
                                    ),
                                    icon: const Icon(
                                      Icons.mail_outline_rounded,
                                      size: 16,
                                    ),
                                    label: const Text('Email'),
                                  ),
                                ],
                              ),
                          ],
                        ),
                      ),
                      const SizedBox(height: AppSpacing.md),

                      // Billing & Payment Settings Card
                      AppCard(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                const Icon(
                                  Icons.receipt_long_rounded,
                                  color: AppColors.primary,
                                ),
                                const SizedBox(width: 8),
                                Text(
                                  'Billing & Payment Info',
                                  style: textTheme.titleMedium?.copyWith(
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 10),
                            _DetailRow(
                              'Payment Mode',
                              hotel.paymentMode == 'DIRECT_UPI'
                                  ? 'Direct UPI (0% Extra Fee)'
                                  : 'Online Payment Gateway',
                            ),
                            _DetailRow(
                              'GST',
                              hotel.gstEnabled
                                  ? 'Applicable (${hotel.gstPercentage.toStringAsFixed(1)}%)'
                                  : 'Not charged',
                            ),
                            _DetailRow(
                              'Platform Fee',
                              hotel.platformFeeEnabled &&
                                      hotel.platformFeeAmount > 0
                                  ? '₹${hotel.platformFeeAmount.toStringAsFixed(2)} per order'
                                  : 'Free (₹0.00)',
                            ),
                          ],
                        ),
                      ),

                      if (widget.faqs.isNotEmpty) ...[
                        const SizedBox(height: AppSpacing.md),
                        AppCard(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Frequently Asked Questions',
                                style: textTheme.titleMedium?.copyWith(
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              const SizedBox(height: 6),
                              ...widget.faqs.map(
                                (f) => ExpansionTile(
                                  tilePadding: EdgeInsets.zero,
                                  title: Text(
                                    f.question,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  children: [
                                    Padding(
                                      padding: const EdgeInsets.only(bottom: 8),
                                      child: Align(
                                        alignment: Alignment.centerLeft,
                                        child: Text(f.answer),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                      if (hotel.termsAndConditions?.trim().isNotEmpty == true) ...[
                        const SizedBox(height: AppSpacing.sm),
                        AppCard(
                          child: ExpansionTile(
                            tilePadding: EdgeInsets.zero,
                            leading: const Icon(
                              Icons.description_outlined,
                              color: AppColors.primary,
                            ),
                            title: const Text(
                              'Terms & Conditions',
                              style: TextStyle(fontWeight: FontWeight.w700),
                            ),
                            children: [
                              Padding(
                                padding: const EdgeInsets.only(bottom: 8),
                                child: Align(
                                  alignment: Alignment.centerLeft,
                                  child: Text(hotel.termsAndConditions!),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                      if (hotel.privacyPolicy?.trim().isNotEmpty == true) ...[
                        const SizedBox(height: AppSpacing.sm),
                        AppCard(
                          child: ExpansionTile(
                            tilePadding: EdgeInsets.zero,
                            leading: const Icon(
                              Icons.privacy_tip_outlined,
                              color: AppColors.primary,
                            ),
                            title: const Text(
                              'Privacy Policy',
                              style: TextStyle(fontWeight: FontWeight.w700),
                            ),
                            children: [
                              Padding(
                                padding: const EdgeInsets.only(bottom: 8),
                                child: Align(
                                  alignment: Alignment.centerLeft,
                                  child: Text(hotel.privacyPolicy!),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _InfoPill extends StatelessWidget {
  const _InfoPill({
    required this.icon,
    required this.label,
    required this.color,
  });

  final IconData icon;
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: color.withValues(alpha: 0.25)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: color),
          const SizedBox(width: 5),
          Text(
            label,
            style: TextStyle(
              color: color,
              fontWeight: FontWeight.w700,
              fontSize: 12,
            ),
          ),
        ],
      ),
    );
  }
}

class _DetailRow extends StatelessWidget {
  const _DetailRow(this.label, this.value);

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: const TextStyle(
                color: AppColors.textSecondary,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          Text(
            value,
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
        ],
      ),
    );
  }
}
