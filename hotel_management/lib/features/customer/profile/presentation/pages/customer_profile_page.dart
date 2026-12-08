import 'package:flutter/material.dart';
import 'package:hotel_management/app/router/app_routes.dart';
import 'package:hotel_management/core/theme/app_colors.dart';
import 'package:hotel_management/core/theme/app_spacing.dart';
import 'package:hotel_management/core/widgets/app_button.dart';
import 'package:hotel_management/core/widgets/app_card.dart';
import 'package:hotel_management/core/widgets/app_dialog.dart';
import 'package:hotel_management/core/widgets/app_status_badge.dart';
import 'package:hotel_management/features/authentication/domain/entities/auth_user.dart';

/// Customer profile screen displaying session details and logout action.
class CustomerProfilePage extends StatelessWidget {
  const CustomerProfilePage({
    required this.user,
    required this.onNavigate,
    required this.onLogout,
    super.key,
  });

  final AuthUser user;
  final ValueChanged<String> onNavigate;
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
                child: Row(
                  children: [
                    CircleAvatar(
                      radius: 28,
                      backgroundColor: AppColors.primaryContainer,
                      child: Text(
                        user.fullName.isNotEmpty
                            ? user.fullName[0].toUpperCase()
                            : 'C',
                        style: textTheme.headlineSmall?.copyWith(
                          color: AppColors.primary,
                        ),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.md),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(user.fullName, style: textTheme.titleLarge),
                          const SizedBox(height: AppSpacing.xxs),
                          Text(user.email, style: textTheme.bodySmall),
                        ],
                      ),
                    ),
                    AppStatusBadge(
                      label: user.role.label,
                      tone: AppStatusTone.info,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              AppCard(
                padding: EdgeInsets.zero,
                child: Column(
                  children: [
                    ListTile(
                      leading: const Icon(Icons.credit_card_outlined),
                      title: const Text('Payment Methods'),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () => onNavigate(AppRoutes.customerPayment),
                    ),
                    const Divider(height: 1),
                    ListTile(
                      leading: const Icon(Icons.description_outlined),
                      title: const Text('Receipts'),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () => onNavigate(AppRoutes.customerReceipts),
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
                    message: 'Are you sure you want to sign out of HotelFlow?',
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
