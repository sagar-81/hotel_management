import 'package:flutter/material.dart';
import 'package:hotel_management/app/di/injection_container.dart';
import 'package:hotel_management/core/errors/exceptions.dart';
import 'package:hotel_management/core/network/api_client.dart';
import 'package:hotel_management/core/network/api_endpoints.dart';
import 'package:hotel_management/core/theme/app_colors.dart';
import 'package:hotel_management/core/theme/app_spacing.dart';
import 'package:hotel_management/core/utils/input_validators.dart';
import 'package:hotel_management/core/widgets/app_card.dart';
import 'package:hotel_management/core/widgets/app_loading_indicator.dart';
import 'package:hotel_management/core/widgets/app_state_view.dart';
import 'package:hotel_management/core/widgets/app_status_badge.dart';
import 'package:hotel_management/core/widgets/app_text_field.dart';

/// Staff Attendance & Mid-Month Advance ("Pagar + उचल") Book.
class VendorStaffPayrollPage extends StatefulWidget {
  const VendorStaffPayrollPage({super.key});

  @override
  State<VendorStaffPayrollPage> createState() => _VendorStaffPayrollPageState();
}

class _VendorStaffPayrollPageState extends State<VendorStaffPayrollPage> {
  final ApiClient _api = sl<ApiClient>();
  bool _loading = true;
  String? _error;
  Map<String, dynamic> _summary = const {};
  List<Map<String, dynamic>> _staff = [];
  List<Map<String, dynamic>> _advances = [];
  final String _month = _currentMonth();
  final String _date = _todayStr();

  static String _todayStr() {
    final now = DateTime.now();
    return '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
  }

  static String _currentMonth() => _todayStr().substring(0, 7);

  @override
  void initState() {
    super.initState();
    _loadPayroll();
  }

  Future<void> _loadPayroll({bool showSpinner = true}) async {
    if (showSpinner && mounted) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }
    try {
      final res = await _api.get<Map<String, dynamic>>(
        ApiEndpoints.vendorStaffPayroll,
        queryParameters: {'month': _month, 'date': _date},
      );
      final data = res.data?['data'] as Map<String, dynamic>? ?? const {};
      if (!mounted) return;
      setState(() {
        _summary = data['summary'] as Map<String, dynamic>? ?? const {};
        _staff = (data['staff'] as List<dynamic>? ?? [])
            .whereType<Map<String, dynamic>>()
            .toList();
        _advances = (data['recentAdvances'] as List<dynamic>? ?? [])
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

  Future<void> _markAttendance(
    Map<String, dynamic> member,
    String status,
  ) async {
    try {
      await _api.post<Map<String, dynamic>>(
        ApiEndpoints.vendorStaffAttendance,
        data: {
          'staffType': member['staffType'],
          'staffId': member['staffId'],
          'date': _date,
          'status': status,
        },
      );
      await _loadPayroll(showSpinner: false);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(formatErrorMessage(e))),
        );
      }
    }
  }

  Future<void> _showSalaryDialog(Map<String, dynamic> member) async {
    final ctrl = TextEditingController(
      text: member['monthlySalary']?.toString() ?? '0.00',
    );
    bool saving = false;
    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: Text('Monthly Salary • ${member['name']}'),
          content: AppTextField(
            controller: ctrl,
            label: 'Monthly Salary (₹)',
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
                        await _api.patch<Map<String, dynamic>>(
                          ApiEndpoints.vendorStaffSalary,
                          data: {
                            'staffType': member['staffType'],
                            'staffId': member['staffId'],
                            'monthlySalary':
                                double.tryParse(ctrl.text.trim()) ?? 0.0,
                          },
                        );
                        if (ctx.mounted) Navigator.of(ctx).pop();
                        await _loadPayroll(showSpinner: false);
                      } catch (e) {
                        if (ctx.mounted) {
                          setDialogState(() => saving = false);
                          ScaffoldMessenger.of(ctx).showSnackBar(
                            SnackBar(content: Text(formatErrorMessage(e))),
                          );
                        }
                      }
                    },
              child: Text(saving ? 'Saving...' : 'Save Salary'),
            ),
          ],
        ),
      ),
    );
    ctrl.dispose();
  }

  Future<void> _showAdvanceDialog(Map<String, dynamic> member) async {
    final amtCtrl = TextEditingController();
    final noteCtrl = TextEditingController();
    String? err;
    bool saving = false;

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: Text('Give Advance (उचल) • ${member['name']}'),
          content: SizedBox(
            width: 360,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                AppTextField(
                  controller: amtCtrl,
                  label: 'Advance Amount (₹) *',
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  inputFormatters: AppInputValidators.priceFormatters,
                ),
                const SizedBox(height: 10),
                AppTextField(
                  controller: noteCtrl,
                  label: 'Note (optional)',
                  hintText: 'e.g. Home / Medical / Cash Uchal',
                ),
                if (err != null) ...[
                  const SizedBox(height: 8),
                  Text(err!, style: TextStyle(color: AppColors.error)),
                ],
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
                      final amt = double.tryParse(amtCtrl.text.trim()) ?? 0;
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
                          ApiEndpoints.vendorStaffAdvances,
                          data: {
                            'staffType': member['staffType'],
                            'staffId': member['staffId'],
                            'amount': amt,
                            'date': _date,
                            if (noteCtrl.text.trim().isNotEmpty)
                              'note': noteCtrl.text.trim(),
                          },
                        );
                        if (ctx.mounted) Navigator.of(ctx).pop();
                        await _loadPayroll(showSpinner: false);
                      } catch (e) {
                        if (ctx.mounted) {
                          setDialogState(() {
                            saving = false;
                            err = formatErrorMessage(e);
                          });
                        }
                      }
                    },
              child: Text(saving ? 'Saving...' : 'Save Advance'),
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
    if (_loading) {
      return const AppLoadingIndicator(
        message: 'Loading Staff Attendance & Salary...',
      );
    }
    if (_error != null) {
      return AppErrorState(
        title: 'Unable to load payroll',
        message: _error!,
        onRetry: _loadPayroll,
      );
    }

    return Padding(
      padding: const EdgeInsets.all(AppSpacing.md),
      child: ListView(
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Staff Attendance & Pagar ($_month • Today $_date)',
                  style: Theme.of(context).textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
              TextButton.icon(
                onPressed: _loadPayroll,
                icon: const Icon(Icons.refresh_rounded, size: 18),
                label: const Text('Refresh'),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          Wrap(
            spacing: 12,
            runSpacing: 12,
            children: [
              _PayrollPill(
                label: 'Total Staff',
                value: '${_summary['staffCount'] ?? 0}',
                color: const Color(0xFF1D4ED8),
              ),
              _PayrollPill(
                label: 'Present Today',
                value: '${_summary['presentToday'] ?? 0}',
                color: const Color(0xFF059669),
              ),
              _PayrollPill(
                label: 'Advances (Uchal)',
                value: '₹${_summary['totalAdvancesMonth'] ?? '0.00'}',
                color: const Color(0xFFB45309),
              ),
              _PayrollPill(
                label: 'Net Salary Payable',
                value: '₹${_summary['totalNetPayable'] ?? '0.00'}',
                color: const Color(0xFF6B1D2F),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          if (_staff.isEmpty)
            const AppEmptyState(
              icon: Icons.badge_outlined,
              title: 'No Waiters or Kitchen Staff yet',
              message: 'Add Waiters or Kitchen Staff first to track daily attendance and advances.',
            )
          else
            ..._staff.map((m) {
              final todayStatus = m['todayStatus']?.toString();
              return Padding(
                padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                child: AppCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  '${m['name']} • ${m['roleLabel']}',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w800,
                                    fontSize: 15,
                                  ),
                                ),
                                Text(
                                  'Base Salary: ₹${m['monthlySalary']}/mo • Present: ${m['presentDays']}d, Half: ${m['halfDays']}d, Absent: ${m['absentDays']}d',
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    color: AppColors.textSecondary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          AppStatusBadge(
                            label: 'Net ₹${m['netPayable']}',
                            tone: AppStatusTone.info,
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          ChoiceChip(
                            label: const Text('Present'),
                            selected: todayStatus == 'PRESENT',
                            selectedColor: const Color(0xFF059669),
                            labelStyle: TextStyle(
                              color: todayStatus == 'PRESENT'
                                  ? Colors.white
                                  : Colors.black87,
                              fontWeight: FontWeight.w700,
                            ),
                            onSelected: (_) => _markAttendance(m, 'PRESENT'),
                          ),
                          ChoiceChip(
                            label: const Text('Half Day'),
                            selected: todayStatus == 'HALF_DAY',
                            selectedColor: const Color(0xFFD97706),
                            labelStyle: TextStyle(
                              color: todayStatus == 'HALF_DAY'
                                  ? Colors.white
                                  : Colors.black87,
                              fontWeight: FontWeight.w700,
                            ),
                            onSelected: (_) => _markAttendance(m, 'HALF_DAY'),
                          ),
                          ChoiceChip(
                            label: const Text('Absent'),
                            selected: todayStatus == 'ABSENT',
                            selectedColor: const Color(0xFFB91C1C),
                            labelStyle: TextStyle(
                              color: todayStatus == 'ABSENT'
                                  ? Colors.white
                                  : Colors.black87,
                              fontWeight: FontWeight.w700,
                            ),
                            onSelected: (_) => _markAttendance(m, 'ABSENT'),
                          ),
                          OutlinedButton.icon(
                            onPressed: () => _showAdvanceDialog(m),
                            icon: const Icon(Icons.payments_outlined, size: 16),
                            label: Text(
                              'Give Advance (₹${m['totalAdvances']})',
                            ),
                          ),
                          TextButton.icon(
                            onPressed: () => _showSalaryDialog(m),
                            icon: const Icon(Icons.edit_outlined, size: 16),
                            label: const Text('Set Salary'),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              );
            }),
          if (_advances.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.md),
            AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Recent Advances (उचल)',
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 8),
                  ..._advances.map((a) {
                    return ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      title: Text(
                        '${a['staffName']} (${a['staffType']})',
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      subtitle: Text(
                        '${a['advanceDate']}${a['note'] != null ? ' • ${a['note']}' : ''}',
                      ),
                      trailing: Text(
                        '₹${a['amount']}',
                        style: const TextStyle(
                          fontWeight: FontWeight.w900,
                          color: Color(0xFFB45309),
                        ),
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

class _PayrollPill extends StatelessWidget {
  const _PayrollPill({
    required this.label,
    required this.value,
    required this.color,
  });

  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
              color: color,
            ),
          ),
          Text(
            value,
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w900,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}
