import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:hotel_management/core/theme/app_colors.dart';
import 'package:hotel_management/core/theme/app_spacing.dart';
import 'package:hotel_management/core/widgets/app_card.dart';
import 'package:hotel_management/core/widgets/app_loading_indicator.dart';
import 'package:hotel_management/core/widgets/app_state_view.dart';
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
    return BlocBuilder<AdminDashboardCubit, AdminDashboardState>(
      builder: (context, state) {
        return SingleChildScrollView(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Wrap(
                spacing: AppSpacing.xs,
                runSpacing: AppSpacing.xs,
                children: _ranges.map((entry) {
                  final selected = state.selectedRange == entry.$1;
                  return ChoiceChip(
                    label: Text(entry.$2),
                    selected: selected,
                    onSelected: (_) {
                      context.read<AdminDashboardCubit>().loadDashboard(
                        range: entry.$1,
                      );
                    },
                  );
                }).toList(),
              ),
              const SizedBox(height: AppSpacing.md),
              if (state.isLoading && state.summary == null)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: AppSpacing.xl),
                  child: AppLoadingIndicator(
                    message: 'Loading platform analytics...',
                  ),
                )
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

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Hotels & Subscriptions', style: textTheme.titleMedium),
        const SizedBox(height: AppSpacing.sm),
        Wrap(
          spacing: AppSpacing.sm,
          runSpacing: AppSpacing.sm,
          children: [
            _MetricCard(
              label: 'Total Hotels',
              value: '${summary.totalHotels}',
              icon: Icons.apartment_outlined,
              color: AppColors.primary,
            ),
            _MetricCard(
              label: 'Enabled Hotels',
              value: '${summary.enabledActiveHotels}',
              icon: Icons.check_circle_outline,
              color: AppColors.success,
            ),
            _MetricCard(
              label: 'Active in Period',
              value: '${summary.activeHotelsInPeriod}',
              icon: Icons.trending_up,
              color: AppColors.info,
            ),
            _MetricCard(
              label: 'Suspended',
              value: '${summary.suspendedHotels}',
              icon: Icons.block_outlined,
              color: AppColors.error,
            ),
            _MetricCard(
              label: 'Active Subscriptions',
              value: '${summary.activeSubscriptions}',
              icon: Icons.card_membership_outlined,
              color: AppColors.primaryDark,
            ),
            _MetricCard(
              label: 'Expiring Soon',
              value: '${summary.expiringSoonSubscriptions}',
              icon: Icons.schedule_outlined,
              color: AppColors.warning,
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.lg),
        Text('Revenue & Platform Activity', style: textTheme.titleMedium),
        const SizedBox(height: AppSpacing.sm),
        Wrap(
          spacing: AppSpacing.sm,
          runSpacing: AppSpacing.sm,
          children: [
            _MetricCard(
              label: 'Monthly Revenue',
              value: '₹${summary.monthlyRevenue}',
              icon: Icons.payments_outlined,
              color: AppColors.success,
            ),
            _MetricCard(
              label: 'Subscription Revenue',
              value: '₹${summary.subscriptionRevenue}',
              icon: Icons.workspace_premium_outlined,
              color: AppColors.primary,
            ),
            _MetricCard(
              label: 'Daily Orders',
              value: '${summary.dailyOrdersAcrossHotels}',
              icon: Icons.receipt_long_outlined,
              color: AppColors.info,
            ),
            _MetricCard(
              label: 'Total Customers',
              value: '${summary.totalCustomers}',
              icon: Icons.people_outline,
              color: AppColors.primaryDark,
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.lg),
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Subscription Plan Distribution',
                style: textTheme.titleSmall,
              ),
              const SizedBox(height: AppSpacing.sm),
              if (summary.planDistribution.isEmpty)
                Text(
                  'No active subscriptions recorded yet.',
                  style: textTheme.bodySmall,
                )
              else
                ...summary.planDistribution.map(
                  (item) => Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text('${item.planName} (${item.planCode})'),
                        Text(
                          '${item.count} hotels',
                          style: textTheme.titleSmall,
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class _MetricCard extends StatelessWidget {
  const _MetricCard({
    required this.label,
    required this.value,
    required this.icon,
    required this.color,
  });

  final String label;
  final String value;
  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final darkShade = Color.lerp(color, const Color(0xFF0F172A), 0.28) ?? color;

    return SizedBox(
      width: 190,
      child: Container(
        padding: AppSpacing.cardPadding,
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [color, darkShade],
          ),
          borderRadius: BorderRadius.circular(18),
          boxShadow: [
            BoxShadow(
              color: color.withValues(alpha: 0.28),
              blurRadius: 16,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              padding: const EdgeInsets.all(7),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.22),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(icon, color: Colors.white, size: 20),
            ),
            const SizedBox(height: AppSpacing.sm),
            Text(
              value,
              style: textTheme.headlineSmall?.copyWith(
                color: Colors.white,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              label,
              style: textTheme.bodySmall?.copyWith(
                color: Colors.white.withValues(alpha: 0.9),
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
