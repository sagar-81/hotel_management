import 'package:flutter/material.dart';
import 'package:hotel_management/app/di/injection_container.dart';
import 'package:hotel_management/core/theme/app_colors.dart';
import 'package:hotel_management/core/theme/app_spacing.dart';
import 'package:hotel_management/core/widgets/app_button.dart';
import 'package:hotel_management/core/widgets/app_card.dart';
import 'package:hotel_management/core/widgets/app_loading_indicator.dart';
import 'package:hotel_management/core/widgets/app_state_view.dart';
import 'package:hotel_management/core/widgets/app_status_badge.dart';
import 'package:hotel_management/features/admin/data/datasources/admin_remote_datasource.dart';
import 'package:hotel_management/features/admin/data/models/admin_models.dart';

class AdminHotelOperationsPage extends StatefulWidget {
  const AdminHotelOperationsPage({required this.hotel, super.key});

  final AdminHotelItem hotel;

  @override
  State<AdminHotelOperationsPage> createState() =>
      _AdminHotelOperationsPageState();
}

class _AdminHotelOperationsPageState extends State<AdminHotelOperationsPage>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;
  final AdminRemoteDataSource _ds = sl<AdminRemoteDataSource>();

  bool _isLoading = true;
  String? _error;

  // Orders tab state
  Map<String, dynamic> _todaySummary = {};
  List<Map<String, dynamic>> _orders = [];
  String _orderDateFilter = 'all';
  String? _orderStatusFilter;

  // Tables & Analytics tab state
  String _analyticsRange = 'today';
  Map<String, dynamic> _tableAnalytics = {};

  // Payments & Subscription tab state
  List<Map<String, dynamic>> _transactions = [];
  List<SubscriptionPlanItem> _plans = [];

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
    _loadAll();
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _loadAll() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final results = await Future.wait([
        _ds.fetchHotelTodayOrderSummary(widget.hotel.id),
        _ds.fetchHotelOrders(
          widget.hotel.id,
          dateFilter: _orderDateFilter,
          status: _orderStatusFilter,
        ),
        _ds.fetchHotelTableAnalytics(widget.hotel.id, range: _analyticsRange),
        _ds.fetchTransactions(hotelId: widget.hotel.id),
        _ds.fetchSubscriptionPlans(),
      ]);
      if (!mounted) return;
      setState(() {
        _todaySummary = results[0] as Map<String, dynamic>;
        _orders = results[1] as List<Map<String, dynamic>>;
        _tableAnalytics = results[2] as Map<String, dynamic>;
        _transactions = results[3] as List<Map<String, dynamic>>;
        _plans = results[4] as List<SubscriptionPlanItem>;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString();
        _isLoading = false;
      });
    }
  }

  Future<void> _reloadOrders() async {
    try {
      final orders = await _ds.fetchHotelOrders(
        widget.hotel.id,
        dateFilter: _orderDateFilter,
        status: _orderStatusFilter,
      );
      if (!mounted) return;
      setState(() => _orders = orders);
    } catch (e) {
      _showSnack(e.toString(), isError: true);
    }
  }

  Future<void> _reloadAnalytics() async {
    try {
      final analytics = await _ds.fetchHotelTableAnalytics(
        widget.hotel.id,
        range: _analyticsRange,
      );
      if (!mounted) return;
      setState(() => _tableAnalytics = analytics);
    } catch (e) {
      _showSnack(e.toString(), isError: true);
    }
  }

  void _showSnack(String msg, {bool isError = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg),
        backgroundColor: isError ? AppColors.error : AppColors.success,
      ),
    );
  }

  Future<void> _showBulkAddTablesDialog() async {
    final countCtrl = TextEditingController(text: '5');
    final capCtrl = TextEditingController(text: '4');
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Increase Hotel Tables'),
        content: SizedBox(
          width: 360,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: countCtrl,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Number of tables to add (1-50)',
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              TextField(
                controller: capCtrl,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Seats per table',
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cancel'),
          ),
          AppButton(
            label: 'Create Tables',
            fullWidth: false,
            onPressed: () async {
              final count = int.tryParse(countCtrl.text.trim()) ?? 0;
              final cap = int.tryParse(capCtrl.text.trim()) ?? 4;
              if (count < 1 || count > 50) return;
              Navigator.of(ctx).pop();
              try {
                await _ds.bulkAddHotelTables(
                  widget.hotel.id,
                  count: count,
                  capacity: cap,
                );
                _showSnack('$count tables added successfully');
                await _reloadAnalytics();
              } catch (e) {
                _showSnack(e.toString(), isError: true);
              }
            },
          ),
        ],
      ),
    );
  }

  Future<void> _showTableQrDialog(String tableId, String tableNumber) async {
    try {
      var qrData = await _ds.fetchHotelTableLatestQr(widget.hotel.id, tableId);
      if (!mounted) return;
      await showDialog<void>(
        context: context,
        builder: (ctx) => StatefulBuilder(
          builder: (ctx, setDialogState) {
            final url =
                (qrData['qrUrl'] as String?) ??
                (qrData['deepLink'] as String?) ??
                (qrData['qrToken'] as String?) ??
                '';
            return AlertDialog(
              title: Text('Table $tableNumber — Latest QR'),
              content: SizedBox(
                width: 340,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(AppSpacing.md),
                      decoration: BoxDecoration(
                        color: AppColors.primaryContainer,
                        borderRadius: BorderRadius.circular(
                          AppSpacing.radiusMd,
                        ),
                        border: Border.all(color: AppColors.border),
                      ),
                      child: Column(
                        children: [
                          const Icon(
                            Icons.qr_code_2,
                            size: 96,
                            color: AppColors.primary,
                          ),
                          const SizedBox(height: AppSpacing.xs),
                          SelectableText(
                            url,
                            style: Theme.of(context).textTheme.bodySmall,
                            textAlign: TextAlign.center,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    SelectableText(
                      'Token: ${qrData['publicToken'] ?? '-'}',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      'Printable SVG endpoint: /admin/hotels/${widget.hotel.id}/tables/$tableId/qr/download',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () async {
                    final nextQr = await _ds.regenerateHotelTableQr(
                      widget.hotel.id,
                      tableId,
                    );
                    setDialogState(() => qrData = nextQr);
                    _showSnack('QR regenerated for Table $tableNumber');
                  },
                  child: const Text('Regenerate QR'),
                ),
                AppButton(
                  label: 'Close',
                  fullWidth: false,
                  onPressed: () => Navigator.of(ctx).pop(),
                ),
              ],
            );
          },
        ),
      );
    } catch (e) {
      _showSnack(e.toString(), isError: true);
    }
  }

  Future<void> _showAssignSubscriptionDialog() async {
    if (_plans.isEmpty) {
      _showSnack('No subscription plans found', isError: true);
      return;
    }
    var selectedPlanId = _plans.first.id;
    var selectedType = 'PAID';

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: Text('Assign Plan — ${widget.hotel.name}'),
          content: SizedBox(
            width: 380,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                DropdownButtonFormField<String>(
                  initialValue: selectedPlanId,
                  decoration: const InputDecoration(labelText: 'Plan'),
                  items: _plans
                      .map(
                        (p) => DropdownMenuItem(
                          value: p.id,
                          child: Text(
                            '${p.name} (${p.monthlyPrice}/mo • ${p.planType})',
                          ),
                        ),
                      )
                      .toList(),
                  onChanged: (v) {
                    if (v != null) setDialogState(() => selectedPlanId = v);
                  },
                ),
                const SizedBox(height: AppSpacing.sm),
                DropdownButtonFormField<String>(
                  initialValue: selectedType,
                  decoration: const InputDecoration(labelText: 'Type'),
                  items: const [
                    DropdownMenuItem(value: 'PAID', child: Text('PAID')),
                    DropdownMenuItem(value: 'FREE', child: Text('FREE')),
                  ],
                  onChanged: (v) {
                    if (v != null) setDialogState(() => selectedType = v);
                  },
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('Cancel'),
            ),
            AppButton(
              label: 'Assign',
              fullWidth: false,
              onPressed: () async {
                Navigator.of(ctx).pop();
                try {
                  await _ds.assignHotelSubscription(
                    widget.hotel.id,
                    planId: selectedPlanId,
                    subscriptionType: selectedType,
                  );
                  _showSnack('Subscription assigned');
                } catch (e) {
                  _showSnack(e.toString(), isError: true);
                }
              },
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _showExtendSubscriptionDialog() async {
    final daysCtrl = TextEditingController(text: '30');
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Extend Subscription'),
        content: TextField(
          controller: daysCtrl,
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(labelText: 'Extra Days'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cancel'),
          ),
          AppButton(
            label: 'Extend',
            fullWidth: false,
            onPressed: () async {
              final days = int.tryParse(daysCtrl.text.trim()) ?? 0;
              if (days <= 0) return;
              Navigator.of(ctx).pop();
              try {
                await _ds.extendHotelSubscription(
                  widget.hotel.id,
                  extraDays: days,
                );
                _showSnack('Extended by $days days');
              } catch (e) {
                _showSnack(e.toString(), isError: true);
              }
            },
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(widget.hotel.name, style: textTheme.titleMedium),
            Text(
              '${widget.hotel.hotelCode} • ${widget.hotel.city ?? 'N/A'} • ${widget.hotel.currency}',
              style: textTheme.bodySmall,
            ),
          ],
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: AppSpacing.md),
            child: Center(
              child: AppStatusBadge(
                label: widget.hotel.status,
                tone: widget.hotel.status == 'ACTIVE'
                    ? AppStatusTone.success
                    : AppStatusTone.warning,
              ),
            ),
          ),
        ],
        bottom: TabBar(
          controller: _tabController,
          tabs: const [
            Tab(icon: Icon(Icons.receipt_long_outlined), text: 'Orders'),
            Tab(
              icon: Icon(Icons.table_restaurant_outlined),
              text: 'Tables & QR',
            ),
            Tab(
              icon: Icon(Icons.payments_outlined),
              text: 'Payments & Plan',
            ),
          ],
        ),
      ),
      body: _isLoading
          ? const AppLoadingIndicator(message: 'Loading hotel operations...')
          : _error != null
          ? AppEmptyState(
              icon: Icons.error_outline,
              title: 'Failed to load hotel data',
              message: _error!,
              actionLabel: 'Retry',
              onAction: _loadAll,
            )
          : TabBarView(
              controller: _tabController,
              children: [
                _buildOrdersTab(),
                _buildTablesTab(),
                _buildPaymentsTab(),
              ],
            ),
    );
  }

  Widget _buildOrdersTab() {
    final totalToday = _todaySummary['totalToday'] ?? 0;
    final paidToday = _todaySummary['paidToday'] ?? 0;
    final cancelledToday = _todaySummary['cancelledToday'] ?? 0;
    final todayEarnings = (_todaySummary['todayEarnings'] ?? '0.00').toString();

    return RefreshIndicator(
      onRefresh: _loadAll,
      child: ListView(
        padding: const EdgeInsets.all(AppSpacing.md),
        children: [
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.sm,
            children: [
              _MiniKpi(
                label: 'Today Orders',
                value: '$totalToday',
                color: AppColors.primary,
              ),
              _MiniKpi(
                label: 'Paid Today',
                value: '$paidToday',
                color: AppColors.success,
              ),
              _MiniKpi(
                label: 'Cancelled',
                value: '$cancelledToday',
                color: AppColors.error,
              ),
              _MiniKpi(
                label: 'Today Earnings',
                value: '${widget.hotel.currency} $todayEarnings',
                color: AppColors.info,
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          Wrap(
            spacing: AppSpacing.xs,
            runSpacing: AppSpacing.xs,
            children: [
              ChoiceChip(
                label: const Text('All Time'),
                selected: _orderDateFilter == 'all',
                onSelected: (_) {
                  setState(() => _orderDateFilter = 'all');
                  _reloadOrders();
                },
              ),
              ChoiceChip(
                label: const Text('Today Only'),
                selected: _orderDateFilter == 'today',
                onSelected: (_) {
                  setState(() => _orderDateFilter = 'today');
                  _reloadOrders();
                },
              ),
              for (final st in [null, 'PENDING', 'PAID', 'CANCELLED', 'REJECTED'])
                ChoiceChip(
                  label: Text(st ?? 'All Status'),
                  selected: _orderStatusFilter == st,
                  onSelected: (_) {
                    setState(() => _orderStatusFilter = st);
                    _reloadOrders();
                  },
                ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          if (_orders.isEmpty)
            const AppEmptyState(
              icon: Icons.receipt_long_outlined,
              title: 'No orders match filter',
              message: 'Try switching date or status filters.',
            )
          else
            ..._orders.map((order) {
              final status = (order['status'] as String?) ?? 'PENDING';
              final table = order['table'] as Map<String, dynamic>?;
              final tableNo = table?['tableNumber']?.toString() ?? '-';
              final items = order['items'] as List<dynamic>? ?? [];
              return Padding(
                padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                child: AppCard(
                  child: ListTile(
                    title: Text(
                      'Order #${order['orderNumber'] ?? order['id']} • Table $tableNo',
                      style: Theme.of(context).textTheme.titleSmall,
                    ),
                    subtitle: Text(
                      '${items.length} items • ${widget.hotel.currency} ${order['totalAmount'] ?? '0.00'}'
                      '${order['customerName'] != null ? ' • ${order['customerName']}' : ''}',
                    ),
                    trailing: AppStatusBadge(
                      label: status,
                      tone: status == 'PAID' || status == 'SERVED'
                          ? AppStatusTone.success
                          : status == 'CANCELLED' || status == 'REJECTED'
                          ? AppStatusTone.error
                          : AppStatusTone.warning,
                    ),
                  ),
                ),
              );
            }),
        ],
      ),
    );
  }

  Widget _buildTablesTab() {
    final topTable = _tableAnalytics['topTable'] as Map<String, dynamic>?;
    final tables =
        (_tableAnalytics['tables'] as List<dynamic>? ?? [])
            .cast<Map<String, dynamic>>();

    return RefreshIndicator(
      onRefresh: _reloadAnalytics,
      child: ListView(
        padding: const EdgeInsets.all(AppSpacing.md),
        children: [
          Row(
            children: [
              Expanded(
                child: Wrap(
                  spacing: AppSpacing.xs,
                  children: [
                    for (final r in [
                      ('today', 'Today'),
                      ('last_7_days', '7 Days'),
                      ('last_30_days', '30 Days'),
                      ('all_time', 'All History'),
                    ])
                      ChoiceChip(
                        label: Text(r.$2),
                        selected: _analyticsRange == r.$1,
                        onSelected: (_) {
                          setState(() => _analyticsRange = r.$1);
                          _reloadAnalytics();
                        },
                      ),
                  ],
                ),
              ),
              AppButton(
                label: 'Increase Tables',
                icon: Icons.add,
                fullWidth: false,
                onPressed: _showBulkAddTablesDialog,
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          if (topTable != null)
            AppCard(
              backgroundColor: AppColors.primaryContainer,
              borderColor: AppColors.primary.withValues(alpha: 0.3),
              child: Row(
                children: [
                  const Icon(
                    Icons.emoji_events_outlined,
                    color: AppColors.primary,
                    size: 32,
                  ),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Top Table: Table ${topTable['tableNumber']}',
                          style: Theme.of(context).textTheme.titleSmall,
                        ),
                        Text(
                          '${topTable['totalOrders']} orders • ${widget.hotel.currency} ${topTable['totalEarnings']} earned',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          const SizedBox(height: AppSpacing.md),
          if (tables.isEmpty)
            const AppEmptyState(
              icon: Icons.table_restaurant_outlined,
              title: 'No tables found',
              message: 'Use "Increase Tables" to add dining tables.',
            )
          else
            ...tables.map((t) {
              return Padding(
                padding: const EdgeInsets.only(bottom: AppSpacing.sm),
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
                      'Table ${t['tableNumber']} (Cap: ${t['capacity'] ?? 4})',
                      style: Theme.of(context).textTheme.titleSmall,
                    ),
                    subtitle: Text(
                      'Orders: ${t['totalOrders']} • Paid: ${t['paidOrders']} • Cancelled: ${t['cancelledOrders']} • Earnings: ${widget.hotel.currency} ${t['totalEarnings']}',
                    ),
                    trailing: IconButton(
                      icon: const Icon(Icons.qr_code_2),
                      tooltip: 'View / Regenerate QR',
                      onPressed: () => _showTableQrDialog(
                        t['tableId'].toString(),
                        t['tableNumber'].toString(),
                      ),
                    ),
                  ),
                ),
              );
            }),
        ],
      ),
    );
  }

  Widget _buildPaymentsTab() {
    return ListView(
      padding: const EdgeInsets.all(AppSpacing.md),
      children: [
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Subscription Controls',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: AppSpacing.sm),
              Wrap(
                spacing: AppSpacing.sm,
                runSpacing: AppSpacing.sm,
                children: [
                  AppButton(
                    label: 'Assign Plan',
                    icon: Icons.workspace_premium_outlined,
                    fullWidth: false,
                    onPressed: _showAssignSubscriptionDialog,
                  ),
                  AppButton(
                    label: 'Extend Days',
                    icon: Icons.more_time,
                    variant: AppButtonVariant.secondary,
                    fullWidth: false,
                    onPressed: _showExtendSubscriptionDialog,
                  ),
                  AppButton(
                    label: 'Activate',
                    variant: AppButtonVariant.secondary,
                    fullWidth: false,
                    onPressed: () async {
                      await _ds.updateHotelSubscriptionStatus(
                        widget.hotel.id,
                        'ACTIVE',
                      );
                      _showSnack('Subscription activated');
                    },
                  ),
                  AppButton(
                    label: 'Suspend',
                    variant: AppButtonVariant.secondary,
                    fullWidth: false,
                    onPressed: () async {
                      await _ds.updateHotelSubscriptionStatus(
                        widget.hotel.id,
                        'CANCELLED',
                      );
                      _showSnack('Subscription cancelled');
                    },
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        Text(
          'Hotel Payment Transactions',
          style: Theme.of(context).textTheme.titleMedium,
        ),
        const SizedBox(height: AppSpacing.sm),
        if (_transactions.isEmpty)
          const AppEmptyState(
            icon: Icons.payments_outlined,
            title: 'No payment transactions yet',
            message: 'Order and subscription payments will appear here.',
          )
        else
          ..._transactions.map((tx) {
            final status = (tx['status'] as String?) ?? 'PENDING';
            return Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.sm),
              child: AppCard(
                child: ListTile(
                  title: Text(
                    '${tx['transactionType'] ?? 'PAYMENT'} • ${tx['currency'] ?? widget.hotel.currency} ${tx['amount'] ?? '0.00'}',
                    style: Theme.of(context).textTheme.titleSmall,
                  ),
                  subtitle: Text(
                    'Gateway: ${tx['gateway'] ?? '-'} • Ref: ${tx['gatewayPaymentId'] ?? tx['id']}',
                  ),
                  trailing: AppStatusBadge(
                    label: status,
                    tone: status == 'SUCCESS'
                        ? AppStatusTone.success
                        : status == 'FAILED'
                        ? AppStatusTone.error
                        : AppStatusTone.warning,
                  ),
                ),
              ),
            );
          }),
      ],
    );
  }
}

class _MiniKpi extends StatelessWidget {
  const _MiniKpi({
    required this.label,
    required this.value,
    required this.color,
  });

  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 170,
      child: AppCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: Theme.of(context).textTheme.bodySmall),
            const SizedBox(height: 4),
            Text(
              value,
              style: Theme.of(
                context,
              ).textTheme.titleLarge?.copyWith(color: color),
            ),
          ],
        ),
      ),
    );
  }
}
