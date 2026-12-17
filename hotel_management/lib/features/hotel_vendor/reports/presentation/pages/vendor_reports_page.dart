import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:hotel_management/app/di/injection_container.dart';
import 'package:hotel_management/core/errors/exceptions.dart';
import 'package:hotel_management/core/network/api_client.dart';
import 'package:hotel_management/core/theme/app_colors.dart';
import 'package:hotel_management/core/theme/app_spacing.dart';
import 'package:hotel_management/core/utils/file_downloader.dart';
import 'package:hotel_management/core/widgets/app_button.dart';
import 'package:hotel_management/core/widgets/app_card.dart';
import 'package:hotel_management/core/widgets/app_loading_indicator.dart';
import 'package:hotel_management/core/widgets/app_state_view.dart';

/// Full-featured Hotel Vendor Sales & Kitchen Reports screen powered by
/// `/vendor/reports/sales` and `/vendor/reports/sales/export` CSV download.
class VendorReportsPage extends StatefulWidget {
  const VendorReportsPage({super.key});

  @override
  State<VendorReportsPage> createState() => _VendorReportsPageState();
}

class _VendorReportsPageState extends State<VendorReportsPage> {
  final ApiClient _api = sl<ApiClient>();

  String _range = 'last_30_days';
  bool _loading = true;
  bool _exporting = false;
  String? _error;
  Map<String, dynamic> _report = const {};

  @override
  void initState() {
    super.initState();
    _loadReport();
  }

  Future<void> _loadReport() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final res = await _api.get<Map<String, dynamic>>(
        '/vendor/reports/sales',
        queryParameters: {'range': _range},
      );
      if (!mounted) return;
      setState(() {
        _report = res.data?['data'] as Map<String, dynamic>? ?? const {};
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = formatErrorMessage(e);
        _loading = false;
      });
    }
  }

  Future<void> _exportCsv() async {
    setState(() => _exporting = true);
    try {
      final res = await _api.rawDio.get<String>(
        '/vendor/reports/sales/export',
        queryParameters: {'range': _range},
        options: Options(responseType: ResponseType.plain),
      );
      final csv = res.data ?? '';
      if (csv.trim().isEmpty) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('No orders found to export for this range.')),
        );
        return;
      }
      final status = await downloadTextFile(
        filename: 'vendor-sales-$_range.csv',
        content: csv,
        mimeType: 'text/csv;charset=utf-8',
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Sales CSV exported ($status)'),
          backgroundColor: AppColors.success,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(formatErrorMessage(e))),
      );
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final bestSellers = (_report['bestSellingProducts'] as List<dynamic>? ?? const [])
        .whereType<Map<String, dynamic>>()
        .toList();
    final peakHours = (_report['peakHours'] as List<dynamic>? ?? const [])
        .whereType<Map<String, dynamic>>()
        .toList();
    final dailyTrend = (_report['dailyTrend'] as List<dynamic>? ?? const [])
        .whereType<Map<String, dynamic>>()
        .toList();
    final waiterPerf = (_report['waiterPerformance'] as List<dynamic>? ?? const [])
        .whereType<Map<String, dynamic>>()
        .toList();

    return Padding(
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            spacing: AppSpacing.xs,
            runSpacing: AppSpacing.xs,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              for (final r in const [
                ('today', 'Today'),
                ('yesterday', 'Yesterday'),
                ('last_7_days', '7 Days'),
                ('last_30_days', '30 Days'),
                ('this_month', 'This Month'),
                ('previous_month', 'Last Month'),
              ])
                ChoiceChip(
                  label: Text(r.$2),
                  selected: _range == r.$1,
                  onSelected: (_) {
                    setState(() => _range = r.$1);
                    _loadReport();
                  },
                ),
              const SizedBox(width: AppSpacing.sm),
              AppButton(
                label: _exporting ? 'Exporting...' : 'Export CSV',
                icon: Icons.download_rounded,
                fullWidth: false,
                onPressed: _exporting ? null : _exportCsv,
              ),
              IconButton(
                tooltip: 'Refresh Reports',
                icon: const Icon(Icons.refresh_rounded),
                onPressed: _loadReport,
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          Expanded(
            child: _loading
                ? const AppLoadingIndicator(message: 'Loading sales & kitchen reports...')
                : _error != null
                ? AppErrorState(message: _error!, onRetry: _loadReport)
                : RefreshIndicator(
                    onRefresh: _loadReport,
                    child: SingleChildScrollView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      child: Center(
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 1180),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              _buildKpiRow(context),
                              const SizedBox(height: AppSpacing.md),
                              if (dailyTrend.isNotEmpty) ...[
                                _buildDailyTrendCard(textTheme, dailyTrend),
                                const SizedBox(height: AppSpacing.md),
                              ],
                              LayoutBuilder(
                                builder: (context, constraints) {
                                  final twoCol = constraints.maxWidth >= 860;
                                  final topDishesCard = _buildTopDishesCard(
                                    textTheme,
                                    bestSellers,
                                  );
                                  final peakHoursCard = _buildPeakHoursCard(
                                    textTheme,
                                    peakHours,
                                  );
                                  if (twoCol) {
                                    return Row(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Expanded(child: topDishesCard),
                                        const SizedBox(width: AppSpacing.md),
                                        Expanded(child: peakHoursCard),
                                      ],
                                    );
                                  }
                                  return Column(
                                    crossAxisAlignment: CrossAxisAlignment.stretch,
                                    children: [
                                      topDishesCard,
                                      const SizedBox(height: AppSpacing.md),
                                      peakHoursCard,
                                    ],
                                  );
                                },
                              ),
                              if (waiterPerf.isNotEmpty) ...[
                                const SizedBox(height: AppSpacing.md),
                                _buildWaiterPerfCard(textTheme, waiterPerf),
                              ],
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildKpiRow(BuildContext context) {
    final gross = (_report['grossSales'] ?? '0.00').toString();
    final totalOrders = _report['totalOrders'] ?? 0;
    final paidOrders = _report['paidOrders'] ?? 0;
    final cancelled = _report['cancelledOrders'] ?? 0;
    final avgVal = (_report['averageOrderValue'] ?? '0.00').toString();
    final tax = (_report['totalTaxCollected'] ?? '0.00').toString();
    final tips = (_report['totalTipsCollected'] ?? '0.00').toString();

    return LayoutBuilder(
      builder: (context, constraints) {
        final cols = constraints.maxWidth >= 920
            ? 4
            : constraints.maxWidth >= 520
            ? 2
            : 1;
        final items = [
          (
            'Gross Paid Sales',
            '₹$gross',
            '$paidOrders paid orders',
            Icons.currency_rupee_rounded,
            const [Color(0xFF059669), Color(0xFF0D9488)],
          ),
          (
            'Total Orders',
            '$totalOrders',
            '$cancelled cancelled / rejected',
            Icons.receipt_long_rounded,
            const [Color(0xFF2563EB), Color(0xFF1D4ED8)],
          ),
          (
            'Avg Order Value',
            '₹$avgVal',
            'Per paid table order',
            Icons.analytics_outlined,
            const [Color(0xFF7C3AED), Color(0xFF4F46E5)],
          ),
          (
            'GST & Tips',
            '₹$tax',
            'Customer tips: ₹$tips',
            Icons.volunteer_activism_outlined,
            const [Color(0xFFD97706), Color(0xFFEA580C)],
          ),
        ];

        return GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: cols,
            mainAxisSpacing: AppSpacing.sm,
            crossAxisSpacing: AppSpacing.sm,
            mainAxisExtent: 126,
          ),
          itemCount: items.length,
          itemBuilder: (_, i) {
            final item = items[i];
            return Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: item.$5,
                ),
                borderRadius: BorderRadius.circular(18),
                boxShadow: [
                  BoxShadow(
                    color: item.$5.first.withValues(alpha: 0.25),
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
                    children: [
                      Expanded(
                        child: Text(
                          item.$1,
                          style: const TextStyle(
                            color: Colors.white70,
                            fontWeight: FontWeight.w600,
                            fontSize: 12.5,
                          ),
                        ),
                      ),
                      Icon(item.$4, color: Colors.white, size: 20),
                    ],
                  ),
                  Text(
                    item.$2,
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w900,
                      fontSize: 22,
                    ),
                  ),
                  Text(
                    item.$3,
                    style: const TextStyle(
                      color: Colors.white70,
                      fontWeight: FontWeight.w500,
                      fontSize: 11.5,
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildDailyTrendCard(
    TextTheme textTheme,
    List<Map<String, dynamic>> dailyTrend,
  ) {
    final maxRev = dailyTrend.fold<double>(
      1,
      (prev, e) {
        final v = double.tryParse(e['revenue']?.toString() ?? '0') ?? 0;
        return v > prev ? v : prev;
      },
    );

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.show_chart_rounded, color: AppColors.primary),
              const SizedBox(width: 8),
              Text(
                'Daily Revenue Trend',
                style: textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800),
              ),
            ],
          ),
          const SizedBox(height: 12),
          for (final day in dailyTrend) ...[
            Builder(
              builder: (_) {
                final rev = double.tryParse(day['revenue']?.toString() ?? '0') ?? 0;
                final ratio = (rev / maxRev).clamp(0.03, 1.0);
                return Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Row(
                    children: [
                      SizedBox(
                        width: 92,
                        child: Text(
                          day['date']?.toString() ?? '',
                          style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 12.5,
                          ),
                        ),
                      ),
                      Expanded(
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(8),
                          child: LinearProgressIndicator(
                            value: ratio,
                            minHeight: 12,
                            backgroundColor: const Color(0xFFE2E8F0),
                            valueColor: const AlwaysStoppedAnimation<Color>(
                              AppColors.primary,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      SizedBox(
                        width: 118,
                        child: Text(
                          '₹${day['revenue']} (${day['paidOrders']})',
                          textAlign: TextAlign.right,
                          style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 12.5,
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildTopDishesCard(
    TextTheme textTheme,
    List<Map<String, dynamic>> bestSellers,
  ) {
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.local_fire_department_rounded, color: Color(0xFFEA580C)),
              const SizedBox(width: 8),
              Text(
                'Top-Selling Dishes',
                style: textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800),
              ),
            ],
          ),
          const SizedBox(height: 10),
          if (bestSellers.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 16),
              child: Text('No paid dish sales recorded in this range yet.'),
            )
          else
            for (var i = 0; i < bestSellers.length; i++)
              ListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                leading: CircleAvatar(
                  radius: 15,
                  backgroundColor: i == 0
                      ? const Color(0xFFFEF3C7)
                      : AppColors.primaryContainer,
                  child: Text(
                    '#${i + 1}',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      color: i == 0 ? const Color(0xFFB45309) : AppColors.primary,
                    ),
                  ),
                ),
                title: Text(
                  bestSellers[i]['productName']?.toString() ?? 'Dish',
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                subtitle: Text(
                  '${bestSellers[i]['totalQuantity'] ?? 0} sold',
                ),
                trailing: Text(
                  '₹${bestSellers[i]['totalRevenue'] ?? '0.00'}',
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    color: AppColors.success,
                  ),
                ),
              ),
        ],
      ),
    );
  }

  Widget _buildPeakHoursCard(
    TextTheme textTheme,
    List<Map<String, dynamic>> peakHours,
  ) {
    final maxOrders = peakHours.fold<int>(
      1,
      (prev, e) {
        final c = (e['orders'] as num?)?.toInt() ?? 0;
        return c > prev ? c : prev;
      },
    );

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.schedule_rounded, color: AppColors.primary),
              const SizedBox(width: 8),
              Text(
                'Peak Dining Hours',
                style: textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800),
              ),
            ],
          ),
          const SizedBox(height: 10),
          if (peakHours.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 16),
              child: Text('No hourly order traffic recorded in this range yet.'),
            )
          else
            for (final h in peakHours) ...[
              Builder(
                builder: (_) {
                  final count = (h['orders'] as num?)?.toInt() ?? 0;
                  final ratio = (count / maxOrders).clamp(0.05, 1.0);
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Row(
                      children: [
                        SizedBox(
                          width: 54,
                          child: Text(
                            h['label']?.toString() ?? '',
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 12.5,
                            ),
                          ),
                        ),
                        Expanded(
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(8),
                            child: LinearProgressIndicator(
                              value: ratio,
                              minHeight: 10,
                              backgroundColor: const Color(0xFFE2E8F0),
                              valueColor: const AlwaysStoppedAnimation<Color>(
                                Color(0xFF059669),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Text(
                          '$count orders • ₹${h['revenue']}',
                          style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ],
        ],
      ),
    );
  }

  Widget _buildWaiterPerfCard(
    TextTheme textTheme,
    List<Map<String, dynamic>> waiters,
  ) {
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.badge_outlined, color: AppColors.primary),
              const SizedBox(width: 8),
              Text(
                'Waiter Service Summary',
                style: textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.sm,
            children: waiters.map((w) {
              return Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xFFFFFFFF), Color(0xFFE0ECFF)],
                  ),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: AppColors.primary.withValues(alpha: 0.25),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      w['name']?.toString() ?? 'Waiter',
                      style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 14,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${w['ordersCount'] ?? 0} orders • ₹${w['revenue'] ?? '0.00'}',
                      style: const TextStyle(
                        fontSize: 12.5,
                        color: AppColors.primary,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }
}
