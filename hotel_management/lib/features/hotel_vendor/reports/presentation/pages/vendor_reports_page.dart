import 'dart:math' as math;

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:hotel_management/app/di/injection_container.dart';
import 'package:hotel_management/core/errors/exceptions.dart';
import 'package:hotel_management/core/network/api_client.dart';
import 'package:hotel_management/core/responsive/responsive_breakpoints.dart';
import 'package:hotel_management/core/theme/app_colors.dart';
import 'package:hotel_management/core/theme/app_spacing.dart';
import 'package:hotel_management/core/utils/file_downloader.dart';
import 'package:hotel_management/core/widgets/app_button.dart';
import 'package:hotel_management/core/widgets/app_card.dart';
import 'package:hotel_management/core/widgets/app_loading_indicator.dart';
import 'package:hotel_management/core/widgets/app_state_view.dart';
import 'package:hotel_management/core/widgets/app_status_badge.dart';
import 'package:hotel_management/core/widgets/dashboard_stat_card.dart';
import 'package:hotel_management/core/widgets/saas_controls.dart';

/// Full-featured Hotel Vendor Sales & Kitchen Reports screen with animated
/// Revenue Bar+Line Graph, Order Health Donut Chart, Top Dishes, Peak Hours,
/// and CSV Export.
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
  int? _selectedDayIdx;

  static const _ranges = [
    ('today', 'Today'),
    ('yesterday', 'Yesterday'),
    ('last_7_days', '7 Days'),
    ('last_30_days', '30 Days'),
    ('this_month', 'This Month'),
    ('previous_month', 'Last Month'),
  ];

  @override
  void initState() {
    super.initState();
    _loadReport();
  }

  Future<void> _loadReport() async {
    setState(() {
      _loading = true;
      _error = null;
      _selectedDayIdx = null;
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
          const SnackBar(
            content: Text('No orders found to export for this range.'),
          ),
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
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(formatErrorMessage(e))));
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final bestSellers =
        (_report['bestSellingProducts'] as List<dynamic>? ?? const [])
            .whereType<Map<String, dynamic>>()
            .toList();
    final peakHours = (_report['peakHours'] as List<dynamic>? ?? const [])
        .whereType<Map<String, dynamic>>()
        .toList();
    final dailyTrend = (_report['dailyTrend'] as List<dynamic>? ?? const [])
        .whereType<Map<String, dynamic>>()
        .toList();
    final waiterPerf =
        (_report['waiterPerformance'] as List<dynamic>? ?? const [])
            .whereType<Map<String, dynamic>>()
            .toList();

    return RefreshIndicator(
      onRefresh: _loadReport,
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: ResponsiveBreakpoints.pagePadding(context),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1240),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SaasPageHeader(
                  title: 'Sales & Kitchen Analytics',
                  subtitle:
                      'Visual revenue trends, peak hours, top dishes & staff performance',
                  leadingBadge: const AppStatusBadge(
                    label: 'Live Reports',
                    tone: AppStatusTone.info,
                  ),
                  actions: [
                    AppButton(
                      label: _exporting ? 'Exporting...' : 'Export CSV',
                      icon: Icons.download_rounded,
                      fullWidth: false,
                      onPressed: _exporting ? null : _exportCsv,
                    ),
                    IconButton.outlined(
                      tooltip: 'Refresh Reports',
                      icon: const Icon(Icons.refresh_rounded, size: 18),
                      onPressed: _loadReport,
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.md),
                SaasFilterSection<String>(
                  label: 'Period:',
                  options: _ranges,
                  selectedValue: _range,
                  onSelected: (r) {
                    setState(() => _range = r);
                    _loadReport();
                  },
                ),
                const SizedBox(height: AppSpacing.lg),
                if (_loading)
                  const AppDashboardSkeleton(cardCount: 4)
                else if (_error != null)
                  AppErrorState(message: _error!, onRetry: _loadReport)
                else ...[
                  _buildKpiRow(context),
                  const SizedBox(height: AppSpacing.md),
                  LayoutBuilder(
                    builder: (context, constraints) {
                      final wide = constraints.maxWidth >= 900;
                      final trendCard = _buildDailyTrendChartCard(
                        textTheme,
                        dailyTrend,
                      );
                      final healthCard = _buildOrderHealthCard(textTheme);
                      if (wide) {
                        return Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(flex: 2, child: trendCard),
                            const SizedBox(width: AppSpacing.md),
                            Expanded(flex: 1, child: healthCard),
                          ],
                        );
                      }
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          trendCard,
                          const SizedBox(height: AppSpacing.md),
                          healthCard,
                        ],
                      );
                    },
                  ),
                  const SizedBox(height: AppSpacing.md),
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
              ],
            ),
          ),
        ),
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

    return DashboardStatGrid(
      minCardWidth: 220,
      children: [
        _ReportGradientCard(
          title: 'Gross Paid Sales',
          value: '₹$gross',
          subtitle: '$paidOrders paid orders',
          icon: Icons.currency_rupee_rounded,
          colors: const [
            Color(0xFF065F46),
            Color(0xFF059669),
            Color(0xFF10B981),
          ],
        ),
        _ReportGradientCard(
          title: 'Total Orders',
          value: '$totalOrders',
          subtitle: '$cancelled cancelled / rejected',
          icon: Icons.receipt_long_rounded,
          colors: const [
            Color(0xFF1E3A8A),
            Color(0xFF2563EB),
            Color(0xFF3B82F6),
          ],
        ),
        _ReportGradientCard(
          title: 'Avg Order Value',
          value: '₹$avgVal',
          subtitle: 'Per paid table order',
          icon: Icons.analytics_rounded,
          colors: const [
            Color(0xFF4338CA),
            Color(0xFF6366F1),
            Color(0xFF8B5CF6),
          ],
        ),
        _ReportGradientCard(
          title: 'GST & Tips',
          value: '₹$tax',
          subtitle: 'Customer tips: ₹$tips',
          icon: Icons.volunteer_activism_rounded,
          colors: const [
            Color(0xFFB45309),
            Color(0xFFD97706),
            Color(0xFFF59E0B),
          ],
        ),
      ],
    );
  }

  Widget _buildDailyTrendChartCard(
    TextTheme textTheme,
    List<Map<String, dynamic>> dailyTrend,
  ) {
    final visible = dailyTrend.length > 14
        ? dailyTrend.sublist(dailyTrend.length - 14)
        : dailyTrend;
    final selected =
        (_selectedDayIdx != null &&
            _selectedDayIdx! >= 0 &&
            _selectedDayIdx! < visible.length)
        ? visible[_selectedDayIdx!]
        : (visible.isNotEmpty ? visible.last : null);

    return AppCard(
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
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(
                  Icons.bar_chart_rounded,
                  color: AppColors.primary,
                  size: 20,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Revenue & Orders Graph',
                      style: textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    Text(
                      selected != null
                          ? '${selected['date']} · ₹${selected['revenue']} (${selected['paidOrders']} paid orders)'
                          : 'Tap any bar to inspect daily revenue',
                      style: textTheme.bodySmall?.copyWith(
                        color: AppColors.primary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          if (visible.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 42),
              child: Center(
                child: Text('No daily revenue data recorded in this period.'),
              ),
            )
          else
            TweenAnimationBuilder<double>(
              key: ValueKey('trend-$_range-${visible.length}'),
              tween: Tween<double>(begin: 0, end: 1),
              duration: const Duration(milliseconds: 700),
              curve: Curves.easeOutCubic,
              builder: (context, t, _) {
                return SizedBox(
                  height: 220,
                  child: LayoutBuilder(
                    builder: (context, box) {
                      return GestureDetector(
                        onTapDown: (details) {
                          final slotW = box.maxWidth / visible.length;
                          final idx = (details.localPosition.dx / slotW)
                              .floor()
                              .clamp(0, visible.length - 1);
                          setState(() => _selectedDayIdx = idx);
                        },
                        child: CustomPaint(
                          size: Size(box.maxWidth, 220),
                          painter: _RevenueBarLinePainter(
                            data: visible,
                            progress: t,
                            selectedIndex:
                                _selectedDayIdx ?? visible.length - 1,
                          ),
                        ),
                      );
                    },
                  ),
                );
              },
            ),
        ],
      ),
    );
  }

  Widget _buildOrderHealthCard(TextTheme textTheme) {
    final total = (_report['totalOrders'] as num?)?.toInt() ?? 0;
    final paid = (_report['paidOrders'] as num?)?.toInt() ?? 0;
    final cancelled = (_report['cancelledOrders'] as num?)?.toInt() ?? 0;
    final active = (total - paid - cancelled).clamp(0, total);
    final pct = total > 0 ? ((paid / total) * 100).round() : 0;

    return AppCard(
      padding: AppSpacing.cardPaddingLg,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: AppColors.successContainer,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(
                  Icons.pie_chart_rounded,
                  color: AppColors.success,
                  size: 20,
                ),
              ),
              const SizedBox(width: 10),
              Text(
                'Order Completion',
                style: textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          Center(
            child: TweenAnimationBuilder<double>(
              key: ValueKey('donut-$_range-$total-$paid'),
              tween: Tween<double>(begin: 0, end: 1),
              duration: const Duration(milliseconds: 750),
              curve: Curves.easeOutCubic,
              builder: (context, t, _) {
                return SizedBox(
                  width: 150,
                  height: 150,
                  child: CustomPaint(
                    painter: _DonutChartPainter(
                      paid: paid,
                      active: active,
                      cancelled: cancelled,
                      progress: t,
                    ),
                    child: Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            '$pct%',
                            style: textTheme.headlineMedium?.copyWith(
                              fontWeight: FontWeight.w900,
                              color: AppColors.textPrimary,
                            ),
                          ),
                          Text('Paid Rate', style: textTheme.labelSmall),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          _LegendRow(
            color: AppColors.success,
            label: 'Completed / Paid',
            value: '$paid',
          ),
          const SizedBox(height: 6),
          _LegendRow(
            color: AppColors.primary,
            label: 'Active / In Progress',
            value: '$active',
          ),
          const SizedBox(height: 6),
          _LegendRow(
            color: AppColors.error,
            label: 'Cancelled / Rejected',
            value: '$cancelled',
          ),
        ],
      ),
    );
  }

  Widget _buildTopDishesCard(
    TextTheme textTheme,
    List<Map<String, dynamic>> bestSellers,
  ) {
    final maxQty = bestSellers.fold<int>(1, (prev, e) {
      final q = (e['totalQuantity'] as num?)?.toInt() ?? 0;
      return q > prev ? q : prev;
    });

    return AppCard(
      padding: AppSpacing.cardPaddingLg,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.local_fire_department_rounded,
                color: Color(0xFFEA580C),
              ),
              const SizedBox(width: 8),
              Text(
                'Top-Selling Dishes',
                style: textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (bestSellers.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 16),
              child: Text('No paid dish sales recorded in this range yet.'),
            )
          else
            for (var i = 0; i < bestSellers.length; i++) ...[
              Builder(
                builder: (_) {
                  final qty =
                      (bestSellers[i]['totalQuantity'] as num?)?.toInt() ?? 0;
                  final ratio = (qty / maxQty).clamp(0.06, 1.0);
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            CircleAvatar(
                              radius: 13,
                              backgroundColor: i == 0
                                  ? const Color(0xFFFEF3C7)
                                  : AppColors.primaryContainer,
                              child: Text(
                                '#${i + 1}',
                                style: TextStyle(
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w800,
                                  color: i == 0
                                      ? const Color(0xFFB45309)
                                      : AppColors.primary,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                bestSellers[i]['productName']?.toString() ??
                                    'Dish',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 13.5,
                                ),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            Text(
                              '$qty sold · ₹${bestSellers[i]['totalRevenue'] ?? '0.00'}',
                              style: const TextStyle(
                                fontWeight: FontWeight.w800,
                                fontSize: 12.5,
                                color: AppColors.success,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 5),
                        TweenAnimationBuilder<double>(
                          tween: Tween<double>(begin: 0, end: ratio),
                          duration: const Duration(milliseconds: 550),
                          curve: Curves.easeOutCubic,
                          builder: (_, v, _) => ClipRRect(
                            borderRadius: BorderRadius.circular(999),
                            child: LinearProgressIndicator(
                              value: v,
                              minHeight: 7,
                              backgroundColor: AppColors.surfaceVariant,
                              valueColor: AlwaysStoppedAnimation<Color>(
                                i == 0
                                    ? const Color(0xFFF59E0B)
                                    : AppColors.primary,
                              ),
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

  Widget _buildPeakHoursCard(
    TextTheme textTheme,
    List<Map<String, dynamic>> peakHours,
  ) {
    final maxOrders = peakHours.fold<int>(1, (prev, e) {
      final c = (e['orders'] as num?)?.toInt() ?? 0;
      return c > prev ? c : prev;
    });

    return AppCard(
      padding: AppSpacing.cardPaddingLg,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.schedule_rounded, color: AppColors.primary),
              const SizedBox(width: 8),
              Text(
                'Peak Dining Hours',
                style: textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (peakHours.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 16),
              child: Text(
                'No hourly order traffic recorded in this range yet.',
              ),
            )
          else ...[
            SizedBox(
              height: 140,
              child: TweenAnimationBuilder<double>(
                key: ValueKey('hours-$_range-${peakHours.length}'),
                tween: Tween<double>(begin: 0, end: 1),
                duration: const Duration(milliseconds: 650),
                curve: Curves.easeOutCubic,
                builder: (_, t, _) {
                  return Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: peakHours.take(10).map((h) {
                      final count = (h['orders'] as num?)?.toInt() ?? 0;
                      final isPeak = count == maxOrders && count > 0;
                      final ratio = (count / maxOrders).clamp(0.08, 1.0) * t;
                      return Expanded(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 3),
                          child: Tooltip(
                            message:
                                '${h['label']}: $count orders (₹${h['revenue']})',
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.end,
                              children: [
                                Text(
                                  '$count',
                                  style: TextStyle(
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w800,
                                    color: isPeak
                                        ? AppColors.primary
                                        : AppColors.textSecondary,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Flexible(
                                  child: Container(
                                    width: double.infinity,
                                    height: 92 * ratio,
                                    decoration: BoxDecoration(
                                      gradient: LinearGradient(
                                        begin: Alignment.topCenter,
                                        end: Alignment.bottomCenter,
                                        colors: isPeak
                                            ? const [
                                                Color(0xFF2563EB),
                                                Color(0xFF1D4ED8),
                                              ]
                                            : const [
                                                Color(0xFF34D399),
                                                Color(0xFF059669),
                                              ],
                                      ),
                                      borderRadius: const BorderRadius.vertical(
                                        top: Radius.circular(6),
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 5),
                                Text(
                                  (h['label']?.toString() ?? '').replaceAll(
                                    ':00',
                                    '',
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.textSecondary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                    }).toList(),
                  );
                },
              ),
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
      padding: AppSpacing.cardPaddingLg,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.badge_outlined, color: AppColors.primary),
              const SizedBox(width: 8),
              Text(
                'Waiter Service Performance',
                style: textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.sm,
            children: waiters.map((w) {
              return Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  color: AppColors.surfaceSubtle,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppColors.border),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    CircleAvatar(
                      radius: 16,
                      backgroundColor: AppColors.primaryContainer,
                      child: Text(
                        (w['name']?.toString() ?? 'W')
                            .substring(0, 1)
                            .toUpperCase(),
                        style: const TextStyle(
                          color: AppColors.primary,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          w['name']?.toString() ?? 'Waiter',
                          style: const TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 13.5,
                          ),
                        ),
                        Text(
                          '${w['ordersCount'] ?? 0} orders · ₹${w['revenue'] ?? '0.00'}',
                          style: const TextStyle(
                            fontSize: 12,
                            color: AppColors.primary,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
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

class _ReportGradientCard extends StatefulWidget {
  const _ReportGradientCard({
    required this.title,
    required this.value,
    required this.subtitle,
    required this.icon,
    required this.colors,
  });

  final String title;
  final String value;
  final String subtitle;
  final IconData icon;
  final List<Color> colors;

  @override
  State<_ReportGradientCard> createState() => _ReportGradientCardState();
}

class _ReportGradientCardState extends State<_ReportGradientCard> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        curve: Curves.easeOutBack,
        transform: Matrix4.translationValues(0, _hovered ? -5 : 0, 0),
        padding: const EdgeInsets.all(15),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: widget.colors,
          ),
          borderRadius: BorderRadius.circular(18),
          boxShadow: [
            BoxShadow(
              color: widget.colors.first.withValues(
                alpha: _hovered ? 0.38 : 0.22,
              ),
              blurRadius: _hovered ? 20 : 12,
              offset: Offset(0, _hovered ? 10 : 5),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    widget.title,
                    style: const TextStyle(
                      color: Colors.white70,
                      fontWeight: FontWeight.w700,
                      fontSize: 12.5,
                    ),
                  ),
                ),
                Icon(widget.icon, color: Colors.white, size: 20),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              widget.value,
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w900,
                fontSize: 22,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              widget.subtitle,
              style: const TextStyle(
                color: Colors.white70,
                fontWeight: FontWeight.w500,
                fontSize: 11.5,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _LegendRow extends StatelessWidget {
  const _LegendRow({
    required this.color,
    required this.label,
    required this.value,
  });

  final Color color;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            label,
            style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
          ),
        ),
        Text(
          value,
          style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800),
        ),
      ],
    );
  }
}

class _RevenueBarLinePainter extends CustomPainter {
  _RevenueBarLinePainter({
    required this.data,
    required this.progress,
    required this.selectedIndex,
  });

  final List<Map<String, dynamic>> data;
  final double progress;
  final int selectedIndex;

  @override
  void paint(Canvas canvas, Size size) {
    if (data.isEmpty) return;

    const topPad = 14.0;
    const bottomPad = 26.0;
    final chartH = size.height - topPad - bottomPad;
    final slotW = size.width / data.length;
    final barW = (slotW * 0.56).clamp(10.0, 34.0);

    final gridPaint = Paint()
      ..color = AppColors.border
      ..strokeWidth = 1;
    for (var g = 0; g <= 3; g++) {
      final y = topPad + (chartH / 3) * g;
      canvas.drawLine(Offset(0, y), Offset(size.width, y), gridPaint);
    }

    double maxRev = 1;
    for (final d in data) {
      final r = double.tryParse(d['revenue']?.toString() ?? '0') ?? 0;
      if (r > maxRev) maxRev = r;
    }

    final linePath = Path();
    final dots = <Offset>[];

    for (var i = 0; i < data.length; i++) {
      final rev = double.tryParse(data[i]['revenue']?.toString() ?? '0') ?? 0;
      final ratio = (rev / maxRev).clamp(0.03, 1.0) * progress;
      final barH = chartH * ratio;
      final cx = slotW * i + slotW / 2;
      final topY = topPad + chartH - barH;
      final isSel = i == selectedIndex;

      final rect = RRect.fromRectAndCorners(
        Rect.fromLTWH(cx - barW / 2, topY, barW, barH),
        topLeft: const Radius.circular(6),
        topRight: const Radius.circular(6),
      );

      final barPaint = Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: isSel
              ? const [Color(0xFF1D4ED8), Color(0xFF3B82F6)]
              : [
                  const Color(0xFF60A5FA).withValues(alpha: 0.85),
                  const Color(0xFFBFDBFE),
                ],
        ).createShader(rect.outerRect);
      canvas.drawRRect(rect, barPaint);

      final pt = Offset(cx, topY);
      dots.add(pt);
      if (i == 0) {
        linePath.moveTo(pt.dx, pt.dy);
      } else {
        linePath.lineTo(pt.dx, pt.dy);
      }

      // Draw short date label (MM-DD)
      final rawDate = data[i]['date']?.toString() ?? '';
      final shortLabel = rawDate.length >= 10 ? rawDate.substring(5) : rawDate;
      final tp = TextPainter(
        text: TextSpan(
          text: shortLabel,
          style: TextStyle(
            fontSize: 9.5,
            fontWeight: isSel ? FontWeight.w800 : FontWeight.w600,
            color: isSel ? AppColors.primary : AppColors.textSecondary,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, Offset(cx - tp.width / 2, topPad + chartH + 6));
    }

    if (dots.length > 1) {
      final linePaint = Paint()
        ..color = const Color(0xFF0F172A)
        ..strokeWidth = 2
        ..style = PaintingStyle.stroke;
      canvas.drawPath(linePath, linePaint);
    }

    for (var i = 0; i < dots.length; i++) {
      final isSel = i == selectedIndex;
      canvas.drawCircle(
        dots[i],
        isSel ? 5 : 3.2,
        Paint()..color = isSel ? AppColors.primary : const Color(0xFF0F172A),
      );
      canvas.drawCircle(
        dots[i],
        isSel ? 2.2 : 1.3,
        Paint()..color = Colors.white,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _RevenueBarLinePainter oldDelegate) =>
      oldDelegate.progress != progress ||
      oldDelegate.selectedIndex != selectedIndex ||
      oldDelegate.data != data;
}

class _DonutChartPainter extends CustomPainter {
  _DonutChartPainter({
    required this.paid,
    required this.active,
    required this.cancelled,
    required this.progress,
  });

  final int paid;
  final int active;
  final int cancelled;
  final double progress;

  @override
  void paint(Canvas canvas, Size size) {
    final total = paid + active + cancelled;
    final center = Offset(size.width / 2, size.height / 2);
    final radius = (math.min(size.width, size.height) / 2) - 12;
    const stroke = 16.0;

    final trackPaint = Paint()
      ..color = AppColors.surfaceVariant
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke;
    canvas.drawCircle(center, radius, trackPaint);

    if (total <= 0) return;

    final segments = [
      (paid, AppColors.success),
      (active, AppColors.primary),
      (cancelled, AppColors.error),
    ];

    var startAngle = -math.pi / 2;
    final sweepTotal = math.pi * 2 * progress;

    for (final seg in segments) {
      if (seg.$1 <= 0) continue;
      final sweep = (seg.$1 / total) * sweepTotal;
      final paint = Paint()
        ..color = seg.$2
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke
        ..strokeCap = StrokeCap.butt;
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: radius),
        startAngle,
        sweep,
        false,
        paint,
      );
      startAngle += sweep;
    }
  }

  @override
  bool shouldRepaint(covariant _DonutChartPainter oldDelegate) =>
      oldDelegate.progress != progress ||
      oldDelegate.paid != paid ||
      oldDelegate.active != active ||
      oldDelegate.cancelled != cancelled;
}
