import 'package:flutter/material.dart';
import 'package:hotel_management/app/router/app_routes.dart';
import 'package:hotel_management/core/theme/app_colors.dart';
import 'package:hotel_management/core/theme/app_spacing.dart';
import 'package:hotel_management/core/widgets/app_button.dart';
import 'package:hotel_management/core/widgets/app_card.dart';
import 'package:hotel_management/core/widgets/app_status_badge.dart';
import 'package:hotel_management/features/authentication/domain/entities/auth_user.dart';

/// Initial Customer home screen with quick actions and partner hotel cards.
class CustomerHomePage extends StatelessWidget {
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
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return SingleChildScrollView(
      padding: AppSpacing.pagePaddingMobile,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1120),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              AppCard(
                backgroundColor: AppColors.primaryContainer,
                borderColor: AppColors.secondary.withValues(alpha: 0.4),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Welcome back, ${user.fullName}',
                      style: textTheme.headlineSmall,
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      qrData != null
                          ? 'Active QR Table: ${qrData!.tableId} at ${qrData!.hotelId}'
                          : 'Discover partner hotels, scan a table QR code, or reorder your favorites.',
                      style: textTheme.bodyMedium?.copyWith(
                        color: AppColors.textSecondary,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.md),
                    Wrap(
                      spacing: AppSpacing.sm,
                      runSpacing: AppSpacing.sm,
                      children: [
                        AppButton(
                          label: 'Browse Hotel Menus',
                          icon: Icons.restaurant_menu,
                          fullWidth: false,
                          onPressed: () => onNavigate(AppRoutes.customerMenu),
                        ),
                        AppButton(
                          label: 'Track Orders',
                          icon: Icons.receipt_long_outlined,
                          variant: AppButtonVariant.secondary,
                          fullWidth: false,
                          onPressed: () => onNavigate(AppRoutes.customerOrders),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.lg),
              Text('Featured Partner Hotels', style: textTheme.titleLarge),
              const SizedBox(height: AppSpacing.sm),
              LayoutBuilder(
                builder: (context, constraints) {
                  final crossAxisCount = constraints.maxWidth >= 900
                      ? 3
                      : constraints.maxWidth >= 560
                      ? 2
                      : 1;
                  return GridView.count(
                    crossAxisCount: crossAxisCount,
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    mainAxisSpacing: AppSpacing.md,
                    crossAxisSpacing: AppSpacing.md,
                    childAspectRatio: crossAxisCount == 1 ? 2.4 : 1.7,
                    children: [
                      _HotelPreviewCard(
                        name: 'Grand Azure Hotel & Dining',
                        cuisine: 'Fine Dining • Room Service',
                        statusLabel: 'Open Now',
                        onTap: () => onNavigate(AppRoutes.customerMenu),
                      ),
                      _HotelPreviewCard(
                        name: 'Harborview Suites Bistro',
                        cuisine: 'Seafood • All-Day Cafe',
                        statusLabel: 'QR Ordering',
                        onTap: () => onNavigate(AppRoutes.customerMenu),
                      ),
                      _HotelPreviewCard(
                        name: 'Skyline Lounge & Kitchen',
                        cuisine: 'Artisan Grill • Beverages',
                        statusLabel: 'Fast Prep',
                        onTap: () => onNavigate(AppRoutes.customerMenu),
                      ),
                    ],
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

class _HotelPreviewCard extends StatelessWidget {
  const _HotelPreviewCard({
    required this.name,
    required this.cuisine,
    required this.statusLabel,
    required this.onTap,
  });

  final String name;
  final String cuisine;
  final String statusLabel;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return AppCard(
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const CircleAvatar(
                radius: 18,
                backgroundColor: AppColors.primaryContainer,
                child: Icon(
                  Icons.hotel_outlined,
                  size: 18,
                  color: AppColors.primary,
                ),
              ),
              AppStatusBadge(label: statusLabel, tone: AppStatusTone.success),
            ],
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                name,
                style: textTheme.titleMedium,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: AppSpacing.xxs),
              Text(
                cuisine,
                style: textTheme.bodySmall,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ],
      ),
    );
  }
}
