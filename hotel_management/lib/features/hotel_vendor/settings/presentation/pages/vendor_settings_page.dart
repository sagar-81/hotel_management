import 'package:flutter/material.dart';
import 'package:hotel_management/core/theme/app_spacing.dart';
import 'package:hotel_management/core/widgets/app_button.dart';
import 'package:hotel_management/core/widgets/app_card.dart';
import 'package:hotel_management/core/widgets/app_dialog.dart';
import 'package:hotel_management/core/widgets/app_status_badge.dart';
import 'package:hotel_management/features/authentication/domain/entities/auth_user.dart';

class VendorSettingsPage extends StatelessWidget {
  const VendorSettingsPage({
    required this.user,
    required this.onLogout,
    super.key,
  });

  final AuthUser user;
  final VoidCallback onLogout;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return SingleChildScrollView(
      padding: AppSpacing.pagePaddingMobile,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              AppCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Text(
                            user.hotelName ?? 'Hotel Vendor Account',
                            style: textTheme.titleLarge,
                          ),
                        ),
                        AppStatusBadge(
                          label: user.role.label,
                          tone: AppStatusTone.info,
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      'Manager: ${user.fullName}',
                      style: textTheme.bodyMedium,
                    ),
                    Text('Email: ${user.email}', style: textTheme.bodySmall),
                    if (user.hotelId != null)
                      Text(
                        'Hotel ID: ${user.hotelId}',
                        style: textTheme.bodySmall,
                      ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.lg),
              AppButton(
                label: 'Sign Out',
                icon: Icons.logout,
                variant: AppButtonVariant.destructive,
                onPressed: () async {
                  final confirmed = await AppDialog.showConfirmation(
                    context,
                    title: 'Sign Out',
                    message:
                        'Are you sure you want to sign out of the Vendor Portal?',
                    confirmLabel: 'Sign Out',
                    isDestructive: true,
                  );
                  if (confirmed) {
                    onLogout();
                  }
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}
