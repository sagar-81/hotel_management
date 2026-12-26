import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:hotel_management/core/responsive/responsive_breakpoints.dart';
import 'package:hotel_management/core/theme/app_colors.dart';
import 'package:hotel_management/core/theme/app_spacing.dart';
import 'package:hotel_management/core/widgets/app_card.dart';
import 'package:hotel_management/core/widgets/app_loading_indicator.dart';
import 'package:hotel_management/core/widgets/app_state_view.dart';
import 'package:hotel_management/core/widgets/app_status_badge.dart';
import 'package:hotel_management/core/widgets/dashboard_stat_card.dart';
import 'package:hotel_management/core/widgets/saas_controls.dart';
import 'package:hotel_management/features/admin/data/models/admin_models.dart';
import 'package:hotel_management/features/admin/presentation/bloc/admin_dashboard_cubit.dart';

class AdminDashboardPage extends StatefulWidget {
  const AdminDashboardPage({super.key});

  @override
  State<AdminDashboardPage> createState() => _AdminDashboardPageState();
}

class _AdminDashboardPageState extends State<AdminDashboardPage> {
  static const _ranges = [
    ('today', 'Today'),
    ('last_7_days', 'Last 7 Days'),
    ('last_30_days', 'Last 30 Days'),
    ('this_month', 'This Month'),
  ];

  @override
  void initState() {
    super.initState();
    context.read<AdminDashboardCubit>().loadDashboard();
  }

  @override
  Widget build(BuildContext context) {
    final todayLabel = MaterialLocalizations.of(context).formatFullDate(
      DateTime.now(),
    );

    return BlocBuilder<AdminDashboardCubit, AdminDashboardState>(
      builder: (context, state) {
        return SingleChildScrollView(
          padding: ResponsiveBreakpoints.pagePadding(context),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1280),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SaasPageHeader(
                    title: 'Platform Overview',
                    subtitle: 'Live SaaS metrics · $todayLabel',
                    leadingBadge: const AppStatusBadge(
                      label: 'Live',
                      tone: AppStatusTone.success,
                    ),
                    actions: [
                      OutlinedButton.icon(
                        onPressed: state.isLoading
                            ? null
                            : () => context
                                  .read<AdminDashboardCubit>()
                                  .loadDashboard(range: state.selectedRange),
                        icon: const Icon(Icons.refresh_rounded, size: 18),
                        label: const Text('Refresh'),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.md),
                  SaasFilterSection<String>(
                    label: 'Period:',
                    options: _ranges,
                    selectedValue: state.selectedRange,
                    onSelected: (range) {
                      context.read<AdminDashboardCubit>().loadDashboard(
                        range: range,
                      );
                    },
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  if (state.isLoading && state.summary == null)
                    const AppDashboardSkeleton(cardCount: 6)
                  else if (state.errorMessage != null && state.summary == null)
                    AppEmptyState(
                      icon: Icons.cloud_off_outlined,
                      title: 'Unable to load Admin Dashboard',
                      message: state.errorMessage!,
                      actionLabel: 'Retry',
                      onAction: () =>
                          context.read<AdminDashboardCubit>().loadDashboard(),
                    )
                  else if (state.summary != null)
                    _DashboardContent(summary: state.summary!),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _DashboardContent extends StatelessWidget {
  const _DashboardContent({required this.summary});

  final AdminDashboardSummary summary;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final totalPlanHotels = summary.planDistribution.fold<int>(
      0,
      (sum, item) => sum + item.count,
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Hotels & Subscriptions',
          style: textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: AppSpacing.sm),
        DashboardStatGrid(
          minCardWidth: 205,
          children: [
            DashboardStatCard(
              label: 'Total Hotels',
              value: '${summary.totalHotels}',
              icon: Icons.apartment_rounded,
              accentColor: AppColors.primary,
              subtitle: 'Registered properties',
            ),
            DashboardStatCard(
              label: 'Enabled Hotels',
              value: '${summary.enabledActiveHotels}',
              icon: Icons.check_circle_rounded,
              accentColor: AppColors.success,
              subtitle: 'Live on platform',
            ),
            DashboardStatCard(
              label: 'Active in Period',
              value: '${summary.activeHotelsInPeriod}',
              icon: Icons.trending_up_rounded,
              accentColor: AppColors.secondary,
              subtitle: 'Orders received',
            ),
            DashboardStatCard(
              label: 'Suspended',
              value: '${summary.suspendedHotels}',
              icon: Icons.block_rounded,
              accentColor: AppColors.error,
              subtitle: 'Temporarily paused',
            ),
            DashboardStatCard(
              label: 'Active Subscriptions',
              value: '${summary.activeSubscriptions}',
              icon: Icons.workspace_premium_rounded,
              accentColor: AppColors.primary,
              subtitle: 'Paid or trial',
            ),
            DashboardStatCard(
              label: 'Expiring Soon',
              value: '${summary.expiringSoonSubscriptions}',
              icon: Icons.schedule_rounded,
              accentColor: AppColors.warning,
              subtitle: 'Renewal due',
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.lg),
        Text(
          'Revenue & Platform Activity',
          style: textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: AppSpacing.sm),
        DashboardStatGrid(
          minCardWidth: 230,
          children: [
            DashboardStatCard(
              label: 'Monthly Revenue',
              value: '₹${summary.monthlyRevenue}',
              icon: Icons.payments_rounded,
              accentColor: AppColors.success,
              subtitle: 'Gross hotel GMV',
            ),
            DashboardStatCard(
              label: 'Subscription Revenue',
              value: '₹${summary.subscriptionRevenue}',
              icon: Icons.account_balance_wallet_rounded,
              accentColor: AppColors.primary,
              subtitle: 'SaaS plan billing',
            ),
            DashboardStatCard(
              label: 'Daily Orders',
              value: '${summary.dailyOrdersAcrossHotels}',
              icon: Icons.receipt_long_rounded,
              accentColor: AppColors.secondary,
              subtitle: 'Across all hotels',
            ),
            DashboardStatCard(
              label: 'Total Customers',
              value: '${summary.totalCustomers}',
              icon: Icons.people_alt_rounded,
              accentColor: AppColors.primaryDark,
              subtitle: 'Unique diners',
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.lg),
        AppCard(
          padding: AppSpacing.cardPaddingLg,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: AppColors.primaryContainer,
                      borderRadius: BorderRadius.circular(AppSpacing.radiusXs),
                    ),
                    child: const Icon(
                      Icons.pie_chart_rounded,
                      size: 18,
                      color: AppColors.primary,
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Subscription Plan Distribution',
                          style: textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        Text(
                          '$totalPlanHotels active hotels across plans',
                          style: textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.md),
              const Divider(),
              const SizedBox(height: AppSpacing.sm),
              if (summary.planDistribution.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: AppSpacing.md),
                  child: Text('No active subscriptions recorded yet.'),
                )
              else
                ...summary.planDistribution.map((item) {
                  final ratio = totalPlanHotels > 0
                      ? (item.count / totalPlanHotels).clamp(0.0, 1.0)
                      : 0.0;
                  final pct = (ratio * 100).round();

                  return Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                '${item.planName} (${item.planCode})',
                                style: textTheme.titleSmall,
                              ),
                            ),
                            Text(
                              '${item.count} hotels · $pct%',
                              style: textTheme.labelMedium?.copyWith(
                                color: AppColors.primary,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        TweenAnimationBuilder<double>(
                          tween: Tween<double>(begin: 0, end: ratio),
                          duration: const Duration(milliseconds: 550),
                          curve: Curves.easeOutCubic,
                          builder: (context, animatedValue, _) {
                            return ClipRRect(
                              borderRadius: BorderRadius.circular(
                                AppSpacing.radiusFull,
                              ),
                              child: LinearProgressIndicator(
                                value: animatedValue,
                                minHeight: 8,
                                backgroundColor: AppColors.surfaceVariant,
                                valueColor: const AlwaysStoppedAnimation<Color>(
                                  AppColors.primary,
                                ),
                              ),
                            );
                          },
                        ),
                      ],
                    ),
                  );
                }),
            ],
          ),
        ),
      ],
    );
  }
}
