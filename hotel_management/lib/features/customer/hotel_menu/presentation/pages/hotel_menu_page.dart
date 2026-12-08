import 'package:flutter/material.dart';
import 'package:hotel_management/app/router/app_routes.dart';
import 'package:hotel_management/core/theme/app_colors.dart';
import 'package:hotel_management/core/theme/app_spacing.dart';
import 'package:hotel_management/core/widgets/app_card.dart';
import 'package:hotel_management/core/widgets/app_state_view.dart';
import 'package:hotel_management/core/widgets/app_status_badge.dart';

/// Hotel & restaurant menu browsing placeholder ready for Node.js API data.
class HotelMenuPage extends StatelessWidget {
  const HotelMenuPage({required this.onNavigate, super.key, this.qrData});

  final QrDeepLinkData? qrData;
  final ValueChanged<String> onNavigate;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: AppSpacing.pagePaddingMobile,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1120),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (qrData != null) ...[
                AppCard(
                  backgroundColor: AppColors.infoContainer,
                  child: Row(
                    children: [
                      const Icon(Icons.qr_code_2, color: AppColors.info),
                      const SizedBox(width: AppSpacing.sm),
                      Expanded(
                        child: Text(
                          'Ordering for Table ${qrData!.tableId} • ${qrData!.hotelId}',
                          style: Theme.of(context).textTheme.titleSmall,
                        ),
                      ),
                      const AppStatusBadge(
                        label: 'Table Active',
                        tone: AppStatusTone.info,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
              ],
              AppEmptyState(
                icon: Icons.restaurant_menu_outlined,
                title: 'Hotel Menu Catalog',
                message:
                    'Menu items, dietary tags, and live kitchen availability will load here once connected to the Node.js backend.',
                actionLabel: 'View Cart',
                onAction: () => onNavigate(AppRoutes.customerCart),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
