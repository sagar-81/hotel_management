import 'package:flutter/material.dart';
import 'package:hotel_management/app/di/injection_container.dart';
import 'package:hotel_management/core/network/api_client.dart';
import 'package:hotel_management/core/network/api_endpoints.dart';
import 'package:hotel_management/core/theme/app_colors.dart';
import 'package:hotel_management/core/theme/app_spacing.dart';
import 'package:hotel_management/core/widgets/app_button.dart';
import 'package:hotel_management/core/widgets/app_card.dart';
import 'package:hotel_management/core/widgets/app_loading_indicator.dart';
import 'package:hotel_management/core/widgets/app_status_badge.dart';
import 'package:hotel_management/core/widgets/app_text_field.dart';

class VendorTableAnalyticsPage extends StatefulWidget {
  const VendorTableAnalyticsPage({super.key});

  @override
  State<VendorTableAnalyticsPage> createState() =>
      _VendorTableAnalyticsPageState();
}

class _VendorTableAnalyticsPageState extends State<VendorTableAnalyticsPage> {
  ApiClient get _api => sl<ApiClient>();

  String _range = 'today';
  DateTime? _customDate;
  bool _loading = true;
  String? _error;
  Map<String, dynamic>? _topTable;
  List<Map<String, dynamic>> _tables = const [];
  Map<String, dynamic>? _todaySummary;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final analyticsRes = await _api.get<Map<String, dynamic>>(
        '${ApiEndpoints.vendorTablesQr}/analytics',
        queryParameters: {
          'range': _range,
          if (_range == 'custom' && _customDate != null) ...{
            'startDate': _customDate!.toIso8601String(),
            'endDate': _customDate!.toIso8601String(),
          },
        },
      );
      final ordersRes = await _api.get<Map<String, dynamic>>(
        '${ApiEndpoints.vendorOrders}/today-summary',
      );

      final aData = analyticsRes.data?['data'] as Map<String, dynamic>? ?? {};
      final oData = ordersRes.data?['data'] as Map<String, dynamic>? ?? {};
      final rawTables = aData['tables'] as List<dynamic>? ?? [];

      if (mounted) {
        setState(() {
          _loading = false;
          _topTable = aData['topTable'] as Map<String, dynamic>?;
          _tables = rawTables.cast<Map<String, dynamic>>();
          _todaySummary = oData;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _loading = false;
          _error = e.toString();
        });
      }
    }
  }

  Future<void> _showBulkAddTablesDialog() async {
    final prefixCtrl = TextEditingController(text: 'T-');
    final startCtrl = TextEditingController(text: '1');
    final countCtrl = TextEditingController(text: '5');
    final capCtrl = TextEditingController(text: '4');

    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Increase / Add Tables'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            AppTextField(controller: prefixCtrl, label: 'Prefix (e.g. T-)'),
            const SizedBox(height: AppSpacing.xs),
            AppTextField(controller: startCtrl, label: 'Start Number'),
            const SizedBox(height: AppSpacing.xs),
            AppTextField(controller: countCtrl, label: 'Number of Tables to Add'),
            const SizedBox(height: AppSpacing.xs),
            AppTextField(controller: capCtrl, label: 'Seats per Table'),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cancel'),
          ),
          AppButton(
            label: 'Add Tables',
            fullWidth: false,
            onPressed: () async {
              await _api.post<Map<String, dynamic>>(
                '${ApiEndpoints.vendorTablesQr}/bulk',
                data: {
                  'prefix': prefixCtrl.text.trim(),
                  'startNumber': int.tryParse(startCtrl.text) ?? 1,
                  'count': int.tryParse(countCtrl.text) ?? 5,
                  'capacity': int.tryParse(capCtrl.text) ?? 4,
                },
              );
              if (ctx.mounted) Navigator.of(ctx).pop();
              await _load();
            },
          ),
        ],
      ),
    );
  }

  Future<void> _showLatestQrDialog(String tableId, String tableNumber) async {
    final res = await _api.get<Map<String, dynamic>>(
      '${ApiEndpoints.vendorTablesQr}/$tableId/qr',
    );
    final qrData = res.data?['data'] as Map<String, dynamic>? ?? {};
    if (!mounted) return;

    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Latest QR — Table $tableNumber'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SelectableText('QR Link: ${qrData['qrUrl'] ?? ''}'),
            const SizedBox(height: AppSpacing.xs),
            SelectableText('Token: ${qrData['publicToken'] ?? ''}'),
            const SizedBox(height: AppSpacing.sm),
            const Text(
              'Download printable SVG from /vendor/tables/:id/qr/download',
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () async {
              await _api.post<Map<String, dynamic>>(
                '${ApiEndpoints.vendorTablesQr}/$tableId/qr',
              );
              if (ctx.mounted) Navigator.of(ctx).pop();
              await _load();
            },
            child: const Text('Regenerate QR'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Padding(
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: AppSpacing.xs,
            runSpacing: AppSpacing.xs,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              for (final r in const [
                ('today', 'Today'),
                ('yesterday', 'Yesterday'),
                ('tomorrow', 'Tomorrow'),
                ('last_7_days', '7 Days'),
                ('last_30_days', '30 Days'),
                ('all_time', 'All History'),
              ])
                ChoiceChip(
                  label: Text(r.$2),
                  selected: _range == r.$1,
                  onSelected: (_) {
                    setState(() => _range = r.$1);
                    _load();
                  },
                ),
              ActionChip(
                avatar: const Icon(Icons.calendar_today, size: 16),
                label: Text(
                  _range == 'custom' && _customDate != null
                      ? '${_customDate!.day}/${_customDate!.month}/${_customDate!.year}'
                      : 'Pick Date',
                ),
                onPressed: () async {
                  final picked = await showDatePicker(
                    context: context,
                    initialDate: _customDate ?? DateTime.now(),
                    firstDate: DateTime(2024),
                    lastDate: DateTime.now().add(const Duration(days: 365)),
                  );
                  if (picked == null) return;
                  setState(() {
                    _range = 'custom';
                    _customDate = picked;
                  });
                  await _load();
                },
              ),
              const SizedBox(width: AppSpacing.sm),
              AppButton(
                label: 'Increase Tables',
                icon: Icons.add,
                fullWidth: false,
                onPressed: _showBulkAddTablesDialog,
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          if (_todaySummary != null)
            AppCard(
              child: Wrap(
                spacing: AppSpacing.lg,
                runSpacing: AppSpacing.xs,
                children: [
                  Text(
                    "Today's Orders: ${_todaySummary!['totalToday'] ?? 0}",
                    style: textTheme.titleSmall,
                  ),
                  Text(
                    "Paid: ${_todaySummary!['paidToday'] ?? 0}",
                    style: textTheme.titleSmall?.copyWith(color: AppColors.success),
                  ),
                  Text(
                    "Cancelled: ${_todaySummary!['cancelledToday'] ?? 0}",
                    style: textTheme.titleSmall?.copyWith(color: AppColors.error),
                  ),
                  Text(
                    "Today's Earnings: \$${_todaySummary!['todayEarnings'] ?? '0.00'}",
                    style: textTheme.titleSmall?.copyWith(color: AppColors.primary),
                  ),
                  if (_topTable != null)
                    Text(
                      "Top Table: ${_topTable!['tableNumber']} (${_topTable!['totalOrders']} orders)",
                      style: textTheme.titleSmall,
                    ),
                ],
              ),
            ),
          const SizedBox(height: AppSpacing.md),
          Expanded(
            child: _loading
                ? const AppLoadingIndicator(
                    message: 'Loading table-wise analytics...',
                  )
                : _error != null
                ? Center(child: Text(_error!))
                : ListView.separated(
                    itemCount: _tables.length,
                    separatorBuilder: (_, _) =>
                        const SizedBox(height: AppSpacing.xs),
                    itemBuilder: (ctx, i) {
                      final t = _tables[i];
                      return AppCard(
                        child: ListTile(
                          title: Text(
                            'Table ${t['tableNumber']} (${t['capacity']} seats)',
                            style: textTheme.titleSmall,
                          ),
                          subtitle: Text(
                            'Orders: ${t['totalOrders']} • Paid: ${t['paidOrders']} • Cancelled: ${t['cancelledOrders']} • Earnings: \$${t['totalEarnings']}',
                          ),
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              AppStatusBadge(
                                label: 'Today: \$${t['todayEarnings']}',
                                tone: AppStatusTone.success,
                              ),
                              const SizedBox(width: AppSpacing.xs),
                              IconButton(
                                tooltip: 'Latest Table QR',
                                icon: const Icon(Icons.qr_code_2),
                                onPressed: () => _showLatestQrDialog(
                                  t['tableId'] as String,
                                  t['tableNumber'] as String,
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}
