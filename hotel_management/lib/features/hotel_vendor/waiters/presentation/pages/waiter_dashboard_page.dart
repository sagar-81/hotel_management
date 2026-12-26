import 'dart:async';

import 'package:flutter/material.dart';
import 'package:hotel_management/app/di/injection_container.dart';
import 'package:hotel_management/app/router/app_routes.dart';
import 'package:hotel_management/core/constants/app_constants.dart';
import 'package:hotel_management/core/errors/exceptions.dart';
import 'package:hotel_management/core/network/api_client.dart';
import 'package:hotel_management/core/network/api_endpoints.dart';
import 'package:hotel_management/core/responsive/responsive_breakpoints.dart';
import 'package:hotel_management/core/services/realtime_socket_service.dart';
import 'package:hotel_management/core/theme/app_colors.dart';
import 'package:hotel_management/core/theme/app_spacing.dart';
import 'package:hotel_management/core/utils/media_url.dart';
import 'package:hotel_management/core/widgets/app_card.dart';
import 'package:hotel_management/core/widgets/app_loading_indicator.dart';
import 'package:hotel_management/core/widgets/app_state_view.dart';
import 'package:hotel_management/core/widgets/app_status_badge.dart';
import 'package:hotel_management/core/widgets/dashboard_stat_card.dart';
import 'package:hotel_management/core/widgets/order_date_time_badge.dart';
import 'package:hotel_management/features/authentication/domain/entities/auth_user.dart';

/// Simple count-only dashboard for logged-in Waiters:
/// - Online / Offline duty switch (offline waiters never get assigned orders)
/// - Order counts only (Ready to Serve, Active, Completed Today, All Completed)
/// - Assigned orders list & assigned tables (no monetary amounts shown)
class WaiterDashboardPage extends StatefulWidget {
  const WaiterDashboardPage({
    required this.user,
    required this.onNavigate,
    super.key,
  });

  final AuthUser user;
  final ValueChanged<String> onNavigate;

  @override
  State<WaiterDashboardPage> createState() => _WaiterDashboardPageState();
}

class _WaiterDashboardPageState extends State<WaiterDashboardPage> {
  final ApiClient _api = sl<ApiClient>();

  bool _loading = true;
  bool _togglingOnline = false;
  String? _error;
  Map<String, dynamic> _staffData = const {};
  List<Map<String, dynamic>> _myOrders = const [];

  StreamSubscription<Map<String, dynamic>>? _orderCreatedSub;
  StreamSubscription<Map<String, dynamic>>? _orderStatusSub;
  StreamSubscription<Map<String, dynamic>>? _orderUpdatedSub;

  @override
  void initState() {
    super.initState();
    _loadAll();
    RealtimeSocketService.connect(hotelId: widget.user.hotelId);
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
        _api.get<Map<String, dynamic>>('/vendor/staff/me'),
        _api.get<Map<String, dynamic>>(
          ApiEndpoints.vendorOrders,
          queryParameters: {'limit': 30, 'dateFilter': 'today'},
        ),
      ]);
      if (!mounted) return;
      final staff = results[0].data?['data'] as Map<String, dynamic>? ?? {};
      final orders = (results[1].data?['data'] as List<dynamic>? ?? [])
          .whereType<Map<String, dynamic>>()
          .toList();
      setState(() {
        _staffData = staff;
        _myOrders = orders;
      });
    } catch (_) {}
  }

  Future<void> _loadAll() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final results = await Future.wait([
        _api.get<Map<String, dynamic>>('/vendor/staff/me'),
        _api.get<Map<String, dynamic>>(
          ApiEndpoints.vendorOrders,
          queryParameters: {'limit': 30, 'dateFilter': 'today'},
        ),
      ]);
      if (!mounted) return;
      final staff = results[0].data?['data'] as Map<String, dynamic>? ?? {};
      final orders = (results[1].data?['data'] as List<dynamic>? ?? [])
          .whereType<Map<String, dynamic>>()
          .toList();
      setState(() {
        _staffData = staff;
        _myOrders = orders;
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

  Future<void> _toggleOnline(bool nextOnline) async {
    if (_togglingOnline) return;
    setState(() => _togglingOnline = true);
    try {
      await _api.patch<Map<String, dynamic>>(
        '/vendor/staff/me',
        data: {'isOnline': nextOnline},
      );
      await _refreshQuietly();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor:
              nextOnline ? AppColors.success : const Color(0xFFB45309),
          content: Text(
            nextOnline
                ? 'You are now ONLINE — ready to receive table orders.'
                : 'You are now OFFLINE — you will not be assigned new orders.',
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(formatErrorMessage(e))),
      );
    } finally {
      if (mounted) setState(() => _togglingOnline = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return SingleChildScrollView(
        padding: ResponsiveBreakpoints.pagePadding(context),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 960),
            child: const AppDashboardSkeleton(cardCount: 4),
          ),
        ),
      );
    }
    if (_error != null) {
      return AppErrorState(message: _error!, onRetry: _loadAll);
    }

    final textTheme = Theme.of(context).textTheme;
    final hotelMap = _staffData['hotel'] as Map<String, dynamic>? ?? const {};
    final waiterMap =
        _staffData['waiterProfile'] as Map<String, dynamic>? ?? const {};
    final statsMap = _staffData['stats'] as Map<String, dynamic>? ?? const {};

    final waiterName =
        waiterMap['name']?.toString() ?? widget.user.fullName;
    final hotelName =
        hotelMap['name']?.toString() ??
        widget.user.hotelName ??
        AppConstants.appName;
    final photoUrl = resolveMediaUrl(waiterMap['photoUrl']?.toString());
    final isOnline = waiterMap['isOnline'] != false;

    final readyCount = (statsMap['readyToServeOrders'] as num?)?.toInt() ?? 0;
    final activeCount = (statsMap['activeOrders'] as num?)?.toInt() ?? 0;
    final todayCompleted =
        (statsMap['todayCompletedOrders'] as num?)?.toInt() ?? 0;
    final totalCompleted =
        (statsMap['completedOrders'] as num?)?.toInt() ?? 0;
    final todayAssigned = (statsMap['todayOrders'] as num?)?.toInt() ?? 0;

    final assignedTables =
        (waiterMap['assignedTables'] as List<dynamic>? ?? const [])
            .whereType<Map<String, dynamic>>()
            .toList();

    final pendingServeList = _myOrders.where((o) {
      final s = (o['status']?.toString() ?? '').toUpperCase();
      return s == 'PENDING' ||
          s == 'ACCEPTED' ||
          s == 'PREPARING' ||
          s == 'READY';
    }).toList();

    return RefreshIndicator(
      onRefresh: _loadAll,
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: AppSpacing.pagePaddingMobile,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 960),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Duty Status & Waiter Identity Card
                AppCard(
                  padding: AppSpacing.cardPaddingLg,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          CircleAvatar(
                            radius: 26,
                            backgroundColor: AppColors.primaryContainer,
                            backgroundImage: photoUrl.isNotEmpty
                                ? NetworkImage(photoUrl)
                                : null,
                            child: photoUrl.isEmpty
                                ? Text(
                                    waiterName.isNotEmpty
                                        ? waiterName[0].toUpperCase()
                                        : 'W',
                                    style: const TextStyle(
                                      color: AppColors.primary,
                                      fontSize: 20,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  )
                                : null,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  waiterName,
                                  style: textTheme.titleLarge?.copyWith(
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                Text(
                                  '$hotelName · Waiter Duty',
                                  style: textTheme.bodySmall?.copyWith(
                                    color: AppColors.textSecondary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          AppStatusBadge(
                            label: isOnline ? 'ONLINE' : 'OFFLINE',
                            tone: isOnline
                                ? AppStatusTone.success
                                : AppStatusTone.warning,
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 10,
                        ),
                        decoration: BoxDecoration(
                          color: isOnline
                              ? AppColors.successContainer.withValues(
                                  alpha: 0.55,
                                )
                              : AppColors.warningContainer.withValues(
                                  alpha: 0.55,
                                ),
                          borderRadius: BorderRadius.circular(
                            AppSpacing.radiusSm,
                          ),
                          border: Border.all(
                            color: isOnline
                                ? const Color(0xFFBBF7D0)
                                : const Color(0xFFFDE68A),
                          ),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              isOnline
                                  ? Icons.wifi_tethering_rounded
                                  : Icons.portable_wifi_off_rounded,
                              color: isOnline
                                  ? AppColors.success
                                  : const Color(0xFFB45309),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    isOnline
                                        ? 'On Duty (Online)'
                                        : 'Off Duty (Offline)',
                                    style: textTheme.titleSmall?.copyWith(
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  Text(
                                    isOnline
                                        ? 'Accepting assigned table orders'
                                        : 'Paused — no new orders will be assigned to you',
                                    style: textTheme.bodySmall,
                                  ),
                                ],
                              ),
                            ),
                            Switch.adaptive(
                              value: isOnline,
                              activeTrackColor: AppColors.success,
                              onChanged:
                                  _togglingOnline ? null : _toggleOnline,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.md),

                // Simple Order Counts Grid (NO Amounts)
                DashboardStatGrid(
                  minCardWidth: 190,
                  children: [
                    DashboardStatCard(
                      label: 'Ready to Serve',
                      value: '$readyCount',
                      icon: Icons.room_service_rounded,
                      accentColor: AppColors.warning,
                      onTap: () => widget.onNavigate(AppRoutes.vendorOrders),
                    ),
                    DashboardStatCard(
                      label: 'Active Assigned',
                      value: '$activeCount',
                      icon: Icons.pending_actions_rounded,
                      accentColor: AppColors.primary,
                      onTap: () => widget.onNavigate(AppRoutes.vendorOrders),
                    ),
                    DashboardStatCard(
                      label: 'Completed Today',
                      value: '$todayCompleted',
                      icon: Icons.check_circle_rounded,
                      accentColor: AppColors.success,
                    ),
                    DashboardStatCard(
                      label: 'All Completed',
                      value: '$totalCompleted',
                      icon: Icons.verified_rounded,
                      accentColor: AppColors.secondary,
                    ),
                  ],
                ),

                const SizedBox(height: AppSpacing.md),

                if (assignedTables.isNotEmpty) ...[
                  AppCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'My Assigned Tables (${assignedTables.length}) • $todayAssigned orders today',
                          style: textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: assignedTables
                              .map(
                                (t) => Chip(
                                  avatar: const Icon(
                                    Icons.table_restaurant_rounded,
                                    size: 16,
                                    color: AppColors.primary,
                                  ),
                                  label: Text(
                                    'Table ${t['tableNumber']} (${t['capacity']} seats)',
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                              )
                              .toList(),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                ],

                // Quick Active Orders Preview (Counts & Dishes Only — No Amounts)
                AppCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            'Your Active Orders (${pendingServeList.length})',
                            style: textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          FilledButton.icon(
                            onPressed: () =>
                                widget.onNavigate(AppRoutes.vendorOrders),
                            icon: const Icon(Icons.list_alt_rounded, size: 18),
                            label: const Text('View My Orders'),
                          ),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      if (pendingServeList.isEmpty)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 16),
                          child: Text(
                            isOnline
                                ? 'No active orders assigned to you right now.'
                                : 'You are Offline. Switch Online above when ready to serve tables.',
                            style: textTheme.bodyMedium?.copyWith(
                              color: AppColors.textSecondary,
                            ),
                            textAlign: TextAlign.center,
                          ),
                        )
                      else
                        ...pendingServeList.take(8).map((o) {
                          final table = o['table'] as Map<String, dynamic>?;
                          final status =
                              (o['status']?.toString() ?? 'PENDING').toUpperCase();
                          final items =
                              (o['items'] as List<dynamic>? ?? const [])
                                  .whereType<Map<String, dynamic>>()
                                  .toList();
                          final itemCount = items.fold<int>(
                            0,
                            (sum, it) =>
                                sum + ((it['quantity'] as num?)?.toInt() ?? 1),
                          );
                          return Container(
                            margin: const EdgeInsets.only(bottom: 8),
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: status == 'READY'
                                  ? const Color(0xFFFFFBEB)
                                  : const Color(0xFFF8FAFC),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: status == 'READY'
                                    ? const Color(0xFFF59E0B)
                                    : const Color(0xFFE2E8F0),
                              ),
                            ),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        'Table ${table?['tableNumber'] ?? '-'} • #${o['orderNumber'] ?? ''}',
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w800,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        '$itemCount dish(es) • ${o['customerName'] ?? 'Guest'}',
                                        style: textTheme.bodySmall,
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
                                ),
                                AppStatusBadge(
                                  label: status,
                                  tone: status == 'READY'
                                      ? AppStatusTone.warning
                                      : AppStatusTone.info,
                                ),
                              ],
                            ),
                          );
                        }),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
