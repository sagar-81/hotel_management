import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:hotel_management/app/router/app_routes.dart';
import 'package:hotel_management/core/theme/app_colors.dart';
import 'package:hotel_management/core/theme/app_spacing.dart';
import 'package:hotel_management/core/widgets/app_card.dart';
import 'package:hotel_management/core/widgets/app_loading_indicator.dart';
import 'package:hotel_management/core/widgets/app_state_view.dart';
import 'package:hotel_management/core/widgets/app_status_badge.dart';
import 'package:hotel_management/features/authentication/domain/entities/auth_user.dart';
import 'package:hotel_management/features/hotel_vendor/dashboard/presentation/bloc/vendor_dashboard_cubit.dart';
import 'package:hotel_management/features/hotel_vendor/dashboard/presentation/bloc/vendor_dashboard_state.dart';

/// Hotel Vendor dashboard overview showing KPIs and module navigation.
class VendorDashboardPage extends StatelessWidget {
  const VendorDashboardPage({
    required this.user,
    required this.onNavigate,
    super.key,
  });

  final AuthUser user;
  final ValueChanged<String> onNavigate;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return BlocBuilder<VendorDashboardCubit, VendorDashboardState>(
      builder: (context, state) {
        if (state.status == VendorDashboardStatus.loading ||
            state.status == VendorDashboardStatus.initial) {
          return const AppLoadingIndicator(
            message: 'Loading vendor dashboard...',
          );
        }

        if (state.status == VendorDashboardStatus.error) {
          return AppErrorState(
            message: state.errorMessage ?? 'Unable to load dashboard metrics.',
            onRetry: () => context.read<VendorDashboardCubit>().loadDashboard(),
          );
        }

        final summary = state.summary;
        if (summary == null) {
          return AppEmptyState(
            title: 'No dashboard metrics yet',
            message: 'Refresh to load your hotel performance summary.',
            actionLabel: 'Refresh',
            onAction: () =>
                context.read<VendorDashboardCubit>().loadDashboard(),
          );
        }

        return SingleChildScrollView(
          padding: AppSpacing.pagePaddingMobile,
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1200),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  AppCard(
                    backgroundColor: AppColors.primaryContainer,
                    borderColor: AppColors.secondary.withValues(alpha: 0.4),
                    child: Wrap(
                      alignment: WrapAlignment.spaceBetween,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: AppSpacing.md,
                      runSpacing: AppSpacing.sm,
                      children: [
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              user.hotelName ?? 'Hotel Vendor Portal',
                              style: textTheme.headlineSmall,
                            ),
                            const SizedBox(height: AppSpacing.xxs),
                            Text(
                              'Signed in as ${user.fullName}',
                              style: textTheme.bodyMedium?.copyWith(
                                color: AppColors.textSecondary,
                              ),
                            ),
                          ],
                        ),
                        const AppStatusBadge(
                          label: 'Demo Metrics',
                          tone: AppStatusTone.info,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  Text('Today’s Overview', style: textTheme.titleLarge),
                  const SizedBox(height: AppSpacing.sm),
                  LayoutBuilder(
                    builder: (context, constraints) {
                      final columns = constraints.maxWidth >= 960
                          ? 4
                          : constraints.maxWidth >= 560
                          ? 2
                          : 1;
                      return GridView.count(
                        crossAxisCount: columns,
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        mainAxisSpacing: AppSpacing.md,
                        crossAxisSpacing: AppSpacing.md,
                        childAspectRatio: columns == 1 ? 2.8 : 1.75,
                        children: [
                          _KpiCard(
                            title: 'Total Orders',
                            value: '${summary.totalOrders}',
                            icon: Icons.receipt_long_outlined,
                            accentColor: AppColors.primary,
                            onTap: () => onNavigate(AppRoutes.vendorOrders),
                          ),
                          _KpiCard(
                            title: "Today's Sales",
                            value: summary.todaysSalesFormatted,
                            icon: Icons.payments_outlined,
                            accentColor: AppColors.success,
                            onTap: () => onNavigate(AppRoutes.vendorPayments),
                          ),
                          _KpiCard(
                            title: 'Pending Orders',
                            value: '${summary.pendingOrders}',
                            icon: Icons.hourglass_top_outlined,
                            accentColor: AppColors.warning,
                            onTap: () => onNavigate(AppRoutes.vendorOrders),
                          ),
                          _KpiCard(
                            title: 'Completed Orders',
                            value: '${summary.completedOrders}',
                            icon: Icons.check_circle_outline,
                            accentColor: AppColors.info,
                            onTap: () => onNavigate(AppRoutes.vendorOrders),
                          ),
                        ],
                      );
                    },
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  Text('Management Modules', style: textTheme.titleLarge),
                  const SizedBox(height: AppSpacing.sm),
                  LayoutBuilder(
                    builder: (context, constraints) {
                      final columns = constraints.maxWidth >= 900
                          ? 3
                          : constraints.maxWidth >= 560
                          ? 2
                          : 1;
                      return GridView.count(
                        crossAxisCount: columns,
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        mainAxisSpacing: AppSpacing.md,
                        crossAxisSpacing: AppSpacing.md,
                        childAspectRatio: columns == 1 ? 3.0 : 2.1,
                        children: [
                          _ModuleTile(
                            title: 'Menu & Products',
                            subtitle: 'Dishes, categories & pricing',
                            icon: Icons.restaurant_menu_outlined,
                            onTap: () =>
                                onNavigate(AppRoutes.vendorMenuProducts),
                          ),
                          _ModuleTile(
                            title: 'Tables & QR Codes',
                            subtitle: 'Table layout & QR deep links',
                            icon: Icons.qr_code_2_outlined,
                            onTap: () => onNavigate(AppRoutes.vendorTablesQr),
                          ),
                          _ModuleTile(
                            title: 'Orders Queue',
                            subtitle: 'Kitchen & room-service tickets',
                            icon: Icons.kitchen_outlined,
                            onTap: () => onNavigate(AppRoutes.vendorOrders),
                          ),
                          _ModuleTile(
                            title: 'Payments',
                            subtitle: 'Settlements & transaction logs',
                            icon: Icons.account_balance_wallet_outlined,
                            onTap: () => onNavigate(AppRoutes.vendorPayments),
                          ),
                          _ModuleTile(
                            title: 'Reports',
                            subtitle: 'Daily revenue & item analytics',
                            icon: Icons.bar_chart_outlined,
                            onTap: () => onNavigate(AppRoutes.vendorReports),
                          ),
                          _ModuleTile(
                            title: 'Settings',
                            subtitle: 'Hotel profile & staff access',
                            icon: Icons.settings_outlined,
                            onTap: () => onNavigate(AppRoutes.vendorSettings),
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
      },
    );
  }
}

class _KpiCard extends StatelessWidget {
  const _KpiCard({
    required this.title,
    required this.value,
    required this.icon,
    required this.accentColor,
    required this.onTap,
  });

  final String title;
  final String value;
  final IconData icon;
  final Color accentColor;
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
              Expanded(
                child: Text(
                  title,
                  style: textTheme.bodySmall?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              Icon(icon, size: 20, color: accentColor),
            ],
          ),
          Text(
            value,
            style: textTheme.headlineMedium?.copyWith(color: accentColor),
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }
}

class _ModuleTile extends StatelessWidget {
  const _ModuleTile({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.onTap,
  });

  final String title;
  final String subtitle;
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return AppCard(
      onTap: onTap,
      child: Row(
        children: [
          CircleAvatar(
            radius: 20,
            backgroundColor: AppColors.primaryContainer,
            child: Icon(icon, size: 20, color: AppColors.primary),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: textTheme.titleSmall,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: AppSpacing.xxs),
                Text(
                  subtitle,
                  style: textTheme.bodySmall,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          const Icon(Icons.chevron_right, color: AppColors.textMuted),
        ],
      ),
    );
  }
}
