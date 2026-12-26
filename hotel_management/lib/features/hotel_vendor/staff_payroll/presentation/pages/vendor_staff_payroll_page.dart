import 'package:flutter/material.dart';
import 'package:hotel_management/app/di/injection_container.dart';
import 'package:hotel_management/core/errors/exceptions.dart';
import 'package:hotel_management/core/network/api_client.dart';
import 'package:hotel_management/core/network/api_endpoints.dart';
import 'package:hotel_management/core/responsive/responsive_breakpoints.dart';
import 'package:hotel_management/core/theme/app_colors.dart';
import 'package:hotel_management/core/theme/app_spacing.dart';
import 'package:hotel_management/core/utils/input_validators.dart';
import 'package:hotel_management/core/widgets/app_card.dart';
import 'package:hotel_management/core/widgets/app_loading_indicator.dart';
import 'package:hotel_management/core/widgets/app_state_view.dart';
import 'package:hotel_management/core/widgets/app_status_badge.dart';
import 'package:hotel_management/core/widgets/app_text_field.dart';
import 'package:hotel_management/core/widgets/dashboard_stat_card.dart';
import 'package:hotel_management/core/widgets/saas_controls.dart';

/// Staff Attendance Calendar, Leave Tracking & Mid-Month Advance ("Pagar + उचल") Book.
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
  int _daysInMonth = 30;
  String _month = _currentMonth();
  String _date = _todayStr();

  static const List<String> _monthNames = [
    'January',
    'February',
    'March',
    'April',
    'May',
    'June',
    'July',
    'August',
    'September',
    'October',
    'November',
    'December',
  ];

  static String _fmtDate(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  static String _todayStr() => _fmtDate(DateTime.now());

  static String _currentMonth() => _todayStr().substring(0, 7);

  String get _monthLabel {
    final parts = _month.split('-');
    if (parts.length != 2) return _month;
    final y = int.tryParse(parts[0]) ?? DateTime.now().year;
    final m = int.tryParse(parts[1]) ?? DateTime.now().month;
    return '${_monthNames[(m - 1).clamp(0, 11)]} $y';
  }

  @override
  void initState() {
    super.initState();
    _loadPayroll();
  }

  bool get _isCurrentMonth => _month == _currentMonth();

  Future<void> _changeMonth(int delta) async {
    final parts = _month.split('-');
    final y = int.tryParse(parts[0]) ?? DateTime.now().year;
    final m = int.tryParse(parts[1]) ?? DateTime.now().month;
    final target = DateTime(y, m + delta, 1);
    final nextMonth =
        '${target.year}-${target.month.toString().padLeft(2, '0')}';
    final today = _todayStr();
    setState(() {
      _month = nextMonth;
      _date = today.startsWith(nextMonth) ? today : '$nextMonth-01';
    });
    await _loadPayroll();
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
        _daysInMonth = (data['daysInMonth'] as num?)?.toInt() ?? 30;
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
    String status, {
    String? targetDate,
  }) async {
    final effectiveDate = targetDate ?? _date;
    if (!effectiveDate.startsWith(_currentMonth())) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Old months are locked (read-only). Only the current month can be updated.',
            ),
          ),
        );
      }
      return;
    }
    try {
      await _api.post<Map<String, dynamic>>(
        ApiEndpoints.vendorStaffAttendance,
        data: {
          'staffType': member['staffType'],
          'staffId': member['staffId'],
          'date': effectiveDate,
          'status': status,
        },
      );
      await _loadPayroll(showSpinner: false);
      if (mounted) {
        final label = switch (status) {
          'PRESENT' => 'Present',
          'HALF_DAY' => 'Half Day',
          _ => 'On Leave / Absent',
        };
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
            SnackBar(
              content: Text(
                '${member['name']} marked $label for $effectiveDate',
              ),
              duration: const Duration(seconds: 2),
            ),
          );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(formatErrorMessage(e))),
        );
      }
    }
  }

  Future<void> _showDayAttendancePicker(
    Map<String, dynamic> member,
    String dateStr,
    String? currentStatus,
    bool isSunday,
  ) async {
    final chosen = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('${member['name']} · $dateStr'),
        content: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 360),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (isSunday)
                Container(
                  margin: const EdgeInsets.only(bottom: 12),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.errorContainer,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Row(
                    children: [
                      Icon(
                        Icons.weekend_rounded,
                        size: 16,
                        color: AppColors.error,
                      ),
                      SizedBox(width: 6),
                      Text(
                        'Sunday on Calendar',
                        style: TextStyle(
                          color: AppColors.error,
                          fontWeight: FontWeight.w700,
                          fontSize: 12.5,
                        ),
                      ),
                    ],
                  ),
                ),
              _DayActionButton(
                label: 'Present (Full Day · 1.0)',
                color: AppColors.success,
                selected: currentStatus == 'PRESENT',
                icon: Icons.check_circle_rounded,
                onTap: () => Navigator.of(ctx).pop('PRESENT'),
              ),
              const SizedBox(height: 8),
              _DayActionButton(
                label: 'Half Day (0.5 Day)',
                color: AppColors.warning,
                selected: currentStatus == 'HALF_DAY',
                icon: Icons.timelapse_rounded,
                onTap: () => Navigator.of(ctx).pop('HALF_DAY'),
              ),
              const SizedBox(height: 8),
              _DayActionButton(
                label: 'On Leave / Absent (0 Day)',
                color: AppColors.error,
                selected: currentStatus == 'ABSENT',
                icon: Icons.cancel_rounded,
                onTap: () => Navigator.of(ctx).pop('ABSENT'),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cancel'),
          ),
        ],
      ),
    );
    if (chosen != null) {
      setState(() => _date = dateStr);
      await _markAttendance(member, chosen, targetDate: dateStr);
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
          title: Text('Monthly Salary · ${member['name']}'),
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
          title: Text('Give Advance (उचल) · ${member['name']}'),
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
                  Text(err!, style: const TextStyle(color: AppColors.error)),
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
    final textTheme = Theme.of(context).textTheme;

    if (_loading) {
      return SingleChildScrollView(
        padding: ResponsiveBreakpoints.pagePadding(context),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1200),
            child: const AppDashboardSkeleton(cardCount: 4),
          ),
        ),
      );
    }
    if (_error != null) {
      return AppErrorState(
        title: 'Unable to load payroll',
        message: _error!,
        onRetry: _loadPayroll,
      );
    }

    double sumBase = 0;
    double sumEarned = 0;
    double sumLeaveDed = 0;
    double sumAdv = 0;
    double sumNet = 0;
    for (final m in _staff) {
      sumBase += double.tryParse(m['monthlySalary']?.toString() ?? '') ?? 0;
      sumEarned += double.tryParse(m['earnedSalary']?.toString() ?? '') ?? 0;
      sumLeaveDed +=
          double.tryParse(m['leaveDeduction']?.toString() ?? '') ?? 0;
      sumAdv += double.tryParse(m['totalAdvances']?.toString() ?? '') ?? 0;
      sumNet += double.tryParse(m['netPayable']?.toString() ?? '') ?? 0;
    }

    return RefreshIndicator(
      onRefresh: _loadPayroll,
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: ResponsiveBreakpoints.pagePadding(context),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1200),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SaasPageHeader(
                  title: 'Staff Attendance & Pagar',
                  subtitle:
                      '$_monthLabel · Selected Date: $_date ($_daysInMonth days)',
                  leadingBadge: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      AppStatusBadge(
                        label: '${_staff.length} Staff',
                        tone: AppStatusTone.info,
                      ),
                      if (!_isCurrentMonth) ...[
                        const SizedBox(width: 6),
                        const AppStatusBadge(
                          label: 'Read-Only History',
                          tone: AppStatusTone.neutral,
                        ),
                      ],
                    ],
                  ),
                  actions: [
                    OutlinedButton.icon(
                      onPressed: () => _changeMonth(-1),
                      icon: const Icon(Icons.chevron_left_rounded, size: 18),
                      label: const Text('Prev'),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 11,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.surface,
                        borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
                        border: Border.all(color: AppColors.border),
                      ),
                      child: Text(
                        _monthLabel,
                        style: textTheme.labelLarge,
                      ),
                    ),
                    OutlinedButton.icon(
                      onPressed: _isCurrentMonth ? null : () => _changeMonth(1),
                      icon: const Icon(Icons.chevron_right_rounded, size: 18),
                      label: const Text('Next'),
                    ),
                    if (!_isCurrentMonth)
                      FilledButton(
                        onPressed: () {
                          setState(() {
                            _month = _currentMonth();
                            _date = _todayStr();
                          });
                          _loadPayroll();
                        },
                        child: const Text('This Month'),
                      ),
                    IconButton.outlined(
                      onPressed: _loadPayroll,
                      icon: const Icon(Icons.refresh_rounded, size: 18),
                      tooltip: 'Refresh Payroll',
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.md),

                // Top KPI Summary
                DashboardStatGrid(
                  minCardWidth: 175,
                  children: [
                    DashboardStatCard(
                      label: 'Total Staff',
                      value: '${_summary['staffCount'] ?? _staff.length}',
                      icon: Icons.badge_rounded,
                      accentColor: AppColors.primary,
                    ),
                    DashboardStatCard(
                      label: 'Present ($_date)',
                      value: '${_summary['presentToday'] ?? 0}',
                      icon: Icons.check_circle_rounded,
                      accentColor: AppColors.success,
                    ),
                    DashboardStatCard(
                      label: 'Half Day ($_date)',
                      value: '${_summary['halfDayToday'] ?? 0}',
                      icon: Icons.timelapse_rounded,
                      accentColor: AppColors.warning,
                    ),
                    DashboardStatCard(
                      label: 'On Leave ($_date)',
                      value: '${_summary['absentToday'] ?? 0}',
                      icon: Icons.cancel_rounded,
                      accentColor: AppColors.error,
                    ),
                    DashboardStatCard(
                      label: 'Advances (Uchal)',
                      value: '₹${sumAdv.toStringAsFixed(0)}',
                      icon: Icons.payments_rounded,
                      accentColor: AppColors.warning,
                    ),
                    DashboardStatCard(
                      label: 'Net Payable',
                      value: '₹${sumNet.toStringAsFixed(0)}',
                      icon: Icons.account_balance_wallet_rounded,
                      accentColor: AppColors.primary,
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.md),

                // Color Legend
                AppCard(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.md,
                    vertical: AppSpacing.sm,
                  ),
                  child: Wrap(
                    spacing: AppSpacing.md,
                    runSpacing: AppSpacing.xs,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(
                        'Calendar Legend (Tap any date to add/update):',
                        style: textTheme.labelMedium,
                      ),
                      const _LegendDot(
                        color: AppColors.success,
                        label: 'Present (1.0d)',
                      ),
                      const _LegendDot(
                        color: AppColors.warning,
                        label: 'Half Day (0.5d)',
                      ),
                      const _LegendDot(
                        color: AppColors.error,
                        label: 'On Leave / Sunday',
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.md),

                if (_staff.isEmpty)
                  const AppEmptyState(
                    icon: Icons.badge_outlined,
                    title: 'No Waiters or Kitchen Staff yet',
                    message:
                        'Add Waiters or Kitchen Staff first to track daily attendance, leaves, and salary.',
                  )
                else ...[
                  ..._staff.map((m) {
                    return Padding(
                      padding: const EdgeInsets.only(bottom: AppSpacing.md),
                      child: _StaffAttendanceCard(
                        member: m,
                        month: _month,
                        daysInMonth: _daysInMonth,
                        selectedDate: _date,
                        isEditable: _isCurrentMonth,
                        onSelectDate: (d) => setState(() => _date = d),
                        onMarkStatus: (status) => _markAttendance(m, status),
                        onTapCalendarDay: (dateStr, status, isSun) {
                          if (!_isCurrentMonth) {
                            ScaffoldMessenger.of(context)
                              ..hideCurrentSnackBar()
                              ..showSnackBar(
                                const SnackBar(
                                  content: Text(
                                    'Past months are read-only. Switch to This Month to update attendance.',
                                  ),
                                ),
                              );
                            return;
                          }
                          _showDayAttendancePicker(m, dateStr, status, isSun);
                        },
                        onGiveAdvance: () => _showAdvanceDialog(m),
                        onEditSalary: () => _showSalaryDialog(m),
                      ),
                    );
                  }),

                  // Downside Grand Total Salary & Leave Summary Card
                  AppCard(
                    padding: AppSpacing.cardPaddingLg,
                    borderColor: AppColors.primary.withValues(alpha: 0.35),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(8),
                              decoration: BoxDecoration(
                                color: AppColors.primaryContainer,
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: const Icon(
                                Icons.calculate_rounded,
                                color: AppColors.primary,
                                size: 20,
                              ),
                            ),
                            const SizedBox(width: AppSpacing.sm),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Total Monthly Salary Summary ($_monthLabel)',
                                    style: textTheme.titleMedium?.copyWith(
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                  Text(
                                    'Calculated across ${_staff.length} staff based on Present, Half Day & Leave count',
                                    style: textTheme.bodySmall,
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: AppSpacing.md),
                        const Divider(),
                        const SizedBox(height: AppSpacing.sm),
                        Wrap(
                          spacing: AppSpacing.lg,
                          runSpacing: AppSpacing.sm,
                          children: [
                            _TotalFigure(
                              label: 'Total Base Salary',
                              value: '₹${sumBase.toStringAsFixed(2)}',
                              color: AppColors.textPrimary,
                            ),
                            _TotalFigure(
                              label: 'Leave Deductions',
                              value: '-₹${sumLeaveDed.toStringAsFixed(2)}',
                              color: AppColors.error,
                            ),
                            _TotalFigure(
                              label: 'Earned Salary',
                              value: '₹${sumEarned.toStringAsFixed(2)}',
                              color: AppColors.success,
                            ),
                            _TotalFigure(
                              label: 'Advances (Uchal)',
                              value: '-₹${sumAdv.toStringAsFixed(2)}',
                              color: AppColors.warning,
                            ),
                            _TotalFigure(
                              label: 'Final Net Payable',
                              value: '₹${sumNet.toStringAsFixed(2)}',
                              color: AppColors.primary,
                              isHighlight: true,
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],

                if (_advances.isNotEmpty) ...[
                  const SizedBox(height: AppSpacing.md),
                  AppCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Recent Advances (उचल)',
                          style: textTheme.titleMedium?.copyWith(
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
                              '${a['advanceDate']}${a['note'] != null ? ' · ${a['note']}' : ''}',
                            ),
                            trailing: Text(
                              '₹${a['amount']}',
                              style: const TextStyle(
                                fontWeight: FontWeight.w800,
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
          ),
        ),
      ),
    );
  }
}

class _StaffAttendanceCard extends StatelessWidget {
  const _StaffAttendanceCard({
    required this.member,
    required this.month,
    required this.daysInMonth,
    required this.selectedDate,
    required this.isEditable,
    required this.onSelectDate,
    required this.onMarkStatus,
    required this.onTapCalendarDay,
    required this.onGiveAdvance,
    required this.onEditSalary,
  });

  final Map<String, dynamic> member;
  final String month;
  final int daysInMonth;
  final String selectedDate;
  final bool isEditable;
  final ValueChanged<String> onSelectDate;
  final ValueChanged<String> onMarkStatus;
  final void Function(String dateStr, String? status, bool isSunday)
  onTapCalendarDay;
  final VoidCallback onGiveAdvance;
  final VoidCallback onEditSalary;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final daily =
        (member['dailyRecords'] as Map<String, dynamic>? ?? const {})
            .map((k, v) => MapEntry(k, v?.toString() ?? ''));
    final selectedStatus = daily[selectedDate];
    final presentDays = (member['presentDays'] as num?)?.toInt() ?? 0;
    final halfDays = (member['halfDays'] as num?)?.toInt() ?? 0;
    final leaveDays = (member['absentDays'] as num?)?.toInt() ?? 0;
    final effectiveDays = (member['effectiveDays'] as num?)?.toDouble() ?? 0;

    return AppCard(
      padding: AppSpacing.cardPaddingLg,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Staff Header + Actions
          Row(
            children: [
              CircleAvatar(
                radius: 20,
                backgroundColor: AppColors.primaryContainer,
                child: Text(
                  (member['name']?.toString() ?? 'S')
                      .substring(0, 1)
                      .toUpperCase(),
                  style: const TextStyle(
                    color: AppColors.primary,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${member['name']} · ${member['roleLabel']}',
                      style: textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    Text(
                      'Base: ₹${member['monthlySalary']}/mo (₹${member['perDaySalary'] ?? '0.00'}/day)',
                      style: textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
              AppStatusBadge(
                label: 'Net ₹${member['netPayable']}',
                tone: AppStatusTone.info,
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),

          // Quick Daily Mark Row for selectedDate (editable only in current month)
          if (isEditable) ...[
            Wrap(
              spacing: 8,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(
                  'Mark $selectedDate:',
                  style: textTheme.labelMedium,
                ),
                _StatusChoicePill(
                  label: 'Present',
                  color: AppColors.success,
                  selected: selectedStatus == 'PRESENT',
                  onTap: () => onMarkStatus('PRESENT'),
                ),
                _StatusChoicePill(
                  label: 'Half Day',
                  color: AppColors.warning,
                  selected: selectedStatus == 'HALF_DAY',
                  onTap: () => onMarkStatus('HALF_DAY'),
                ),
                _StatusChoicePill(
                  label: 'On Leave',
                  color: AppColors.error,
                  selected: selectedStatus == 'ABSENT',
                  onTap: () => onMarkStatus('ABSENT'),
                ),
                OutlinedButton.icon(
                  onPressed: onGiveAdvance,
                  icon: const Icon(Icons.payments_outlined, size: 16),
                  label: Text('Advance (₹${member['totalAdvances']})'),
                ),
                TextButton.icon(
                  onPressed: onEditSalary,
                  icon: const Icon(Icons.edit_outlined, size: 16),
                  label: const Text('Set Salary'),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.md),
          ],

          // Monthly Calendar Grid (Sun highlighted in Red, Present in Green, Leave in Red, Half Day in Amber)
          _MonthAttendanceCalendar(
            month: month,
            daysInMonth: daysInMonth,
            selectedDate: selectedDate,
            dailyRecords: daily,
            onTapDay: (dateStr, status, isSun) {
              onSelectDate(dateStr);
              onTapCalendarDay(dateStr, status, isSun);
            },
          ),
          const SizedBox(height: AppSpacing.md),

          // Downside Salary & Leave Breakdown for this staff member
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppColors.surfaceSubtle,
              borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
              border: Border.all(color: AppColors.border),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 12,
                  runSpacing: 6,
                  children: [
                    _MiniCountChip(
                      label: 'Present: $presentDays d',
                      color: AppColors.success,
                    ),
                    _MiniCountChip(
                      label: 'Half Day: $halfDays d',
                      color: AppColors.warning,
                    ),
                    _MiniCountChip(
                      label: 'On Leave: $leaveDays d',
                      color: AppColors.error,
                    ),
                    _MiniCountChip(
                      label: 'Paid Days: ${effectiveDays.toStringAsFixed(1)} d',
                      color: AppColors.primary,
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                const Divider(),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 18,
                  runSpacing: 6,
                  children: [
                    Text(
                      'Earned: ₹${member['earnedSalary']}',
                      style: textTheme.labelLarge?.copyWith(
                        color: AppColors.success,
                      ),
                    ),
                    Text(
                      'Leave Cut: -₹${member['leaveDeduction'] ?? '0.00'}',
                      style: textTheme.labelLarge?.copyWith(
                        color: AppColors.error,
                      ),
                    ),
                    Text(
                      'Advance (Uchal): -₹${member['totalAdvances']}',
                      style: textTheme.labelLarge?.copyWith(
                        color: const Color(0xFFB45309),
                      ),
                    ),
                    Text(
                      'Final Salary: ₹${member['netPayable']}',
                      style: textTheme.titleSmall?.copyWith(
                        color: AppColors.primary,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _MonthAttendanceCalendar extends StatelessWidget {
  const _MonthAttendanceCalendar({
    required this.month,
    required this.daysInMonth,
    required this.selectedDate,
    required this.dailyRecords,
    required this.onTapDay,
  });

  final String month;
  final int daysInMonth;
  final String selectedDate;
  final Map<String, String> dailyRecords;
  final void Function(String dateStr, String? status, bool isSunday) onTapDay;

  @override
  Widget build(BuildContext context) {
    final parts = month.split('-');
    final year = int.tryParse(parts[0]) ?? DateTime.now().year;
    final mon = int.tryParse(parts[1]) ?? DateTime.now().month;
    final firstWeekday = DateTime(year, mon, 1).weekday; // Mon=1 .. Sun=7
    final leadingBlanks = firstWeekday - 1;

    const weekdays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];

    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        children: [
          Row(
            children: List.generate(7, (i) {
              final isSunHeader = i == 6;
              return Expanded(
                child: Center(
                  child: Text(
                    weekdays[i],
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      color: isSunHeader
                          ? AppColors.error
                          : AppColors.textSecondary,
                    ),
                  ),
                ),
              );
            }),
          ),
          const SizedBox(height: 6),
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: leadingBlanks + daysInMonth,
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 7,
              mainAxisSpacing: 5,
              crossAxisSpacing: 5,
              mainAxisExtent: 38,
            ),
            itemBuilder: (context, idx) {
              if (idx < leadingBlanks) {
                return const SizedBox.shrink();
              }
              final day = idx - leadingBlanks + 1;
              final dateObj = DateTime(year, mon, day);
              final isSunday = dateObj.weekday == DateTime.sunday;
              final dateStr =
                  '$month-${day.toString().padLeft(2, '0')}';
              final status = dailyRecords[dateStr];
              final isSelected = dateStr == selectedDate;

              Color bg;
              Color fg;
              Color borderColor;
              String? tag;

              if (status == 'PRESENT') {
                bg = AppColors.success;
                fg = Colors.white;
                borderColor = AppColors.success;
                tag = isSunday ? 'SUN' : 'P';
              } else if (status == 'HALF_DAY') {
                bg = AppColors.warning;
                fg = Colors.white;
                borderColor = AppColors.warning;
                tag = '½';
              } else if (status == 'ABSENT') {
                bg = AppColors.error;
                fg = Colors.white;
                borderColor = AppColors.error;
                tag = 'L';
              } else if (isSunday) {
                bg = AppColors.errorContainer;
                fg = AppColors.error;
                borderColor = const Color(0xFFFCA5A5);
                tag = 'SUN';
              } else {
                bg = AppColors.surfaceSubtle;
                fg = AppColors.textPrimary;
                borderColor = AppColors.border;
              }

              return InkWell(
                onTap: () => onTapDay(dateStr, status, isSunday),
                borderRadius: BorderRadius.circular(8),
                child: Container(
                  decoration: BoxDecoration(
                    color: bg,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: isSelected ? AppColors.primary : borderColor,
                      width: isSelected ? 2 : 1,
                    ),
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        '$day',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                          color: fg,
                          height: 1.0,
                        ),
                      ),
                      if (tag != null)
                        Text(
                          tag,
                          style: TextStyle(
                            fontSize: 9,
                            fontWeight: FontWeight.w800,
                            color: fg.withValues(alpha: 0.92),
                            height: 1.1,
                          ),
                        ),
                    ],
                  ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}

class _StatusChoicePill extends StatelessWidget {
  const _StatusChoicePill({
    required this.label,
    required this.color,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final Color color;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppSpacing.radiusFull),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        decoration: BoxDecoration(
          color: selected ? color : color.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(AppSpacing.radiusFull),
          border: Border.all(
            color: selected ? color : color.withValues(alpha: 0.35),
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: selected ? Colors.white : color,
            fontWeight: FontWeight.w700,
            fontSize: 12.5,
          ),
        ),
      ),
    );
  }
}

class _DayActionButton extends StatelessWidget {
  const _DayActionButton({
    required this.label,
    required this.color,
    required this.selected,
    required this.icon,
    required this.onTap,
  });

  final String label;
  final Color color;
  final bool selected;
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
        decoration: BoxDecoration(
          color: selected ? color : color.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: color.withValues(alpha: 0.45)),
        ),
        child: Row(
          children: [
            Icon(icon, size: 18, color: selected ? Colors.white : color),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                label,
                style: TextStyle(
                  color: selected ? Colors.white : color,
                  fontWeight: FontWeight.w700,
                  fontSize: 13.5,
                ),
              ),
            ),
            if (selected)
              const Icon(Icons.check_rounded, size: 18, color: Colors.white),
          ],
        ),
      ),
    );
  }
}

class _LegendDot extends StatelessWidget {
  const _LegendDot({required this.color, required this.label});

  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 6),
        Text(
          label,
          style: Theme.of(context).textTheme.bodySmall?.copyWith(
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }
}

class _MiniCountChip extends StatelessWidget {
  const _MiniCountChip({required this.label, required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(AppSpacing.radiusFull),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: color,
          fontWeight: FontWeight.w700,
          fontSize: 12,
        ),
      ),
    );
  }
}

class _TotalFigure extends StatelessWidget {
  const _TotalFigure({
    required this.label,
    required this.value,
    required this.color,
    this.isHighlight = false,
  });

  final String label;
  final String value;
  final Color color;
  final bool isHighlight;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: Theme.of(context).textTheme.bodySmall?.copyWith(
            color: AppColors.textSecondary,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          value,
          style: TextStyle(
            fontSize: isHighlight ? 20 : 16,
            fontWeight: FontWeight.w800,
            color: color,
          ),
        ),
      ],
    );
  }
}
