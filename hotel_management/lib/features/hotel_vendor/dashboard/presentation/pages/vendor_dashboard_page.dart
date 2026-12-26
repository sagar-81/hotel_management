import 'dart:async';

import 'package:flutter/material.dart';
import 'package:hotel_management/app/di/injection_container.dart';
import 'package:hotel_management/app/router/app_routes.dart';
import 'package:hotel_management/core/errors/exceptions.dart';
import 'package:hotel_management/core/network/api_client.dart';
import 'package:hotel_management/core/network/api_endpoints.dart';
import 'package:hotel_management/core/responsive/responsive_breakpoints.dart';
import 'package:hotel_management/core/services/realtime_socket_service.dart';
import 'package:hotel_management/core/theme/app_colors.dart';
import 'package:hotel_management/core/theme/app_spacing.dart';
import 'package:hotel_management/core/widgets/app_card.dart';
import 'package:hotel_management/core/widgets/app_loading_indicator.dart';
import 'package:hotel_management/core/widgets/app_state_view.dart';
import 'package:hotel_management/core/widgets/app_status_badge.dart';
import 'package:hotel_management/core/widgets/dashboard_stat_card.dart';
import 'package:hotel_management/core/widgets/order_date_time_badge.dart';
import 'package:hotel_management/core/widgets/saas_controls.dart';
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
  final List<int> _cardOrder = [0, 1, 2, 3, 4, 5];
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
    final todayLabel = MaterialLocalizations.of(
      context,
    ).formatFullDate(DateTime.now());

    if (_isLoading) {
      return SingleChildScrollView(
        padding: ResponsiveBreakpoints.pagePadding(context),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1280),
            child: const AppDashboardSkeleton(cardCount: 6),
          ),
        ),
      );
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
        padding: ResponsiveBreakpoints.pagePadding(context),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1280),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SaasPageHeader(
                  title: widget.user.hotelName ?? 'Hotel Vendor Portal',
                  subtitle:
                      'Welcome back, ${widget.user.fullName} · $todayLabel',
                  leadingBadge: AppStatusBadge(
                    label: '$activeTables / $totalTables Tables',
                    tone: AppStatusTone.info,
                  ),
                  actions: [
                    ElevatedButton.icon(
                      onPressed: () =>
                          widget.onNavigate(AppRoutes.vendorOrders),
                      icon: const Icon(Icons.kitchen_rounded, size: 18),
                      label: const Text('Live Orders'),
                    ),
                    OutlinedButton.icon(
                      onPressed: () =>
                          widget.onNavigate(AppRoutes.vendorMenuProducts),
                      icon: const Icon(Icons.restaurant_menu_rounded, size: 18),
                      label: const Text('Menu'),
                    ),
                    OutlinedButton.icon(
                      onPressed: () =>
                          widget.onNavigate(AppRoutes.vendorTablesQr),
                      icon: const Icon(Icons.qr_code_2_rounded, size: 18),
                      label: const Text('Tables & QR'),
                    ),
                    IconButton.outlined(
                      onPressed: _loadAll,
                      icon: const Icon(Icons.refresh_rounded, size: 18),
                      tooltip: 'Refresh Dashboard',
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.lg),

                // KPI Grid: Movable, Jumpable Animated Gradient Cards
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Overview & Revenue',
                        style: textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    Text(
                      'Drag cards to reorder',
                      style: textTheme.bodySmall?.copyWith(
                        color: AppColors.textMuted,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.sm),
                Builder(
                  builder: (context) {
                    final allCards = [
                      (
                        label: 'Total Tables',
                        value: '$totalTables',
                        subtitle: '$activeTables active tables',
                        icon: Icons.table_restaurant_rounded,
                        colors: const [
                          Color(0xFF1E3A8A),
                          Color(0xFF2563EB),
                          Color(0xFF3B82F6),
                        ],
                        onTap: () =>
                            widget.onNavigate(AppRoutes.vendorTableAnalytics),
                      ),
                      (
                        label: 'Today Revenue',
                        value: '₹$todaySales',
                        subtitle:
                            '$paidToday paid · $cancelledToday cancelled · All-time ₹$totalSales ($totalPaidOrders)',
                        icon: Icons.currency_rupee_rounded,
                        colors: const [
                          Color(0xFF065F46),
                          Color(0xFF059669),
                          Color(0xFF10B981),
                        ],
                        onTap: () =>
                            widget.onNavigate(AppRoutes.vendorPayments),
                      ),
                      (
                        label: 'Yesterday Revenue',
                        value: '₹$yesterdaySales',
                        subtitle: '$yesterdayOrders orders yesterday',
                        icon: Icons.trending_up_rounded,
                        colors: const [
                          Color(0xFF4338CA),
                          Color(0xFF6366F1),
                          Color(0xFF8B5CF6),
                        ],
                        onTap: null,
                      ),
                      (
                        label: 'Today Orders',
                        value: '$todayOrders',
                        subtitle: '$pending pending · $preparing preparing',
                        icon: Icons.receipt_long_rounded,
                        colors: const [
                          Color(0xFFB45309),
                          Color(0xFFD97706),
                          Color(0xFFF59E0B),
                        ],
                        onTap: () => widget.onNavigate(AppRoutes.vendorOrders),
                      ),
                      (
                        label: 'Yesterday Orders',
                        value: '$yesterdayOrders',
                        subtitle: 'Completed & historical',
                        icon: Icons.event_available_rounded,
                        colors: const [
                          Color(0xFF0369A1),
                          Color(0xFF0284C7),
                          Color(0xFF0EA5E9),
                        ],
                        onTap: null,
                      ),
                      (
                        label: 'Ready to Serve',
                        value: '$ready',
                        subtitle: 'Live kitchen queue',
                        icon: Icons.room_service_rounded,
                        colors: const [
                          Color(0xFF9D174D),
                          Color(0xFFDB2777),
                          Color(0xFFF43F5E),
                        ],
                        onTap: () => widget.onNavigate(AppRoutes.vendorOrders),
                      ),
                    ];

                    return DashboardStatGrid(
                      minCardWidth: 230,
                      children: List.generate(_cardOrder.length, (slotIdx) {
                        final cardId = _cardOrder[slotIdx];
                        final spec = allCards[cardId];
                        return DragTarget<int>(
                          onWillAcceptWithDetails: (d) => d.data != slotIdx,
                          onAcceptWithDetails: (d) {
                            setState(() {
                              final fromIdx = d.data;
                              final tmp = _cardOrder[fromIdx];
                              _cardOrder[fromIdx] = _cardOrder[slotIdx];
                              _cardOrder[slotIdx] = tmp;
                            });
                          },
                          builder: (context, candidateData, _) {
                            final isDropTarget = candidateData.isNotEmpty;
                            final cardWidget = _JumpableGradientKpiCard(
                              label: spec.label,
                              value: spec.value,
                              subtitle: spec.subtitle,
                              icon: spec.icon,
                              gradientColors: spec.colors,
                              isDropTarget: isDropTarget,
                              onTap: spec.onTap,
                            );
                            return Draggable<int>(
                              data: slotIdx,
                              feedback: Material(
                                color: Colors.transparent,
                                child: SizedBox(
                                  width: 260,
                                  child: Opacity(
                                    opacity: 0.92,
                                    child: cardWidget,
                                  ),
                                ),
                              ),
                              childWhenDragging: Opacity(
                                opacity: 0.35,
                                child: cardWidget,
                              ),
                              child: cardWidget,
                            );
                          },
                        );
                      }),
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

class _JumpableGradientKpiCard extends StatefulWidget {
  const _JumpableGradientKpiCard({
    required this.label,
    required this.value,
    required this.subtitle,
    required this.icon,
    required this.gradientColors,
    this.isDropTarget = false,
    this.onTap,
  });

  final String label;
  final String value;
  final String subtitle;
  final IconData icon;
  final List<Color> gradientColors;
  final bool isDropTarget;
  final VoidCallback? onTap;

  @override
  State<_JumpableGradientKpiCard> createState() =>
      _JumpableGradientKpiCardState();
}

class _JumpableGradientKpiCardState extends State<_JumpableGradientKpiCard> {
  bool _hovered = false;
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final baseColor = widget.gradientColors.first;

    return MouseRegion(
      cursor: widget.onTap != null
          ? SystemMouseCursors.click
          : SystemMouseCursors.grab,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: Listener(
        onPointerDown: (_) => setState(() => _pressed = true),
        onPointerUp: (_) => setState(() => _pressed = false),
        onPointerCancel: (_) => setState(() => _pressed = false),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          curve: Curves.easeOutBack,
          transform: Matrix4.translationValues(
            0,
            _pressed ? 1 : (_hovered || widget.isDropTarget ? -6 : 0),
            0,
          ),
          child: AnimatedScale(
            scale: _pressed ? 0.97 : (_hovered ? 1.02 : 1.0),
            duration: const Duration(milliseconds: 150),
            curve: Curves.easeOutCubic,
            child: Container(
              height: 146,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: widget.gradientColors,
                ),
                borderRadius: BorderRadius.circular(18),
                border: Border.all(
                  color: widget.isDropTarget
                      ? Colors.white
                      : Colors.white.withValues(alpha: _hovered ? 0.55 : 0.2),
                  width: widget.isDropTarget ? 2.2 : 1.2,
                ),
                boxShadow: [
                  BoxShadow(
                    color: baseColor.withValues(alpha: _hovered ? 0.42 : 0.24),
                    blurRadius: _hovered ? 24 : 14,
                    offset: Offset(0, _hovered ? 12 : 6),
                  ),
                ],
              ),
              clipBehavior: Clip.antiAlias,
              child: Material(
                color: Colors.transparent,
                child: InkWell(
                  onTap: widget.onTap,
                  splashColor: Colors.white.withValues(alpha: 0.16),
                  highlightColor: Colors.white.withValues(alpha: 0.08),
                  child: Stack(
                    children: [
                      Positioned(
                        right: -18,
                        top: -18,
                        child: Container(
                          width: 92,
                          height: 92,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: Colors.white.withValues(alpha: 0.12),
                          ),
                        ),
                      ),
                      Positioned(
                        right: 16,
                        bottom: -24,
                        child: Container(
                          width: 58,
                          height: 58,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: Colors.white.withValues(alpha: 0.08),
                          ),
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.all(15),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Row(
                              children: [
                                Container(
                                  padding: const EdgeInsets.all(7),
                                  decoration: BoxDecoration(
                                    color: Colors.white.withValues(alpha: 0.22),
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  child: Icon(
                                    widget.icon,
                                    color: Colors.white,
                                    size: 19,
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    widget.label,
                                    style: textTheme.labelLarge?.copyWith(
                                      color: Colors.white.withValues(
                                        alpha: 0.94,
                                      ),
                                      fontWeight: FontWeight.w700,
                                    ),
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                                Icon(
                                  Icons.drag_indicator_rounded,
                                  size: 16,
                                  color: Colors.white.withValues(alpha: 0.72),
                                ),
                              ],
                            ),
                            Text(
                              widget.value,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: textTheme.headlineMedium?.copyWith(
                                color: Colors.white,
                                fontWeight: FontWeight.w800,
                                letterSpacing: -0.5,
                              ),
                            ),
                            Text(
                              widget.subtitle,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: textTheme.bodySmall?.copyWith(
                                color: Colors.white.withValues(alpha: 0.88),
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
            ),
          ),
        ),
      ),
    );
  }
}
