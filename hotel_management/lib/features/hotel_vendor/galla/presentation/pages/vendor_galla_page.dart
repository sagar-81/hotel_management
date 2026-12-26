import 'package:flutter/material.dart';
import 'package:hotel_management/app/di/injection_container.dart';
import 'package:hotel_management/core/errors/exceptions.dart';
import 'package:hotel_management/core/network/api_client.dart';
import 'package:hotel_management/core/network/api_endpoints.dart';
import 'package:hotel_management/core/theme/app_colors.dart';
import 'package:hotel_management/core/theme/app_spacing.dart';
import 'package:hotel_management/core/utils/input_validators.dart';
import 'package:hotel_management/core/widgets/app_button.dart';
import 'package:hotel_management/core/widgets/app_card.dart';
import 'package:hotel_management/core/widgets/app_dialog.dart';
import 'package:hotel_management/core/widgets/app_loading_indicator.dart';
import 'package:hotel_management/core/widgets/app_state_view.dart';
import 'package:hotel_management/core/widgets/app_status_badge.dart';
import 'package:hotel_management/core/widgets/app_text_field.dart';
import 'package:hotel_management/core/widgets/dashboard_stat_card.dart';

/// Daily Cash Drawer ("Galla / गल्ला हिशोब") & Mandi Expense Book.
class VendorGallaPage extends StatefulWidget {
  const VendorGallaPage({super.key});

  @override
  State<VendorGallaPage> createState() => _VendorGallaPageState();
}

class _VendorGallaPageState extends State<VendorGallaPage> {
  final ApiClient _api = sl<ApiClient>();
  bool _loading = true;
  String? _error;
  Map<String, dynamic> _summary = const {};
  List<Map<String, dynamic>> _expenses = [];
  List<Map<String, dynamic>> _history = [];
  String _selectedDate = _todayStr();

  static String _fmtDate(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  static String _todayStr() => _fmtDate(DateTime.now());

  Future<void> _shiftDate(int days) async {
    final parsed = DateTime.tryParse(_selectedDate) ?? DateTime.now();
    setState(() => _selectedDate = _fmtDate(parsed.add(Duration(days: days))));
    await _loadGalla();
  }

  Future<void> _pickCalendarDate() async {
    final initial = DateTime.tryParse(_selectedDate) ?? DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(2024),
      lastDate: DateTime.now().add(const Duration(days: 365)),
    );
    if (picked == null || !mounted) return;
    setState(() => _selectedDate = _fmtDate(picked));
    await _loadGalla();
  }

  @override
  void initState() {
    super.initState();
    _loadGalla();
  }

  Future<void> _loadGalla({bool showSpinner = true}) async {
    if (showSpinner && mounted) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }
    try {
      final res = await _api.get<Map<String, dynamic>>(
        ApiEndpoints.vendorGalla,
        queryParameters: {'date': _selectedDate},
      );
      final data = res.data?['data'] as Map<String, dynamic>? ?? const {};
      if (!mounted) return;
      setState(() {
        _summary = data['summary'] as Map<String, dynamic>? ?? const {};
        _expenses = (data['expenses'] as List<dynamic>? ?? [])
            .whereType<Map<String, dynamic>>()
            .toList();
        _history = (data['history'] as List<dynamic>? ?? [])
            .whereType<Map<String, dynamic>>()
            .toList();
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = formatErrorMessage(e);
      });
    }
  }

  Future<void> _showOpeningCashDialog() async {
    final ctrl = TextEditingController(
      text: _summary['openingCash']?.toString() ?? '0.00',
    );
    bool saving = false;
    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: const Text('Set Morning Opening Cash (गल्ला)'),
          content: AppTextField(
            controller: ctrl,
            label: 'Opening Drawer Cash (₹)',
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            inputFormatters: AppInputValidators.priceFormatters,
          ),
          actions: [
            TextButton(
              onPressed: saving ? null : () => Navigator.of(ctx).pop(),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: saving
                  ? null
                  : () async {
                      setDialogState(() => saving = true);
                      try {
                        await _api.post<Map<String, dynamic>>(
                          ApiEndpoints.vendorGallaOpening,
                          data: {
                            'date': _selectedDate,
                            'openingCash':
                                double.tryParse(ctrl.text.trim()) ?? 0.0,
                          },
                        );
                        if (ctx.mounted) Navigator.of(ctx).pop();
                        await _loadGalla(showSpinner: false);
                      } catch (e) {
                        if (ctx.mounted) {
                          setDialogState(() => saving = false);
                          ScaffoldMessenger.of(ctx).showSnackBar(
                            SnackBar(content: Text(formatErrorMessage(e))),
                          );
                        }
                      }
                    },
              child: Text(saving ? 'Saving...' : 'Save Opening Cash'),
            ),
          ],
        ),
      ),
    );
    ctrl.dispose();
  }

  Future<void> _showAddExpenseDialog() async {
    const categories = [
      'Mandi / Vegetables',
      'Milk & Dairy',
      'Gas / Fuel',
      'Kirana / Masala',
      'Staff Tea / Food',
      'Maintenance',
      'Other',
    ];
    String category = categories.first;
    String mode = 'CASH';
    final titleCtrl = TextEditingController();
    final amtCtrl = TextEditingController();
    final noteCtrl = TextEditingController();
    String? err;
    bool saving = false;

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: const Text('Add Daily Expense (खर्च)'),
          content: SizedBox(
            width: 380,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  DropdownButtonFormField<String>(
                    initialValue: category,
                    decoration: const InputDecoration(
                      labelText: 'Category',
                      border: OutlineInputBorder(),
                    ),
                    items: categories
                        .map((c) => DropdownMenuItem(value: c, child: Text(c)))
                        .toList(),
                    onChanged: saving
                        ? null
                        : (v) {
                            if (v != null) setDialogState(() => category = v);
                          },
                  ),
                  const SizedBox(height: 10),
                  AppTextField(
                    controller: titleCtrl,
                    label: 'Item / Reason *',
                    hintText: 'e.g. 5kg Tomato & Onion / 10L Milk',
                  ),
                  const SizedBox(height: 10),
                  AppTextField(
                    controller: amtCtrl,
                    label: 'Amount (₹) *',
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    inputFormatters: AppInputValidators.priceFormatters,
                  ),
                  const SizedBox(height: 10),
                  SegmentedButton<String>(
                    segments: const [
                      ButtonSegment(value: 'CASH', label: Text('Cash Galla')),
                      ButtonSegment(value: 'UPI', label: Text('UPI / Bank')),
                    ],
                    selected: {mode},
                    onSelectionChanged: saving
                        ? null
                        : (s) => setDialogState(() => mode = s.first),
                  ),
                  const SizedBox(height: 10),
                  AppTextField(
                    controller: noteCtrl,
                    label: 'Note (optional)',
                  ),
                  if (err != null) ...[
                    const SizedBox(height: 8),
                    Text(err!, style: TextStyle(color: AppColors.error)),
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
            FilledButton(
              onPressed: saving
                  ? null
                  : () async {
                      final title = titleCtrl.text.trim();
                      final amt = double.tryParse(amtCtrl.text.trim()) ?? 0;
                      if (title.length < 2) {
                        setDialogState(() => err = 'Enter expense item name.');
                        return;
                      }
                      if (amt <= 0) {
                        setDialogState(() => err = 'Enter valid amount > ₹0.');
                        return;
                      }
                      setDialogState(() {
                        saving = true;
                        err = null;
                      });
                      try {
                        await _api.post<Map<String, dynamic>>(
                          ApiEndpoints.vendorGallaExpenses,
                          data: {
                            'category': category,
                            'title': title,
                            'amount': amt,
                            'paymentMode': mode,
                            'expenseDate': _selectedDate,
                            if (noteCtrl.text.trim().isNotEmpty)
                              'note': noteCtrl.text.trim(),
                          },
                        );
                        if (ctx.mounted) Navigator.of(ctx).pop();
                        await _loadGalla(showSpinner: false);
                      } catch (e) {
                        if (ctx.mounted) {
                          setDialogState(() {
                            saving = false;
                            err = formatErrorMessage(e);
                          });
                        }
                      }
                    },
              child: Text(saving ? 'Saving...' : 'Save Expense'),
            ),
          ],
        ),
      ),
    );
    titleCtrl.dispose();
    amtCtrl.dispose();
    noteCtrl.dispose();
  }

  Future<void> _showCloseGallaDialog() async {
    final expected = _summary['expectedDrawerCash']?.toString() ?? '0.00';
    final ctrl = TextEditingController(text: expected);
    final noteCtrl = TextEditingController();
    bool saving = false;

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: const Text('Night Galla Closing Tally'),
          content: SizedBox(
            width: 380,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Expected Cash in Drawer: ₹$expected',
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    color: AppColors.primary,
                  ),
                ),
                const SizedBox(height: 10),
                AppTextField(
                  controller: ctrl,
                  label: 'Actual Counted Cash in Galla (₹) *',
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  inputFormatters: AppInputValidators.priceFormatters,
                ),
                const SizedBox(height: 10),
                AppTextField(
                  controller: noteCtrl,
                  label: 'Closing Note (optional)',
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: saving ? null : () => Navigator.of(ctx).pop(),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: saving
                  ? null
                  : () async {
                      setDialogState(() => saving = true);
                      try {
                        await _api.post<Map<String, dynamic>>(
                          ApiEndpoints.vendorGallaClose,
                          data: {
                            'date': _selectedDate,
                            'actualDrawerCash':
                                double.tryParse(ctrl.text.trim()) ?? 0.0,
                            if (noteCtrl.text.trim().isNotEmpty)
                              'note': noteCtrl.text.trim(),
                          },
                        );
                        if (ctx.mounted) Navigator.of(ctx).pop();
                        await _loadGalla(showSpinner: false);
                      } catch (e) {
                        if (ctx.mounted) {
                          setDialogState(() => saving = false);
                          ScaffoldMessenger.of(ctx).showSnackBar(
                            SnackBar(content: Text(formatErrorMessage(e))),
                          );
                        }
                      }
                    },
              child: Text(saving ? 'Closing...' : 'Close & Tally Day'),
            ),
          ],
        ),
      ),
    );
    ctrl.dispose();
    noteCtrl.dispose();
  }

  Future<void> _deleteExpense(Map<String, dynamic> exp) async {
    final ok = await AppDialog.showConfirmation(
      context,
      title: 'Delete Expense?',
      message: 'Delete "${exp['title']}" (₹${exp['amount']})?',
      confirmLabel: 'Delete',
      isDestructive: true,
    );
    if (!ok || !mounted) return;
    try {
      await _api.delete<Map<String, dynamic>>(
        '${ApiEndpoints.vendorGallaExpenses}/${exp['id']}',
      );
      await _loadGalla(showSpinner: false);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(formatErrorMessage(e))),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const AppLoadingIndicator(message: 'Loading Daily Galla & Profit...');
    }
    if (_error != null) {
      return AppErrorState(
        title: 'Unable to load Galla',
        message: _error!,
        onRetry: _loadGalla,
      );
    }

    final s = _summary;
    final netProfit = double.tryParse('${s['netProfit'] ?? 0}') ?? 0.0;
    final variance = double.tryParse('${s['variance'] ?? 0}') ?? 0.0;
    final isClosed = s['isClosed'] == true;

    return Padding(
      padding: const EdgeInsets.all(AppSpacing.md),
      child: ListView(
        children: [
          Wrap(
            spacing: 10,
            runSpacing: 10,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                'Daily Galla & Expense Book ($_selectedDate)',
                style: Theme.of(context).textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w900,
                ),
              ),
              Text(
                'Counts Cash & UPI payments collected on $_selectedDate (based on payment completion time)',
                style: Theme.of(context).textTheme.bodySmall,
              ),
              OutlinedButton.icon(
                onPressed: () => _shiftDate(-1),
                icon: const Icon(Icons.chevron_left_rounded, size: 18),
                label: const Text('Prev'),
              ),
              OutlinedButton.icon(
                onPressed: _pickCalendarDate,
                icon: const Icon(Icons.calendar_month_rounded, size: 18),
                label: Text(_selectedDate),
              ),
              if (_selectedDate != _todayStr())
                OutlinedButton(
                  onPressed: () {
                    setState(() => _selectedDate = _todayStr());
                    _loadGalla();
                  },
                  child: const Text('Today'),
                ),
              OutlinedButton.icon(
                onPressed: () => _shiftDate(1),
                icon: const Icon(Icons.chevron_right_rounded, size: 18),
                label: const Text('Next'),
              ),
              AppStatusBadge(
                label: isClosed ? 'DAY CLOSED' : 'OPEN',
                tone: isClosed ? AppStatusTone.success : AppStatusTone.info,
              ),
              const SizedBox(width: 8),
              OutlinedButton.icon(
                onPressed: _showOpeningCashDialog,
                icon: const Icon(Icons.savings_outlined, size: 18),
                label: const Text('Opening Cash'),
              ),
              AppButton(
                label: 'Add Expense',
                icon: Icons.add_rounded,
                fullWidth: false,
                onPressed: _showAddExpenseDialog,
              ),
              FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: const Color(0xFF059669),
                ),
                onPressed: _showCloseGallaDialog,
                icon: const Icon(Icons.lock_clock_rounded, size: 18),
                label: const Text('Night Tally & Close'),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          DashboardStatGrid(
            minCardWidth: 215,
            children: [
              DashboardStatCard(
                label: 'Expected Cash in Galla',
                value: '₹${s['expectedDrawerCash'] ?? '0.00'}',
                subtitle:
                    'Opening ₹${s['openingCash'] ?? '0.00'} + Cash ₹${s['cashSales'] ?? '0.00'} − Exp ₹${s['cashExpenses'] ?? '0.00'}',
                icon: Icons.point_of_sale_rounded,
                accentColor: AppColors.primary,
              ),
              DashboardStatCard(
                label: 'Cash Sales (${s['cashOrderCount'] ?? 0} orders)',
                value: '₹${s['cashSales'] ?? '0.00'}',
                subtitle: 'Cash Exp: ₹${s['cashExpenses'] ?? '0.00'}',
                icon: Icons.payments_rounded,
                accentColor: AppColors.success,
              ),
              DashboardStatCard(
                label: 'Online / UPI Sales (${s['upiOrderCount'] ?? 0} orders)',
                value: '₹${s['upiSales'] ?? '0.00'}',
                subtitle: 'UPI Exp: ₹${s['upiExpenses'] ?? '0.00'}',
                icon: Icons.qr_code_2_rounded,
                accentColor: AppColors.secondary,
              ),
              DashboardStatCard(
                label:
                    'Total Collected (${s['totalPaidOrderCount'] ?? 0} orders)',
                value: '₹${s['totalCollectedSales'] ?? '0.00'}',
                subtitle:
                    'Khata (${s['khataOrderCount'] ?? 0}): ₹${s['khataGiven'] ?? '0.00'}',
                icon: Icons.account_balance_wallet_rounded,
                accentColor: AppColors.primaryDark,
              ),
              DashboardStatCard(
                label: 'Net Profit ($_selectedDate)',
                value: '₹${netProfit.toStringAsFixed(2)}',
                subtitle:
                    'Collected ₹${s['totalCollectedSales'] ?? '0.00'} − Total Exp ₹${s['totalExpenses'] ?? '0.00'}',
                icon: Icons.trending_up_rounded,
                accentColor: netProfit >= 0
                    ? AppColors.success
                    : AppColors.error,
              ),
              if (isClosed)
                DashboardStatCard(
                  label: 'Actual Counted Cash',
                  value: '₹${s['actualDrawerCash'] ?? '0.00'}',
                  subtitle:
                      'Difference: ${variance >= 0 ? '+' : ''}₹${variance.toStringAsFixed(2)}',
                  icon: Icons.verified_rounded,
                  accentColor: variance.abs() < 1
                      ? AppColors.success
                      : AppColors.warning,
                ),
            ],
          ),
          const SizedBox(height: AppSpacing.lg),
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Today’s Mandi & Counter Expenses (${_expenses.length})',
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 10),
                if (_expenses.isEmpty)
                  Text(
                    'No expenses added today. Tap "Add Expense" to track vegetables, milk, gas, or staff tea.',
                    style: TextStyle(color: AppColors.textSecondary),
                  )
                else
                  ..._expenses.map((exp) {
                    return ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: CircleAvatar(
                        backgroundColor: const Color(0xFFFFFBEB),
                        child: Icon(
                          exp['paymentMode'] == 'UPI'
                              ? Icons.qr_code_2_rounded
                              : Icons.payments_outlined,
                          color: const Color(0xFFB45309),
                        ),
                      ),
                      title: Text(
                        '${exp['title']} (${exp['category']})',
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      subtitle: Text(
                        '${exp['paymentMode']}${exp['note'] != null ? ' • ${exp['note']}' : ''}',
                      ),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            '-₹${exp['amount']}',
                            style: const TextStyle(
                              fontWeight: FontWeight.w900,
                              color: Color(0xFFB91C1C),
                            ),
                          ),
                          IconButton(
                            onPressed: () => _deleteExpense(exp),
                            icon: Icon(
                              Icons.delete_outline,
                              color: AppColors.error,
                            ),
                          ),
                        ],
                      ),
                    );
                  }),
              ],
            ),
          ),
          if (_history.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.md),
            AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Recent Galla Closings',
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 8),
                  ..._history.map((h) {
                    return ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(
                        'Date: ${h['businessDate']}',
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      subtitle: Text(
                        'Expected ₹${h['expectedDrawerCash']} • Actual ₹${h['actualDrawerCash'] ?? '-'} • Profit ₹${h['netProfit']}',
                      ),
                      trailing: AppStatusBadge(
                        label: h['isClosed'] == true ? 'CLOSED' : 'OPEN',
                        tone: h['isClosed'] == true
                            ? AppStatusTone.success
                            : AppStatusTone.info,
                      ),
                    );
                  }),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}
