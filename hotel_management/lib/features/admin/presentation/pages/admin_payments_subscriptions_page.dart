import 'package:flutter/material.dart';
import 'package:hotel_management/app/di/injection_container.dart';
import 'package:hotel_management/core/errors/exceptions.dart';
import 'package:hotel_management/core/theme/app_colors.dart';
import 'package:hotel_management/core/theme/app_spacing.dart';
import 'package:hotel_management/core/widgets/app_button.dart';
import 'package:hotel_management/core/widgets/app_card.dart';
import 'package:hotel_management/core/widgets/app_loading_indicator.dart';
import 'package:hotel_management/core/widgets/app_state_view.dart';
import 'package:hotel_management/core/widgets/app_status_badge.dart';
import 'package:hotel_management/features/admin/data/datasources/admin_remote_datasource.dart';
import 'package:hotel_management/features/admin/presentation/pages/admin_plans_page.dart';

class AdminPaymentsSubscriptionsPage extends StatefulWidget {
  const AdminPaymentsSubscriptionsPage({super.key});

  @override
  State<AdminPaymentsSubscriptionsPage> createState() =>
      _AdminPaymentsSubscriptionsPageState();
}

class _AdminPaymentsSubscriptionsPageState
    extends State<AdminPaymentsSubscriptionsPage>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;
  final AdminRemoteDataSource _ds = sl<AdminRemoteDataSource>();

  bool _isLoading = true;
  String? _error;

  List<Map<String, dynamic>> _subscriptions = [];
  String? _subStatusFilter;
  String? _subTypeFilter;
  bool _expiringSoonOnly = false;

  List<Map<String, dynamic>> _transactions = [];
  String? _txStatusFilter;
  String? _txTypeFilter;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
    _loadData();
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _loadData() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final results = await Future.wait([
        _ds.fetchSubscriptions(
          status: _subStatusFilter,
          subscriptionType: _subTypeFilter,
          expiringSoon: _expiringSoonOnly,
        ),
        _ds.fetchTransactions(
          status: _txStatusFilter,
          transactionType: _txTypeFilter,
        ),
      ]);
      if (!mounted) return;
      setState(() {
        _subscriptions = results[0];
        _transactions = results[1];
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

  Future<void> _extendSubscription(String hotelId) async {
    final daysCtrl = TextEditingController(text: '30');
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Extend Hotel Subscription'),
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
              await _ds.extendHotelSubscription(hotelId, extraDays: days);
              if (mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text('Extended by $days days')),
                );
              }
              await _loadData();
            },
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Material(
          color: AppColors.surface,
          child: TabBar(
            controller: _tabController,
            tabs: const [
              Tab(
                icon: Icon(Icons.card_membership_outlined),
                text: 'Hotel Subscriptions',
              ),
              Tab(
                icon: Icon(Icons.payments_outlined),
                text: 'All Payments',
              ),
              Tab(
                icon: Icon(Icons.workspace_premium_outlined),
                text: 'Plans',
              ),
            ],
          ),
        ),
        Expanded(
          child: TabBarView(
            controller: _tabController,
            children: [
              _buildSubscriptionsTab(),
              _buildTransactionsTab(),
              const AdminPlansPage(),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildSubscriptionsTab() {
    if (_isLoading) {
      return const AppLoadingIndicator(message: 'Loading subscriptions...');
    }
    if (_error != null) {
      return AppEmptyState(
        icon: Icons.error_outline,
        title: 'Failed to load subscriptions',
        message: _error!,
        actionLabel: 'Retry',
        onAction: _loadData,
      );
    }

    return Padding(
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: AppSpacing.xs,
            runSpacing: AppSpacing.xs,
            children: [
              for (final st in [null, 'ACTIVE', 'EXPIRED', 'CANCELLED'])
                ChoiceChip(
                  label: Text(st ?? 'All Status'),
                  selected: _subStatusFilter == st,
                  onSelected: (_) {
                    setState(() => _subStatusFilter = st);
                    _loadData();
                  },
                ),
              for (final tp in [null, 'PAID', 'FREE'])
                ChoiceChip(
                  label: Text(tp ?? 'All Types'),
                  selected: _subTypeFilter == tp,
                  onSelected: (_) {
                    setState(() => _subTypeFilter = tp);
                    _loadData();
                  },
                ),
              FilterChip(
                label: const Text('Expiring Soon'),
                selected: _expiringSoonOnly,
                onSelected: (v) {
                  setState(() => _expiringSoonOnly = v);
                  _loadData();
                },
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          Expanded(
            child: _subscriptions.isEmpty
                ? const AppEmptyState(
                    icon: Icons.card_membership_outlined,
                    title: 'No subscriptions found',
                    message: 'Try clearing filters or assign a plan to a hotel.',
                  )
                : RefreshIndicator(
                    onRefresh: _loadData,
                    child: ListView.separated(
                      itemCount: _subscriptions.length,
                      separatorBuilder: (_, _) =>
                          const SizedBox(height: AppSpacing.sm),
                      itemBuilder: (context, index) {
                        final sub = _subscriptions[index];
                        final hotel = sub['hotel'] as Map<String, dynamic>?;
                        final plan = sub['plan'] as Map<String, dynamic>?;
                        final hotelId =
                            (sub['hotelId'] as String?) ??
                            (hotel?['id'] as String?) ??
                            '';
                        final status = (sub['status'] as String?) ?? 'ACTIVE';
                        return AppCard(
                          child: ListTile(
                            title: Text(
                              '${hotel?['name'] ?? 'Hotel'} • ${plan?['name'] ?? 'Plan'}',
                              style: Theme.of(context).textTheme.titleSmall,
                            ),
                            subtitle: Text(
                              'Type: ${sub['subscriptionType'] ?? '-'} • Expires: ${sub['expiresAt'] ?? 'Permanent'}',
                            ),
                            trailing: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                AppStatusBadge(
                                  label: status,
                                  tone: status == 'ACTIVE'
                                      ? AppStatusTone.success
                                      : status == 'EXPIRED'
                                      ? AppStatusTone.error
                                      : AppStatusTone.warning,
                                ),
                                if (hotelId.isNotEmpty) ...[
                                  const SizedBox(width: AppSpacing.xs),
                                  IconButton(
                                    icon: const Icon(Icons.more_time),
                                    tooltip: 'Extend Days',
                                    onPressed: () =>
                                        _extendSubscription(hotelId),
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

  Widget _buildTransactionsTab() {
    if (_isLoading) {
      return const AppLoadingIndicator(message: 'Loading payments...');
    }
    if (_error != null) {
      return AppEmptyState(
        icon: Icons.error_outline,
        title: 'Failed to load payments',
        message: _error!,
        actionLabel: 'Retry',
        onAction: _loadData,
      );
    }

    return Padding(
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: AppSpacing.xs,
            runSpacing: AppSpacing.xs,
            children: [
              for (final st in [null, 'SUCCESS', 'PENDING', 'FAILED', 'REFUNDED'])
                ChoiceChip(
                  label: Text(st ?? 'All Status'),
                  selected: _txStatusFilter == st,
                  onSelected: (_) {
                    setState(() => _txStatusFilter = st);
                    _loadData();
                  },
                ),
              for (final tp in [
                null,
                'ORDER_PAYMENT',
                'SUBSCRIPTION_PAYMENT',
              ])
                ChoiceChip(
                  label: Text(tp ?? 'All Types'),
                  selected: _txTypeFilter == tp,
                  onSelected: (_) {
                    setState(() => _txTypeFilter = tp);
                    _loadData();
                  },
                ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          Expanded(
            child: _transactions.isEmpty
                ? const AppEmptyState(
                    icon: Icons.payments_outlined,
                    title: 'No payment transactions found',
                    message: 'Try adjusting status or transaction type filters.',
                  )
                : RefreshIndicator(
                    onRefresh: _loadData,
                    child: ListView.separated(
                      itemCount: _transactions.length,
                      separatorBuilder: (_, _) =>
                          const SizedBox(height: AppSpacing.sm),
                      itemBuilder: (context, index) {
                        final tx = _transactions[index];
                        final hotel = tx['hotel'] as Map<String, dynamic>?;
                        final status = (tx['status'] as String?) ?? 'PENDING';
                        return AppCard(
                          child: ListTile(
                            title: Text(
                              '${hotel?['name'] ?? 'Platform'} • ${tx['currency'] ?? 'INR'} ${tx['amount'] ?? '0.00'}',
                              style: Theme.of(context).textTheme.titleSmall,
                            ),
                            subtitle: Text(
                              '${tx['transactionType'] ?? '-'} • Gateway: ${tx['gateway'] ?? '-'}',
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
