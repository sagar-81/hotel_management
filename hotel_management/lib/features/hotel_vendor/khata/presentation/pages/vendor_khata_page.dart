import 'dart:async';

import 'package:flutter/material.dart';
import 'package:hotel_management/app/di/injection_container.dart';
import 'package:hotel_management/core/errors/exceptions.dart';
import 'package:hotel_management/core/network/api_client.dart';
import 'package:hotel_management/core/network/api_endpoints.dart';
import 'package:hotel_management/core/theme/app_colors.dart';
import 'package:hotel_management/core/theme/app_spacing.dart';
import 'package:hotel_management/core/utils/external_launcher.dart';
import 'package:hotel_management/core/utils/input_validators.dart';
import 'package:hotel_management/core/widgets/app_button.dart';
import 'package:hotel_management/core/widgets/app_card.dart';
import 'package:hotel_management/core/widgets/app_loading_indicator.dart';
import 'package:hotel_management/core/widgets/app_state_view.dart';
import 'package:hotel_management/core/widgets/app_status_badge.dart';
import 'package:hotel_management/core/widgets/app_text_field.dart';
import 'package:hotel_management/core/widgets/order_date_time_badge.dart';

/// Regular customer credit ("Udhar / Khata") ledger for hotel vendors.
/// Shows summary totals, searchable customer accounts, bill dates/numbers,
/// and instant Cash/UPI settlement recording.
class VendorKhataPage extends StatefulWidget {
  const VendorKhataPage({super.key});

  @override
  State<VendorKhataPage> createState() => _VendorKhataPageState();
}

class _VendorKhataPageState extends State<VendorKhataPage> {
  final ApiClient _api = sl<ApiClient>();
  final TextEditingController _searchCtrl = TextEditingController();
  Timer? _searchDebounce;

  bool _loading = true;
  String? _error;
  Map<String, dynamic> _summary = const {};
  List<Map<String, dynamic>> _customers = [];
  bool _pendingOnly = false;

  @override
  void initState() {
    super.initState();
    _searchCtrl.addListener(() {
      _searchDebounce?.cancel();
      _searchDebounce = Timer(const Duration(milliseconds: 300), () {
        if (mounted) _loadKhata(showSpinner: false);
      });
    });
    _loadKhata();
  }

  @override
  void dispose() {
    _searchDebounce?.cancel();
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadKhata({bool showSpinner = true}) async {
    if (showSpinner && mounted) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }
    try {
      final res = await _api.get<Map<String, dynamic>>(
        ApiEndpoints.vendorKhata,
        queryParameters: {
          if (_searchCtrl.text.trim().isNotEmpty)
            'search': _searchCtrl.text.trim(),
        },
      );
      final data = res.data?['data'] as Map<String, dynamic>? ?? const {};
      if (!mounted) return;
      setState(() {
        _summary =
            data['summary'] as Map<String, dynamic>? ?? const {};
        _customers = (data['customers'] as List<dynamic>? ?? [])
            .whereType<Map<String, dynamic>>()
            .toList();
        _loading = false;
        _error = null;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = formatErrorMessage(e);
      });
    }
  }

  Future<void> _showReceivePaymentDialog(Map<String, dynamic> customer) async {
    final name = customer['customerName']?.toString() ?? 'Regular Customer';
    final phone = customer['customerPhone']?.toString() ?? '';
    final balance = double.tryParse('${customer['balance'] ?? 0}') ?? 0;

    final amtCtrl = TextEditingController(
      text: balance > 0 ? balance.toStringAsFixed(2) : '',
    );
    final noteCtrl = TextEditingController();
    String method = 'CASH';
    String? err;
    bool saving = false;

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: Text('Receive Khata Payment • $name'),
          content: SizedBox(
            width: 380,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'Mobile: $phone • Pending Balance: ₹${balance.toStringAsFixed(2)}',
                    style: Theme.of(ctx).textTheme.bodyMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: const Color(0xFFB45309),
                    ),
                  ),
                  const SizedBox(height: 12),
                  AppTextField(
                    controller: amtCtrl,
                    label: 'Amount Received (₹) *',
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    inputFormatters: AppInputValidators.priceFormatters,
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    initialValue: method,
                    decoration: const InputDecoration(
                      labelText: 'Payment Mode',
                      border: OutlineInputBorder(),
                    ),
                    items: const [
                      DropdownMenuItem(value: 'CASH', child: Text('Cash')),
                      DropdownMenuItem(value: 'UPI', child: Text('UPI / QR')),
                      DropdownMenuItem(value: 'CARD', child: Text('Card')),
                    ],
                    onChanged: saving
                        ? null
                        : (v) {
                            if (v != null) setDialogState(() => method = v);
                          },
                  ),
                  const SizedBox(height: 12),
                  AppTextField(
                    controller: noteCtrl,
                    label: 'Note (optional)',
                    hintText: 'e.g. Monthly settlement / Partial cash',
                  ),
                  if (err != null) ...[
                    const SizedBox(height: 8),
                    Text(
                      err!,
                      style: TextStyle(color: Theme.of(ctx).colorScheme.error),
                    ),
                  ],
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: saving ? null : () => Navigator.of(ctx).pop(),
              child: const Text('Cancel'),
            ),
            FilledButton.icon(
              icon: const Icon(Icons.check_circle_outline, size: 18),
              label: Text(saving ? 'Saving...' : 'Save Payment'),
              onPressed: saving
                  ? null
                  : () async {
                      final amt = double.tryParse(amtCtrl.text.trim()) ?? 0;
                      if (amt <= 0) {
                        setDialogState(
                          () => err = 'Enter a valid amount greater than ₹0.',
                        );
                        return;
                      }
                      setDialogState(() {
                        saving = true;
                        err = null;
                      });
                      try {
                        await _api.post<Map<String, dynamic>>(
                          ApiEndpoints.vendorKhataSettle,
                          data: {
                            'customerPhone': phone,
                            'customerName': name,
                            'amount': double.parse(amt.toStringAsFixed(2)),
                            'paymentMethod': method,
                            if (noteCtrl.text.trim().isNotEmpty)
                              'note': noteCtrl.text.trim(),
                          },
                        );
                        if (ctx.mounted) Navigator.of(ctx).pop();
                        await _loadKhata(showSpinner: false);
                        if (mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(
                                '₹${amt.toStringAsFixed(2)} received from $name',
                              ),
                            ),
                          );
                        }
                      } catch (e) {
                        if (ctx.mounted) {
                          setDialogState(() {
                            saving = false;
                            err = formatErrorMessage(e);
                          });
                        }
                      }
                    },
            ),
          ],
        ),
      ),
    );
    amtCtrl.dispose();
    noteCtrl.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final visibleCustomers = _pendingOnly
        ? _customers
            .where((c) => (double.tryParse('${c['balance'] ?? 0}') ?? 0) > 0)
            .toList()
        : _customers;

    final pendingAmt = _summary['totalPendingAmount']?.toString() ?? '0.00';
    final totalDebit = _summary['totalDebitAmount']?.toString() ?? '0.00';
    final totalCollected =
        _summary['totalCollectedAmount']?.toString() ?? '0.00';
    final pendingCount = _summary['pendingCustomersCount'] ?? 0;

    return Padding(
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            spacing: 12,
            runSpacing: 12,
            children: [
              _SummaryGradientCard(
                title: 'Total Pending Udhar',
                value: '₹$pendingAmt',
                subtitle: '$pendingCount customers owe',
                colors: const [Color(0xFF92400E), Color(0xFFD97706)],
                icon: Icons.pending_actions_rounded,
              ),
              _SummaryGradientCard(
                title: 'Total Udhar Billed',
                value: '₹$totalDebit',
                subtitle: '${_summary['customerCount'] ?? 0} total accounts',
                colors: const [Color(0xFF1E3A8A), Color(0xFF2563EB)],
                icon: Icons.receipt_long_rounded,
              ),
              _SummaryGradientCard(
                title: 'Total Collected',
                value: '₹$totalCollected',
                subtitle: 'Settled Cash / UPI',
                colors: const [Color(0xFF065F46), Color(0xFF10B981)],
                icon: Icons.payments_rounded,
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          AppCard(
            child: Wrap(
              spacing: 10,
              runSpacing: 10,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                SizedBox(
                  width: 300,
                  child: AppTextField(
                    controller: _searchCtrl,
                    label: 'Search by customer name or mobile',
                    prefixIcon: Icons.search_rounded,
                    onFieldSubmitted: (_) => _loadKhata(showSpinner: false),
                  ),
                ),
                FilterChip(
                  label: const Text('Pending Balance Only'),
                  selected: _pendingOnly,
                  onSelected: (v) => setState(() => _pendingOnly = v),
                ),
                TextButton.icon(
                  onPressed: () => _loadKhata(),
                  icon: const Icon(Icons.refresh_rounded, size: 18),
                  label: const Text('Refresh'),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          Expanded(
            child: _loading
                ? const Center(
                    child: AppLoadingIndicator(
                      message: 'Loading Khata ledger...',
                    ),
                  )
                : _error != null
                    ? AppErrorState(
                        title: 'Unable to load Khata ledger',
                        message: _error!,
                        onRetry: () => _loadKhata(),
                      )
                    : visibleCustomers.isEmpty
                        ? const AppEmptyState(
                            icon: Icons.menu_book_outlined,
                            title: 'No Khata / Udhar accounts yet',
                            message:
                                'When regular customers eat on credit, tap "Mark Khata (Udhar)" on any unpaid order card.',
                          )
                        : ListView.separated(
                            itemCount: visibleCustomers.length,
                            separatorBuilder: (_, _) =>
                                const SizedBox(height: AppSpacing.sm),
                            itemBuilder: (ctx, idx) =>
                                _buildCustomerKhataCard(visibleCustomers[idx]),
                          ),
          ),
        ],
      ),
    );
  }

  Widget _buildCustomerKhataCard(Map<String, dynamic> c) {
    final name = c['customerName']?.toString() ?? 'Customer';
    final phone = c['customerPhone']?.toString() ?? '';
    final balanceStr = c['balance']?.toString() ?? '0.00';
    final balance = double.tryParse(balanceStr) ?? 0;
    final totalDebit = c['totalDebit']?.toString() ?? '0.00';
    final totalCredit = c['totalCredit']?.toString() ?? '0.00';
    final entries = (c['entries'] as List<dynamic>? ?? [])
        .whereType<Map<String, dynamic>>()
        .toList();

    return AppCard(
      child: ExpansionTile(
        tilePadding: EdgeInsets.zero,
        childrenPadding: const EdgeInsets.only(top: 8),
        leading: CircleAvatar(
          backgroundColor: balance > 0
              ? const Color(0xFFFEF3C7)
              : const Color(0xFFECFDF5),
          child: Text(
            name.isNotEmpty ? name[0].toUpperCase() : 'K',
            style: TextStyle(
              fontWeight: FontWeight.w900,
              color: balance > 0
                  ? const Color(0xFF92400E)
                  : const Color(0xFF047857),
            ),
          ),
        ),
        title: Row(
          children: [
            Expanded(
              child: Text(
                '$name • $phone',
                style: const TextStyle(fontWeight: FontWeight.w800),
              ),
            ),
            AppStatusBadge(
              label: balance > 0 ? 'DUE ₹$balanceStr' : 'SETTLED',
              tone: balance > 0 ? AppStatusTone.warning : AppStatusTone.success,
            ),
          ],
        ),
        subtitle: Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Wrap(
            spacing: 12,
            runSpacing: 4,
            children: [
              Text(
                'Billed: ₹$totalDebit',
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
              Text(
                'Paid: ₹$totalCredit',
                style: const TextStyle(
                  fontWeight: FontWeight.w600,
                  color: Color(0xFF047857),
                ),
              ),
              Text(
                '${entries.length} entries',
                style: TextStyle(color: AppColors.textSecondary),
              ),
            ],
          ),
        ),
        children: [
          Row(
            children: [
              if (phone.isNotEmpty)
                OutlinedButton.icon(
                  onPressed: () => launchExternalContact(
                    context,
                    uriString: 'tel:$phone',
                    displayValue: phone,
                  ),
                  icon: const Icon(Icons.call_rounded, size: 16),
                  label: const Text('Call Customer'),
                ),
              const SizedBox(width: 8),
              if (balance > 0)
                AppButton(
                  label: 'Receive Payment',
                  icon: Icons.payments_outlined,
                  fullWidth: false,
                  onPressed: () => _showReceivePaymentDialog(c),
                ),
            ],
          ),
          const Divider(height: 18),
          ...entries.map((entry) {
            final isDebit = entry['entryType'] == 'DEBIT';
            final orderNo = entry['orderNumber']?.toString();
            final ts = extractOrderTimestamp(entry);
            return Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(
                children: [
                  Icon(
                    isDebit
                        ? Icons.arrow_upward_rounded
                        : Icons.check_circle_rounded,
                    size: 18,
                    color: isDebit
                        ? const Color(0xFFB45309)
                        : AppColors.success,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          isDebit
                              ? 'Udhar Bill${orderNo != null ? ' • #$orderNo' : ''}'
                              : 'Payment (${entry['paymentMethod'] ?? 'CASH'})',
                          style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 13,
                          ),
                        ),
                        if (ts != null) ...[
                          const SizedBox(height: 2),
                          OrderDateTimeBadge(timestamp: ts, compact: true),
                        ],
                        if (entry['note'] != null &&
                            entry['note'].toString().trim().isNotEmpty)
                          Text(
                            entry['note'].toString(),
                            style: TextStyle(
                              fontSize: 12,
                              color: AppColors.textSecondary,
                            ),
                          ),
                      ],
                    ),
                  ),
                  Text(
                    '${isDebit ? '+' : '-'}₹${entry['amount'] ?? '0.00'}',
                    style: TextStyle(
                      fontWeight: FontWeight.w800,
                      color: isDebit
                          ? const Color(0xFFB45309)
                          : AppColors.success,
                    ),
                  ),
                ],
              ),
            );
          }),
        ],
      ),
    );
  }
}

class _SummaryGradientCard extends StatelessWidget {
  const _SummaryGradientCard({
    required this.title,
    required this.value,
    required this.subtitle,
    required this.colors,
    required this.icon,
  });

  final String title;
  final String value;
  final String subtitle;
  final List<Color> colors;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 240,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        gradient: LinearGradient(colors: colors),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.18),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, color: Colors.white, size: 22),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    color: Colors.white70,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  value,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 20,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                Text(
                  subtitle,
                  style: const TextStyle(
                    color: Colors.white70,
                    fontSize: 11,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
