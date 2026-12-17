import 'dart:async';

import 'package:flutter/material.dart';
import 'package:hotel_management/app/di/injection_container.dart';
import 'package:hotel_management/app/router/app_routes.dart';
import 'package:hotel_management/core/errors/exceptions.dart';
import 'package:hotel_management/core/network/api_client.dart';
import 'package:hotel_management/core/network/api_endpoints.dart';
import 'package:hotel_management/core/services/realtime_socket_service.dart';
import 'package:hotel_management/core/theme/app_colors.dart';
import 'package:hotel_management/core/theme/app_spacing.dart';
import 'package:hotel_management/core/widgets/app_card.dart';
import 'package:hotel_management/core/widgets/app_loading_indicator.dart';
import 'package:hotel_management/core/widgets/app_state_view.dart';
import 'package:hotel_management/core/widgets/app_status_badge.dart';
import 'package:hotel_management/core/widgets/order_date_time_badge.dart';
import 'package:hotel_management/features/authentication/domain/entities/auth_user.dart';

/// Full-featured Hotel Vendor dashboard showing Table Count, Today & Yesterday
/// Revenue, Orders by Date (Today / Yesterday / Tomorrow / Custom), and
/// Table-Wise Earnings Filter.
class VendorDashboardPage extends StatefulWidget {
  const VendorDashboardPage({
    required this.user,
    required this.onNavigate,
    super.key,
  });

  final AuthUser user;
  final ValueChanged<String> onNavigate;

  @override
  State<VendorDashboardPage> createState() => _VendorDashboardPageState();
}

class _VendorDashboardPageState extends State<VendorDashboardPage> {
  final ApiClient _api = sl<ApiClient>();

  bool _isLoading = true;
  String? _error;

  Map<String, dynamic> _stats = {};
  List<Map<String, dynamic>> _orders = [];
  String _orderDateFilter = 'today';
  DateTime? _orderCustomDate;

  Map<String, dynamic>? _topTable;
  List<Map<String, dynamic>> _tables = [];
  String _tableRange = 'today';
  DateTime? _tableCustomDate;
  StreamSubscription<Map<String, dynamic>>? _orderCreatedSub;
  StreamSubscription<Map<String, dynamic>>? _orderStatusSub;
  StreamSubscription<Map<String, dynamic>>? _orderUpdatedSub;

  @override
  void initState() {
    super.initState();
    _loadAll();
    RealtimeSocketService.connect();
    _orderCreatedSub = RealtimeSocketService.orderCreated.listen(
      (_) => _refreshQuietly(),
    );
    _orderStatusSub = RealtimeSocketService.orderStatusUpdated.listen(
      (_) => _refreshQuietly(),
    );
    _orderUpdatedSub = RealtimeSocketService.orderUpdated.listen(
      (_) => _refreshQuietly(),
    );
  }

  @override
  void dispose() {
    _orderCreatedSub?.cancel();
    _orderStatusSub?.cancel();
    _orderUpdatedSub?.cancel();
    super.dispose();
  }

  Future<void> _refreshQuietly() async {
    try {
      final results = await Future.wait([
        _api.get<Map<String, dynamic>>(ApiEndpoints.vendorDashboard),
        _fetchOrders(),
        _fetchTableAnalytics(),
      ]);
      if (!mounted) return;
      final dashData = results[0].data?['data'] as Map<String, dynamic>? ?? {};
      final stats =
          dashData['orderStats'] as Map<String, dynamic>? ??
          dashData['stats'] as Map<String, dynamic>? ??
          dashData;
      setState(() => _stats = stats);
    } catch (_) {
      // Keep current dashboard metrics visible if silent refresh fails
    }
  }

  Future<void> _loadAll() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final results = await Future.wait([
        _api.get<Map<String, dynamic>>(ApiEndpoints.vendorDashboard),
        _fetchOrders(),
        _fetchTableAnalytics(),
      ]);
      if (!mounted) return;
      final dashData = results[0].data?['data'] as Map<String, dynamic>? ?? {};
      final stats =
          dashData['orderStats'] as Map<String, dynamic>? ??
          dashData['stats'] as Map<String, dynamic>? ??
          dashData;
      setState(() {
        _stats = stats;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = formatErrorMessage(e);
        _isLoading = false;
      });
    }
  }

  Future<dynamic> _fetchOrders() async {
    final res = await _api.get<Map<String, dynamic>>(
      ApiEndpoints.vendorOrders,
      queryParameters: {
        'limit': 25,
        'dateFilter': _orderDateFilter,
        if (_orderDateFilter == 'custom' && _orderCustomDate != null) ...{
          'startDate': _orderCustomDate!.toIso8601String(),
          'endDate': _orderCustomDate!.toIso8601String(),
        },
      },
    );
    final list = (res.data?['data'] as List<dynamic>? ?? [])
        .cast<Map<String, dynamic>>();
    if (mounted) setState(() => _orders = list);
    return res;
  }

  Future<dynamic> _fetchTableAnalytics() async {
    final res = await _api.get<Map<String, dynamic>>(
      '${ApiEndpoints.vendorTablesQr}/analytics',
      queryParameters: {
        'range': _tableRange,
        if (_tableRange == 'custom' && _tableCustomDate != null) ...{
          'startDate': _tableCustomDate!.toIso8601String(),
          'endDate': _tableCustomDate!.toIso8601String(),
        },
      },
    );
    final data = res.data?['data'] as Map<String, dynamic>? ?? {};
    final tables = (data['tables'] as List<dynamic>? ?? [])
        .cast<Map<String, dynamic>>();
    if (mounted) {
      setState(() {
        _topTable = data['topTable'] as Map<String, dynamic>?;
        _tables = tables;
      });
    }
    return res;
  }

  Future<void> _pickOrderDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _orderCustomDate ?? DateTime.now(),
      firstDate: DateTime(2024),
      lastDate: DateTime.now().add(const Duration(days: 365)),
    );
    if (picked == null) return;
    setState(() {
      _orderDateFilter = 'custom';
      _orderCustomDate = picked;
    });
    await _fetchOrders();
  }

  Future<void> _pickTableDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _tableCustomDate ?? DateTime.now(),
      firstDate: DateTime(2024),
      lastDate: DateTime.now().add(const Duration(days: 365)),
    );
    if (picked == null) return;
    setState(() {
      _tableRange = 'custom';
      _tableCustomDate = picked;
    });
    await _fetchTableAnalytics();
  }

  String _fmtDate(DateTime? d) =>
      d == null ? 'Pick Date' : '${d.day}/${d.month}/${d.year}';

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    if (_isLoading) {
      return const AppLoadingIndicator(message: 'Loading vendor dashboard...');
    }
    if (_error != null) {
      return AppErrorState(message: _error!, onRetry: _loadAll);
    }

    final totalTables = _stats['totalTables'] ?? _tables.length;
    final activeTables = _stats['activeTables'] ?? totalTables;
    final todaySales = (_stats['todaySales'] ?? '0.00').toString();
    final yesterdaySales = (_stats['yesterdaySales'] ?? '0.00').toString();
    final totalSales = (_stats['totalSales'] ?? todaySales).toString();
    final todayOrders = _stats['todayOrders'] ?? 0;
    final yesterdayOrders = _stats['yesterdayOrders'] ?? 0;
    final cancelledToday = _stats['cancelledToday'] ?? 0;
    final paidToday = _stats['paidToday'] ?? 0;
    final totalPaidOrders = _stats['totalPaidOrders'] ?? paidToday;
    final pending = _stats['pending'] ?? 0;
    final preparing = _stats['preparing'] ?? 0;
    final ready = _stats['ready'] ?? 0;

    return RefreshIndicator(
      onRefresh: _loadAll,
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: AppSpacing.pagePaddingMobile,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1200),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Electric-Blue Hero Banner
                Container(
                  padding: const EdgeInsets.all(AppSpacing.lg),
                  decoration: BoxDecoration(
                    gradient: AppColors.primaryGradient,
                    borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
                    boxShadow: const [
                      BoxShadow(
                        color: Color(0x332447FF),
                        blurRadius: 24,
                        offset: Offset(0, 10),
                      ),
                    ],
                  ),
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
                            widget.user.hotelName ?? 'Hotel Vendor Portal',
                            style: textTheme.headlineSmall?.copyWith(
                              color: Colors.white,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Signed in as ${widget.user.fullName} • $activeTables / $totalTables Tables Active',
                            style: textTheme.bodyMedium?.copyWith(
                              color: Colors.white.withValues(alpha: 0.9),
                            ),
                          ),
                        ],
                      ),
                      IconButton(
                        onPressed: _loadAll,
                        icon: const Icon(Icons.refresh, color: Colors.white),
                        tooltip: 'Refresh Dashboard',
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.lg),

                // KPI Grid: Table Count, Today Revenue, Yesterday Revenue, Orders
                Text('Overview & Revenue', style: textTheme.titleLarge),
                const SizedBox(height: AppSpacing.sm),
                LayoutBuilder(
                  builder: (context, constraints) {
                    final cols = constraints.maxWidth >= 960
                        ? 3
                        : constraints.maxWidth >= 560
                        ? 2
                        : 1;
                    return GridView.builder(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: cols,
                        mainAxisSpacing: AppSpacing.md,
                        crossAxisSpacing: AppSpacing.md,
                        mainAxisExtent: 152,
                      ),
                      itemCount: 6,
                      itemBuilder: (context, index) {
                        final cards = [
                          _KpiCard(
                            title: 'Total Tables',
                            value: '$totalTables',
                            subtitle: '$activeTables active tables',
                            icon: Icons.table_restaurant_rounded,
                            gradientColors: const [
                              Color(0xFF2563EB),
                              Color(0xFF1E40AF),
                            ],
                            onTap: () => widget.onNavigate(
                              AppRoutes.vendorTableAnalytics,
                            ),
                          ),
                          _KpiCard(
                            title: 'Today Revenue',
                            value: '₹$todaySales',
                            subtitle:
                                '$paidToday paid • $cancelledToday cancelled • All-time: ₹$totalSales ($totalPaidOrders)',
                            icon: Icons.currency_rupee_rounded,
                            gradientColors: const [
                              Color(0xFF059669),
                              Color(0xFF0D9488),
                            ],
                            onTap: () =>
                                widget.onNavigate(AppRoutes.vendorPayments),
                          ),
                          _KpiCard(
                            title: 'Yesterday Revenue',
                            value: '₹$yesterdaySales',
                            subtitle: '$yesterdayOrders orders yesterday',
                            icon: Icons.trending_up_rounded,
                            gradientColors: const [
                              Color(0xFF4F46E5),
                              Color(0xFF7C3AED),
                            ],
                          ),
                          _KpiCard(
                            title: 'Today Orders',
                            value: '$todayOrders',
                            subtitle: '$pending pending • $preparing preparing',
                            icon: Icons.receipt_long_rounded,
                            gradientColors: const [
                              Color(0xFFD97706),
                              Color(0xFFEA580C),
                            ],
                            onTap: () =>
                                widget.onNavigate(AppRoutes.vendorOrders),
                          ),
                          _KpiCard(
                            title: 'Yesterday Orders',
                            value: '$yesterdayOrders',
                            subtitle: 'Completed & historical',
                            icon: Icons.event_available_rounded,
                            gradientColors: const [
                              Color(0xFF0284C7),
                              Color(0xFF0891B2),
                            ],
                          ),
                          _KpiCard(
                            title: 'Ready to Serve',
                            value: '$ready',
                            subtitle: 'Live kitchen queue',
                            icon: Icons.room_service_rounded,
                            gradientColors: const [
                              Color(0xFFDB2777),
                              Color(0xFF9333EA),
                            ],
                            onTap: () =>
                                widget.onNavigate(AppRoutes.vendorOrders),
                          ),
                        ];
                        return cards[index];
                      },
                    );
                  },
                ),

                const SizedBox(height: AppSpacing.lg),

                // Orders by Date Filter (Today / Yesterday / Tomorrow / Custom)
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text('Orders by Date', style: textTheme.titleLarge),
                    TextButton(
                      onPressed: () =>
                          widget.onNavigate(AppRoutes.vendorOrders),
                      child: const Text('Manage All Orders'),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.xs),
                Wrap(
                  spacing: AppSpacing.xs,
                  runSpacing: AppSpacing.xs,
                  children: [
                    for (final f in [
                      ('today', 'Today'),
                      ('yesterday', 'Yesterday'),
                      ('tomorrow', 'Tomorrow'),
                      ('all', 'All Orders'),
                    ])
                      ChoiceChip(
                        label: Text(f.$2),
                        selected: _orderDateFilter == f.$1,
                        onSelected: (_) {
                          setState(() => _orderDateFilter = f.$1);
                          _fetchOrders();
                        },
                      ),
                    ActionChip(
                      avatar: const Icon(Icons.calendar_today, size: 16),
                      label: Text(
                        _orderDateFilter == 'custom'
                            ? _fmtDate(_orderCustomDate)
                            : 'Pick Date',
                      ),
                      onPressed: _pickOrderDate,
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.sm),
                if (_orders.isEmpty)
                  const AppCard(
                    child: Padding(
                      padding: EdgeInsets.all(AppSpacing.md),
                      child: Text('No orders found for the selected date.'),
                    ),
                  )
                else
                  ..._orders.take(6).map((o) {
                    final status = (o['status'] as String?) ?? 'PENDING';
                    final isPaid = status == 'PAID';
                    final table = o['table'] as Map<String, dynamic>?;
                    return Padding(
                      padding: const EdgeInsets.only(bottom: AppSpacing.xs),
                      child: AppCard(
                        child: ListTile(
                          title: Text(
                            'Table ${table?['tableNumber'] ?? '-'} • #${o['orderNumber'] ?? o['id']}',
                            style: textTheme.titleSmall,
                          ),
                          subtitle: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '₹${o['totalAmount'] ?? '0.00'}'
                                '${o['customerName'] != null ? ' • ${o['customerName']}' : ''}',
                              ),
                              if (extractOrderTimestamp(o) != null) ...[
                                const SizedBox(height: 4),
                                OrderDateTimeBadge(
                                  timestamp: extractOrderTimestamp(o),
                                  compact: true,
                                ),
                              ],
                            ],
                          ),
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              AppStatusBadge(
                                label: isPaid ? 'PAID' : 'UNPAID',
                                tone: isPaid
                                    ? AppStatusTone.success
                                    : AppStatusTone.warning,
                              ),
                              const SizedBox(width: AppSpacing.xs),
                              AppStatusBadge(
                                label: status,
                                tone: isPaid || status == 'SERVED'
                                    ? AppStatusTone.success
                                    : AppStatusTone.info,
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  }),

                const SizedBox(height: AppSpacing.lg),

                // Table-Wise Earnings Filter (Today / Yesterday / Tomorrow / Custom)
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text('Table-Wise Earnings', style: textTheme.titleLarge),
                    TextButton(
                      onPressed: () =>
                          widget.onNavigate(AppRoutes.vendorTableAnalytics),
                      child: const Text('Full Table Analytics'),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.xs),
                Wrap(
                  spacing: AppSpacing.xs,
                  runSpacing: AppSpacing.xs,
                  children: [
                    for (final r in [
                      ('today', 'Today'),
                      ('yesterday', 'Yesterday'),
                      ('tomorrow', 'Tomorrow'),
                      ('last_7_days', '7 Days'),
                      ('all_time', 'All Time'),
                    ])
                      ChoiceChip(
                        label: Text(r.$2),
                        selected: _tableRange == r.$1,
                        onSelected: (_) {
                          setState(() => _tableRange = r.$1);
                          _fetchTableAnalytics();
                        },
                      ),
                    ActionChip(
                      avatar: const Icon(Icons.calendar_today, size: 16),
                      label: Text(
                        _tableRange == 'custom'
                            ? _fmtDate(_tableCustomDate)
                            : 'Pick Date',
                      ),
                      onPressed: _pickTableDate,
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.sm),
                if (_topTable != null) ...[
                  AppCard(
                    backgroundColor: AppColors.primaryContainer,
                    borderColor: AppColors.primary.withValues(alpha: 0.3),
                    child: ListTile(
                      leading: const Icon(
                        Icons.emoji_events_outlined,
                        color: AppColors.primary,
                        size: 30,
                      ),
                      title: Text(
                        'Top Table: Table ${_topTable!['tableNumber']}',
                        style: textTheme.titleSmall,
                      ),
                      subtitle: Text(
                        'Orders: ${_topTable!['totalOrders']} • Earnings: ₹${_topTable!['totalEarnings']}',
                      ),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                ],
                if (_tables.isEmpty)
                  const AppCard(
                    child: Padding(
                      padding: EdgeInsets.all(AppSpacing.md),
                      child: Text('No table earnings recorded for this range.'),
                    ),
                  )
                else
                  ..._tables.map((t) {
                    return Padding(
                      padding: const EdgeInsets.only(bottom: AppSpacing.xs),
                      child: AppCard(
                        child: ListTile(
                          leading: CircleAvatar(
                            backgroundColor: AppColors.primaryContainer,
                            child: Text(
                              '${t['tableNumber'] ?? ''}',
                              style: const TextStyle(
                                color: AppColors.primary,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          title: Text(
                            'Table ${t['tableNumber']}',
                            style: textTheme.titleSmall,
                          ),
                          subtitle: Text(
                            'Orders: ${t['totalOrders']} • Paid: ${t['paidOrders']} • Cancelled: ${t['cancelledOrders']}',
                          ),
                          trailing: Text(
                            '₹${t['totalEarnings'] ?? '0.00'}',
                            style: textTheme.titleMedium?.copyWith(
                              color: AppColors.success,
                            ),
                          ),
                        ),
                      ),
                    );
                  }),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _KpiCard extends StatelessWidget {
  const _KpiCard({
    required this.title,
    required this.value,
    required this.subtitle,
    required this.icon,
    required this.gradientColors,
    this.onTap,
  });

  final String title;
  final String value;
  final String subtitle;
  final IconData icon;
  final List<Color> gradientColors;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final baseColor = gradientColors.first;
    return Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: Container(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: gradientColors,
            ),
            borderRadius: BorderRadius.circular(20),
            boxShadow: [
              BoxShadow(
                color: baseColor.withValues(alpha: 0.28),
                blurRadius: 18,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          clipBehavior: Clip.antiAlias,
          child: Stack(
            children: [
              Positioned(
                right: -18,
                top: -18,
                child: Container(
                  width: 96,
                  height: 96,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: Colors.white.withValues(alpha: 0.12),
                  ),
                ),
              ),
              Positioned(
                right: 14,
                bottom: -24,
                child: Container(
                  width: 64,
                  height: 64,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: Colors.white.withValues(alpha: 0.08),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.22),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Icon(icon, color: Colors.white, size: 20),
                        ),
                        const SizedBox(width: AppSpacing.sm),
                        Expanded(
                          child: Text(
                            title,
                            style: textTheme.labelLarge?.copyWith(
                              color: Colors.white.withValues(alpha: 0.92),
                              fontWeight: FontWeight.w700,
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        if (onTap != null)
                          Icon(
                            Icons.arrow_forward_ios_rounded,
                            size: 13,
                            color: Colors.white.withValues(alpha: 0.75),
                          ),
                      ],
                    ),
                    Text(
                      value,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: textTheme.headlineMedium?.copyWith(
                        color: Colors.white,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    Text(
                      subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: textTheme.bodySmall?.copyWith(
                        color: Colors.white.withValues(alpha: 0.85),
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
