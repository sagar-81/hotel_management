import 'package:flutter/material.dart';
import 'package:hotel_management/app/di/injection_container.dart';
import 'package:hotel_management/core/errors/exceptions.dart';
import 'package:hotel_management/core/services/kot_print_service.dart';
import 'package:hotel_management/core/theme/app_colors.dart';
import 'package:hotel_management/core/theme/app_spacing.dart';
import 'package:hotel_management/core/widgets/app_card.dart';
import 'package:hotel_management/core/widgets/app_loading_indicator.dart';
import 'package:hotel_management/core/widgets/app_state_view.dart';
import 'package:hotel_management/core/widgets/app_status_badge.dart';
import 'package:hotel_management/core/widgets/order_date_time_badge.dart';
import 'package:hotel_management/features/admin/data/datasources/admin_remote_datasource.dart';
import 'package:hotel_management/features/admin/data/models/admin_models.dart';

class AdminOrdersPage extends StatefulWidget {
  const AdminOrdersPage({super.key});

  @override
  State<AdminOrdersPage> createState() => _AdminOrdersPageState();
}

class _AdminOrdersPageState extends State<AdminOrdersPage> {
  final AdminRemoteDataSource _ds = sl<AdminRemoteDataSource>();

  bool _isLoading = true;
  String? _error;
  List<AdminHotelItem> _hotels = [];
  List<Map<String, dynamic>> _orders = [];

  String? _selectedHotelId;
  String _dateFilter = 'all';
  String? _statusFilter;

  @override
  void initState() {
    super.initState();
    _loadInitial();
  }

  Future<void> _loadInitial() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final results = await Future.wait([
        _ds.fetchHotels(),
        _ds.fetchAllOrders(
          hotelId: _selectedHotelId,
          dateFilter: _dateFilter,
          status: _statusFilter,
        ),
      ]);
      if (!mounted) return;
      setState(() {
        _hotels = results[0] as List<AdminHotelItem>;
        _orders = results[1] as List<Map<String, dynamic>>;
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

  Future<void> _loadOrders() async {
    setState(() => _isLoading = true);
    try {
      final orders = await _ds.fetchAllOrders(
        hotelId: _selectedHotelId,
        dateFilter: _dateFilter,
        status: _statusFilter,
      );
      if (!mounted) return;
      setState(() {
        _orders = orders;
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

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Padding(
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: DropdownButtonFormField<String?>(
                        initialValue: _selectedHotelId,
                        decoration: const InputDecoration(
                          labelText: 'Filter by Hotel',
                          prefixIcon: Icon(Icons.apartment_outlined),
                        ),
                        items: [
                          const DropdownMenuItem<String?>(
                            value: null,
                            child: Text('All Hotels'),
                          ),
                          ..._hotels.map(
                            (h) => DropdownMenuItem<String?>(
                              value: h.id,
                              child: Text('${h.name} (${h.hotelCode})'),
                            ),
                          ),
                        ],
                        onChanged: (v) {
                          setState(() => _selectedHotelId = v);
                          _loadOrders();
                        },
                      ),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    IconButton(
                      onPressed: _loadOrders,
                      icon: const Icon(Icons.refresh),
                      tooltip: 'Refresh Orders',
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.sm),
                Wrap(
                  spacing: AppSpacing.xs,
                  runSpacing: AppSpacing.xs,
                  children: [
                    ChoiceChip(
                      label: const Text('All Time'),
                      selected: _dateFilter == 'all',
                      onSelected: (_) {
                        setState(() => _dateFilter = 'all');
                        _loadOrders();
                      },
                    ),
                    ChoiceChip(
                      label: const Text('Today'),
                      selected: _dateFilter == 'today',
                      onSelected: (_) {
                        setState(() => _dateFilter = 'today');
                        _loadOrders();
                      },
                    ),
                    for (final st in [
                      null,
                      'PENDING',
                      'PREPARING',
                      'SERVED',
                      'PAID',
                      'CANCELLED',
                      'REJECTED',
                    ])
                      ChoiceChip(
                        label: Text(st ?? 'All Status'),
                        selected: _statusFilter == st,
                        onSelected: (_) {
                          setState(() => _statusFilter = st);
                          _loadOrders();
                        },
                      ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          Expanded(
            child: _isLoading
                ? const AppLoadingIndicator(message: 'Loading hotel orders...')
                : _error != null
                ? AppEmptyState(
                    icon: Icons.error_outline,
                    title: 'Failed to load orders',
                    message: _error!,
                    actionLabel: 'Retry',
                    onAction: _loadOrders,
                  )
                : _orders.isEmpty
                ? const AppEmptyState(
                    icon: Icons.receipt_long_outlined,
                    title: 'No orders found',
                    message: 'Try adjusting the hotel, date, or status filter.',
                  )
                : RefreshIndicator(
                    onRefresh: _loadOrders,
                    child: ListView.separated(
                      itemCount: _orders.length,
                      separatorBuilder: (_, _) =>
                          const SizedBox(height: AppSpacing.sm),
                      itemBuilder: (context, index) {
                        final order = _orders[index];
                        final hotel = order['hotel'] as Map<String, dynamic>?;
                        final table = order['table'] as Map<String, dynamic>?;
                        final status = (order['status'] as String?) ?? 'PENDING';
                        final isPaid = status == 'PAID';
                        final hotelId =
                            (order['hotelId'] as String?) ??
                            (hotel?['id'] as String?) ??
                            '';
                        final currency =
                            (hotel?['currency'] as String?) ?? 'INR';
                        final items = order['items'] as List<dynamic>? ?? [];
                        return AppCard(
                          child: ListTile(
                            leading: CircleAvatar(
                              backgroundColor: AppColors.primaryContainer,
                              child: Text(
                                'T${table?['tableNumber'] ?? '-'}',
                                style: const TextStyle(
                                  color: AppColors.primary,
                                  fontWeight: FontWeight.w700,
                                  fontSize: 12,
                                ),
                              ),
                            ),
                            title: Text(
                              '${hotel?['name'] ?? 'Hotel'} • #${order['orderNumber'] ?? order['id']}',
                              style: textTheme.titleSmall,
                            ),
                            subtitle: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  '${items.length} items • $currency ${order['totalAmount'] ?? '0.00'}'
                                  '${order['customerName'] != null ? ' • ${order['customerName']}' : ''}',
                                ),
                                if (extractOrderTimestamp(order) != null) ...[
                                  const SizedBox(height: 4),
                                  OrderDateTimeBadge(
                                    timestamp: extractOrderTimestamp(order),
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
                                      : status == 'CANCELLED' ||
                                              status == 'REJECTED'
                                          ? AppStatusTone.error
                                          : AppStatusTone.info,
                                ),
                                if (hotelId.isNotEmpty) ...[
                                  const SizedBox(width: AppSpacing.xs),
                                  IconButton(
                                    icon: const Icon(Icons.print_outlined),
                                    tooltip: 'Print KOT',
                                    onPressed: () async {
                                      final kot =
                                          await _ds.fetchHotelOrderKot(
                                        hotelId,
                                        order['id'].toString(),
                                      );
                                      if (!context.mounted) return;
                                      await KotPrintService.showKotPrintDialog(
                                        context,
                                        kot,
                                      );
                                    },
                                  ),
                                ],
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}
