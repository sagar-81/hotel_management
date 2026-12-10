import 'package:flutter/material.dart';
import 'package:hotel_management/app/di/injection_container.dart';
import 'package:hotel_management/core/network/api_client.dart';
import 'package:hotel_management/core/network/api_endpoints.dart';
import 'package:hotel_management/core/theme/app_colors.dart';
import 'package:hotel_management/core/theme/app_spacing.dart';
import 'package:hotel_management/core/widgets/app_button.dart';
import 'package:hotel_management/core/widgets/app_card.dart';
import 'package:hotel_management/core/widgets/app_dialog.dart';
import 'package:hotel_management/core/widgets/app_status_badge.dart';
import 'package:hotel_management/features/authentication/domain/entities/auth_user.dart';

class VendorSettingsPage extends StatefulWidget {
  const VendorSettingsPage({
    required this.user,
    required this.onLogout,
    super.key,
  });

  final AuthUser user;
  final VoidCallback onLogout;

  @override
  State<VendorSettingsPage> createState() => _VendorSettingsPageState();
}

class _VendorSettingsPageState extends State<VendorSettingsPage> {
  final ApiClient _api = sl<ApiClient>();
  Map<String, dynamic>? _subscriptionSummary;
  bool _loadingSub = true;

  @override
  void initState() {
    super.initState();
    _loadProfile();
  }

  Future<void> _loadProfile() async {
    try {
      final res = await _api.get<Map<String, dynamic>>(
        ApiEndpoints.vendorProfile,
      );
      final data = res.data?['data'] as Map<String, dynamic>? ?? {};
      if (mounted) {
        setState(() {
          _subscriptionSummary =
              data['subscriptionSummary'] as Map<String, dynamic>?;
          _loadingSub = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _loadingSub = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return SingleChildScrollView(
      padding: AppSpacing.pagePaddingMobile,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 680),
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
                            widget.user.hotelName ?? 'Hotel Vendor Account',
                            style: textTheme.titleLarge,
                          ),
                        ),
                        AppStatusBadge(
                          label: widget.user.role.label,
                          tone: AppStatusTone.info,
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      'Manager: ${widget.user.fullName}',
                      style: textTheme.bodyMedium,
                    ),
                    Text(
                      'Email: ${widget.user.email}',
                      style: textTheme.bodySmall,
                    ),
                    if (widget.user.hotelId != null)
                      Text(
                        'Hotel ID: ${widget.user.hotelId}',
                        style: textTheme.bodySmall,
                      ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              _buildSubscriptionCard(textTheme),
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
                    widget.onLogout();
                  }
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSubscriptionCard(TextTheme textTheme) {
    if (_loadingSub) {
      return const AppCard(
        child: Padding(
          padding: EdgeInsets.all(AppSpacing.md),
          child: Center(child: CircularProgressIndicator()),
        ),
      );
    }

    final sub = _subscriptionSummary;
    if (sub == null) {
      return AppCard(
        child: ListTile(
          leading: const Icon(
            Icons.workspace_premium_outlined,
            color: AppColors.warning,
          ),
          title: Text('Subscription Plan', style: textTheme.titleMedium),
          subtitle: const Text('No active subscription assigned yet.'),
        ),
      );
    }

    final isPermanent = sub['isPermanent'] == true;
    final totalDays = (sub['totalDays'] as num?)?.toInt() ?? 30;
    final daysRemaining = (sub['daysRemaining'] as num?)?.toInt() ?? 0;
    final progress = (sub['progress'] as num?)?.toDouble() ?? 1.0;
    final status = (sub['status'] as String?) ?? 'ACTIVE';
    final planName = (sub['planName'] as String?) ?? 'Active Plan';
    final billingCycle = (sub['billingCycle'] as String?) ?? 'MONTHLY';

    final barColor = isPermanent
        ? AppColors.success
        : daysRemaining <= 0
        ? AppColors.error
        : daysRemaining <= 7
        ? AppColors.warning
        : AppColors.primary;

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '$planName ($billingCycle)',
                      style: textTheme.titleMedium,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Daily Subscription Validity',
                      style: textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
              AppStatusBadge(
                label: status,
                tone: status == 'ACTIVE'
                    ? AppStatusTone.success
                    : AppStatusTone.error,
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                isPermanent
                    ? 'Lifetime Access'
                    : '$daysRemaining ${daysRemaining == 1 ? 'Day' : 'Days'} Remaining',
                style: textTheme.headlineSmall?.copyWith(color: barColor),
              ),
              if (!isPermanent)
                Text(
                  '$daysRemaining / $totalDays days',
                  style: textTheme.labelMedium?.copyWith(
                    color: AppColors.textSecondary,
                  ),
                ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          ClipRRect(
            borderRadius: BorderRadius.circular(AppSpacing.radiusFull),
            child: LinearProgressIndicator(
              value: progress.clamp(0.0, 1.0),
              minHeight: 12,
              backgroundColor: AppColors.surfaceVariant,
              valueColor: AlwaysStoppedAnimation<Color>(barColor),
            ),
          ),
          if (!isPermanent && sub['expiresAt'] != null) ...[
            const SizedBox(height: AppSpacing.sm),
            Text(
              'Expires on: ${sub['expiresAt'].toString().split('T').first}',
              style: textTheme.bodySmall,
            ),
          ],
        ],
      ),
    );
  }
}
