import 'dart:math' as math;
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:hotel_management/app/di/injection_container.dart';
import 'package:hotel_management/core/constants/app_constants.dart';
import 'package:hotel_management/core/errors/exceptions.dart';
import 'package:hotel_management/core/network/api_client.dart';
import 'package:hotel_management/core/network/api_endpoints.dart';
import 'package:hotel_management/core/theme/app_colors.dart';
import 'package:hotel_management/core/theme/app_spacing.dart';
import 'package:hotel_management/core/utils/file_downloader.dart';
import 'package:hotel_management/core/widgets/app_button.dart';
import 'package:hotel_management/core/widgets/app_card.dart';
import 'package:hotel_management/core/widgets/app_loading_indicator.dart';
import 'package:hotel_management/core/widgets/app_svg_icon.dart';
import 'package:hotel_management/core/widgets/app_text_field.dart';

class VendorTableAnalyticsPage extends StatefulWidget {
  const VendorTableAnalyticsPage({this.isReadOnly = false, super.key});

  final bool isReadOnly;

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
  List<Map<String, dynamic>> _waiters = const [];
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
      List<Map<String, dynamic>> waiters = const [];
      if (!widget.isReadOnly) {
        try {
          final wRes = await _api.get<Map<String, dynamic>>(
            ApiEndpoints.vendorWaiters,
          );
          final wList = wRes.data?['data'] as List<dynamic>? ?? [];
          waiters = wList
              .whereType<Map<String, dynamic>>()
              .where((w) => w['isActive'] != false)
              .toList();
        } catch (_) {}
      }

      final aData = analyticsRes.data?['data'] as Map<String, dynamic>? ?? {};
      final oData = ordersRes.data?['data'] as Map<String, dynamic>? ?? {};
      final rawTables = aData['tables'] as List<dynamic>? ?? [];

      if (mounted) {
        setState(() {
          _loading = false;
          _topTable = aData['topTable'] as Map<String, dynamic>?;
          _tables = rawTables.cast<Map<String, dynamic>>();
          _waiters = waiters;
          _todaySummary = oData;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _loading = false;
          _error = formatErrorMessage(e);
        });
      }
    }
  }

  Future<void> _showBulkAddTablesDialog() async {
    final prefixCtrl = TextEditingController(text: 'T-');
    final startCtrl = TextEditingController(text: '1');
    final countCtrl = TextEditingController(text: '2');
    final capCtrl = TextEditingController(text: '4');
    String? dialogError;
    bool submitting = false;

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: const Text('Increase / Add Tables'),
          content: SizedBox(
            width: 380,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (dialogError != null) ...[
                    Container(
                      padding: const EdgeInsets.all(AppSpacing.sm),
                      decoration: BoxDecoration(
                        color: Theme.of(ctx).colorScheme.errorContainer,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(
                            Icons.error_outline,
                            size: 18,
                            color: Theme.of(ctx).colorScheme.error,
                          ),
                          const SizedBox(width: AppSpacing.xs),
                          Expanded(
                            child: Text(
                              dialogError!,
                              style: TextStyle(
                                color: Theme.of(
                                  ctx,
                                ).colorScheme.onErrorContainer,
                                fontSize: 13,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: AppSpacing.sm),
                  ],
                  AppTextField(
                    controller: prefixCtrl,
                    label: 'Prefix (e.g. T-)',
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  AppTextField(controller: startCtrl, label: 'Start Number'),
                  const SizedBox(height: AppSpacing.xs),
                  AppTextField(
                    controller: countCtrl,
                    label: 'Number of Tables to Add',
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  AppTextField(controller: capCtrl, label: 'Seats per Table'),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: submitting ? null : () => Navigator.of(ctx).pop(),
              child: const Text('Cancel'),
            ),
            AppButton(
              label: submitting ? 'Adding...' : 'Add Tables',
              fullWidth: false,
              onPressed: submitting
                  ? null
                  : () async {
                      setDialogState(() {
                        submitting = true;
                        dialogError = null;
                      });
                      try {
                        await _api.post<Map<String, dynamic>>(
                          '${ApiEndpoints.vendorTablesQr}/bulk',
                          data: {
                            'prefix': prefixCtrl.text.trim(),
                            'startNumber': int.tryParse(startCtrl.text) ?? 1,
                            'count': int.tryParse(countCtrl.text) ?? 2,
                            'capacity': int.tryParse(capCtrl.text) ?? 4,
                          },
                        );
                        if (ctx.mounted) Navigator.of(ctx).pop();
                        await _load();
                      } catch (e) {
                        if (ctx.mounted) {
                          setDialogState(() {
                            submitting = false;
                            dialogError = formatErrorMessage(e);
                          });
                        }
                      }
                    },
            ),
          ],
        ),
      ),
    );
    prefixCtrl.dispose();
    startCtrl.dispose();
    countCtrl.dispose();
    capCtrl.dispose();
  }

  Future<bool> _promptPasswordAndRegenerate(
    String tableId,
    String tableNumber,
  ) async {
    final passCtrl = TextEditingController();
    String? dialogError;
    bool busy = false;
    bool regenerated = false;

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: Text('Confirm Password — Table $tableNumber'),
          content: SizedBox(
            width: 360,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                  'Enter your login password to regenerate this table QR. '
                  'The old QR code will stop working immediately.',
                ),
                const SizedBox(height: AppSpacing.sm),
                if (dialogError != null) ...[
                  Container(
                    padding: const EdgeInsets.all(AppSpacing.sm),
                    decoration: BoxDecoration(
                      color: Theme.of(ctx).colorScheme.errorContainer,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      dialogError!,
                      style: TextStyle(
                        color: Theme.of(ctx).colorScheme.onErrorContainer,
                        fontSize: 13,
                      ),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                ],
                AppTextField(
                  controller: passCtrl,
                  label: 'Login Password *',
                  isPassword: true,
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: busy ? null : () => Navigator.of(ctx).pop(),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: busy
                  ? null
                  : () async {
                      final pwd = passCtrl.text;
                      if (pwd.isEmpty) {
                        setDialogState(
                          () =>
                              dialogError = 'Please enter your login password.',
                        );
                        return;
                      }
                      setDialogState(() {
                        busy = true;
                        dialogError = null;
                      });
                      try {
                        await _api.post<Map<String, dynamic>>(
                          '${ApiEndpoints.vendorTablesQr}/$tableId/qr',
                          data: {'password': pwd},
                        );
                        regenerated = true;
                        if (ctx.mounted) Navigator.of(ctx).pop();
                      } catch (e) {
                        if (ctx.mounted) {
                          setDialogState(() {
                            busy = false;
                            dialogError = formatErrorMessage(e);
                          });
                        }
                      }
                    },
              child: Text(busy ? 'Verifying...' : 'Verify & Regenerate'),
            ),
          ],
        ),
      ),
    );
    passCtrl.dispose();
    return regenerated;
  }

  Future<void> _showEditTableDialog(Map<String, dynamic> table) async {
    final tableId = table['tableId']?.toString() ?? '';
    final numCtrl = TextEditingController(
      text: table['tableNumber']?.toString() ?? '',
    );
    final capCtrl = TextEditingController(
      text: (table['capacity'] ?? 4).toString(),
    );
    bool isActive = table['isActive'] != false;
    String? defaultWaiterId = table['defaultWaiterId']?.toString();
    if (defaultWaiterId != null &&
        defaultWaiterId.isNotEmpty &&
        !_waiters.any((w) => w['id']?.toString() == defaultWaiterId)) {
      defaultWaiterId = null;
    }
    String? dialogError;
    bool saving = false;

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: Text('Edit Table ${table['tableNumber']}'),
          content: SizedBox(
            width: 360,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (dialogError != null) ...[
                  Text(
                    dialogError!,
                    style: TextStyle(color: Theme.of(ctx).colorScheme.error),
                  ),
                  const SizedBox(height: AppSpacing.xs),
                ],
                AppTextField(controller: numCtrl, label: 'Table Number *'),
                const SizedBox(height: AppSpacing.sm),
                AppTextField(
                  controller: capCtrl,
                  label: 'Seats Capacity *',
                  keyboardType: TextInputType.number,
                ),
                const SizedBox(height: AppSpacing.sm),
                DropdownButtonFormField<String?>(
                  initialValue: defaultWaiterId,
                  decoration: const InputDecoration(
                    labelText: 'Default Waiter (Auto-assigns on QR orders)',
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                  items: [
                    const DropdownMenuItem<String?>(
                      value: null,
                      child: Text('None (Assign per order)'),
                    ),
                    ..._waiters.map(
                      (w) => DropdownMenuItem<String?>(
                        value: w['id']?.toString(),
                        child: Text(w['name']?.toString() ?? 'Waiter'),
                      ),
                    ),
                  ],
                  onChanged: (v) => setDialogState(() => defaultWaiterId = v),
                ),
                const SizedBox(height: AppSpacing.xs),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Table Active'),
                  value: isActive,
                  onChanged: (v) => setDialogState(() => isActive = v),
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
                      final num = numCtrl.text.trim();
                      final cap = int.tryParse(capCtrl.text.trim());
                      if (num.isEmpty || cap == null || cap < 1) {
                        setDialogState(
                          () => dialogError =
                              'Enter a valid table number and seat count.',
                        );
                        return;
                      }
                      setDialogState(() {
                        saving = true;
                        dialogError = null;
                      });
                      try {
                        await _api.put<Map<String, dynamic>>(
                          '${ApiEndpoints.vendorTablesQr}/$tableId',
                          data: {
                            'tableNumber': num,
                            'capacity': cap,
                            'isActive': isActive,
                            'defaultWaiterId': defaultWaiterId,
                          },
                        );
                        if (ctx.mounted) Navigator.of(ctx).pop();
                        await _load();
                      } catch (e) {
                        if (ctx.mounted) {
                          setDialogState(() {
                            saving = false;
                            dialogError = formatErrorMessage(e);
                          });
                        }
                      }
                    },
              child: Text(saving ? 'Saving...' : 'Update'),
            ),
          ],
        ),
      ),
    );
    numCtrl.dispose();
    capCtrl.dispose();
  }

  Future<void> _confirmDeleteTable(Map<String, dynamic> table) async {
    final tableId = table['tableId']?.toString() ?? '';
    final tableNum = table['tableNumber']?.toString() ?? '';
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Table?'),
        content: Text(
          'Delete Table $tableNum and its QR code? Existing order history will remain.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(ctx).colorScheme.error,
            ),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    try {
      await _api.delete<Map<String, dynamic>>(
        '${ApiEndpoints.vendorTablesQr}/$tableId',
      );
      await _load();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Deleted Table $tableNum.')),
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

  Future<void> _showLatestQrDialog(String tableId, String tableNumber) async {
    Future<(Map<String, dynamic>, String)> fetchQrAndSvg() async {
      final res = await _api.get<Map<String, dynamic>>(
        '${ApiEndpoints.vendorTablesQr}/$tableId/qr',
      );
      final svgRes = await _api.get<String>(
        '${ApiEndpoints.vendorTablesQr}/$tableId/qr/download',
        options: Options(responseType: ResponseType.plain),
      );
      return (
        res.data?['data'] as Map<String, dynamic>? ?? {},
        svgRes.data ?? '',
      );
    }

    late Map<String, dynamic> qrData;
    late String svgContent;
    try {
      (qrData, svgContent) = await fetchQrAndSvg();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(formatErrorMessage(e))));
      return;
    }
    if (!mounted) return;

    await showDialog<void>(
      context: context,
      builder: (ctx) {
        bool busy = false;
        return StatefulBuilder(
          builder: (ctx, setDialogState) {
            final scanUrl = (qrData['scanUrl'] ?? qrData['qrUrl'] ?? '')
                .toString();
            final hotelTitle =
                qrData['hotelName']?.toString().trim().isNotEmpty == true
                    ? qrData['hotelName'].toString().trim()
                    : AppConstants.partnerFallbackName;
            final rawMatrixSvg = (qrData['qrSvg'] ?? '').toString();
            return AlertDialog(
              title: Text('Table $tableNumber — QR Poster'),
              content: SizedBox(
                width: 340,
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (rawMatrixSvg.isNotEmpty || svgContent.isNotEmpty)
                        Container(
                          width: 280,
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(18),
                            border: Border.all(
                              color: AppColors.primary,
                              width: 2.5,
                            ),
                          ),
                          clipBehavior: Clip.antiAlias,
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Container(
                                width: double.infinity,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 12,
                                ),
                                color: AppColors.primary,
                                child: Column(
                                  children: [
                                    Text(
                                      hotelTitle,
                                      textAlign: TextAlign.center,
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 16,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      'TABLE $tableNumber',
                                      style: const TextStyle(
                                        color: Color(0xFFDBEAFE),
                                        fontSize: 12,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 12),
                              const Text(
                                'SCAN & ORDER YOUR FOOD',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  color: Color(0xFF0F172A),
                                  fontSize: 14,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              const SizedBox(height: 3),
                              const Text(
                                'स्कॅन करा आणि तुमचे जेवण ऑर्डर करा',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  color: AppColors.primary,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const SizedBox(height: 10),
                              Container(
                                padding: const EdgeInsets.all(8),
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(
                                    color: Colors.grey.shade200,
                                  ),
                                ),
                                child: SvgPicture.string(
                                  rawMatrixSvg.isNotEmpty
                                      ? rawMatrixSvg
                                      : svgContent,
                                  width: 185,
                                  height: 185,
                                ),
                              ),
                              const SizedBox(height: 10),
                              Container(
                                margin: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                ),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 6,
                                ),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFEFF6FF),
                                  borderRadius: BorderRadius.circular(10),
                                  border: Border.all(
                                    color: const Color(0xFFBFDBFE),
                                  ),
                                ),
                                child: const Column(
                                  children: [
                                    Text(
                                      'Scan using Camera or Google Lens',
                                      textAlign: TextAlign.center,
                                      style: TextStyle(
                                        color: Color(0xFF1E3A8A),
                                        fontSize: 11,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                    SizedBox(height: 2),
                                    Text(
                                      'Camera / Google Lens ने स्कॅन करा',
                                      textAlign: TextAlign.center,
                                      style: TextStyle(
                                        color: Color(0xFF1D4ED8),
                                        fontSize: 11,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 8),
                              const Padding(
                                padding: EdgeInsets.symmetric(horizontal: 10),
                                child: Text(
                                  'No App Needed • Live Order • UPI Pay',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    color: Color(0xFF0F172A),
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                              const SizedBox(height: 2),
                              const Padding(
                                padding: EdgeInsets.symmetric(horizontal: 10),
                                child: Text(
                                  'ॲपची गरज नाही • मोबाईलवरून ऑर्डर व पेमेंट करा',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    color: Color(0xFF475569),
                                    fontSize: 10.5,
                                  ),
                                ),
                              ),
                              const SizedBox(height: 12),
                            ],
                          ),
                        )
                      else
                        const Padding(
                          padding: EdgeInsets.all(AppSpacing.md),
                          child: Text('QR preview unavailable'),
                        ),
                      const SizedBox(height: AppSpacing.sm),
                      Row(
                        children: [
                          Expanded(
                            child: SelectableText(
                              scanUrl,
                              style: Theme.of(ctx).textTheme.bodySmall,
                            ),
                          ),
                          IconButton(
                            icon: const Icon(Icons.copy_outlined, size: 18),
                            tooltip: 'Copy QR Link',
                            onPressed: () async {
                              await Clipboard.setData(
                                ClipboardData(text: scanUrl),
                              );
                              if (!ctx.mounted) return;
                              ScaffoldMessenger.of(ctx).showSnackBar(
                                const SnackBar(
                                  content: Text('QR link copied to clipboard'),
                                ),
                              );
                            },
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              actions: [
                if (!widget.isReadOnly)
                  TextButton(
                    onPressed: busy
                        ? null
                        : () async {
                            final ok = await _promptPasswordAndRegenerate(
                              tableId,
                              tableNumber,
                            );
                            if (!ok) return;
                            setDialogState(() => busy = true);
                            try {
                              final refreshed = await fetchQrAndSvg();
                              if (ctx.mounted) {
                                setDialogState(() {
                                  qrData = refreshed.$1;
                                  svgContent = refreshed.$2;
                                  busy = false;
                                });
                                ScaffoldMessenger.of(ctx).showSnackBar(
                                  SnackBar(
                                    content: Text(
                                      'New QR generated for Table $tableNumber',
                                    ),
                                  ),
                                );
                              }
                              await _load();
                            } catch (e) {
                              if (ctx.mounted) {
                                setDialogState(() => busy = false);
                                ScaffoldMessenger.of(ctx).showSnackBar(
                                  SnackBar(content: Text(formatErrorMessage(e))),
                                );
                              }
                            }
                          },
                    child: Text(busy ? 'Refreshing...' : 'Regenerate QR'),
                  ),
                OutlinedButton.icon(
                  icon: const Icon(Icons.download_outlined, size: 18),
                  label: const Text('Download QR'),
                  onPressed: svgContent.isEmpty
                      ? null
                      : () async {
                          final status = await downloadTextFile(
                            filename: 'table-$tableNumber-qr.svg',
                            content: svgContent,
                          );
                          if (!ctx.mounted) return;
                          ScaffoldMessenger.of(
                            ctx,
                          ).showSnackBar(SnackBar(content: Text(status)));
                        },
                ),
                FilledButton(
                  onPressed: () => Navigator.of(ctx).pop(),
                  child: const Text('Close'),
                ),
              ],
            );
          },
        );
      },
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
              if (!widget.isReadOnly) ...[
                const SizedBox(width: AppSpacing.sm),
                AppButton(
                  label: 'Increase Tables',
                  icon: Icons.add,
                  fullWidth: false,
                  onPressed: _showBulkAddTablesDialog,
                ),
              ],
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
                    style: textTheme.titleSmall?.copyWith(
                      color: AppColors.success,
                    ),
                  ),
                  Text(
                    "Cancelled: ${_todaySummary!['cancelledToday'] ?? 0}",
                    style: textTheme.titleSmall?.copyWith(
                      color: AppColors.error,
                    ),
                  ),
                  Text(
                    "Today's Earnings: ₹${_todaySummary!['todayEarnings'] ?? '0.00'}",
                    style: textTheme.titleSmall?.copyWith(
                      color: AppColors.primary,
                    ),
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
                : _tables.isEmpty
                ? const Center(
                    child: Text(
                      'No tables yet. Click "Increase Tables" to add.',
                    ),
                  )
                : LayoutBuilder(
                    builder: (context, constraints) {
                      final width = constraints.maxWidth;
                      final crossAxisCount = width >= 1100
                          ? 4
                          : width >= 760
                          ? 3
                          : width >= 480
                          ? 2
                          : 1;
                      return GridView.builder(
                        itemCount: _tables.length,
                        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: crossAxisCount,
                          crossAxisSpacing: AppSpacing.md,
                          mainAxisSpacing: AppSpacing.md,
                          mainAxisExtent: 314,
                        ),
                        itemBuilder: (ctx, i) {
                          final t = _tables[i];
                          return _AnimatedTableCard(
                            index: i,
                            table: t,
                            onOpenQr: () => _showLatestQrDialog(
                              t['tableId'] as String,
                              t['tableNumber'] as String,
                            ),
                            onEdit: widget.isReadOnly
                                ? null
                                : () => _showEditTableDialog(t),
                            onDelete: widget.isReadOnly
                                ? null
                                : () => _confirmDeleteTable(t),
                          );
                        },
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}

class _AnimatedTableCard extends StatefulWidget {
  const _AnimatedTableCard({
    required this.index,
    required this.table,
    required this.onOpenQr,
    this.onEdit,
    this.onDelete,
  });

  final int index;
  final Map<String, dynamic> table;
  final VoidCallback onOpenQr;
  final VoidCallback? onEdit;
  final VoidCallback? onDelete;

  @override
  State<_AnimatedTableCard> createState() => _AnimatedTableCardState();
}

class _AnimatedTableCardState extends State<_AnimatedTableCard>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulseController;
  bool _hovered = false;

  static const List<Color> _palette = [
    Color(0xFF2563EB), // Royal Blue
    Color(0xFF0D9488), // Teal
    Color(0xFF4F46E5), // Indigo
    Color(0xFFD97706), // Amber
    Color(0xFF059669), // Emerald
    Color(0xFF7C3AED), // Purple
  ];

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2800),
    )..repeat();
  }

  @override
  void dispose() {
    _pulseController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = widget.table;
    final isActive = t['isActive'] != false;
    final accent = isActive
        ? _palette[widget.index % _palette.length]
        : Colors.grey;
    final todayOrders = (t['todayOrders'] as num?)?.toInt() ?? 0;
    final totalOrders = (t['totalOrders'] as num?)?.toInt() ?? 0;
    final paidOrders = (t['paidOrders'] as num?)?.toInt() ?? 0;
    final cancelledOrders = (t['cancelledOrders'] as num?)?.toInt() ?? 0;
    final todayEarnings = t['todayEarnings']?.toString() ?? '0.00';
    final totalEarnings = t['totalEarnings']?.toString() ?? '0.00';
    final seats = (t['capacity'] as num?)?.toInt() ?? 4;
    final capacity = seats.toString();
    final tableNumber = t['tableNumber']?.toString() ?? '-';
    final defaultWaiter = t['defaultWaiter'] as Map<String, dynamic>?;
    final waiterName = defaultWaiter?['name']?.toString().trim() ?? '';

    return MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOutCubic,
        transform: Matrix4.translationValues(0, _hovered ? -5 : 0, 0),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              Colors.white,
              accent.withValues(alpha: _hovered ? 0.14 : 0.08),
              accent.withValues(alpha: _hovered ? 0.22 : 0.15),
            ],
          ),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: _hovered ? accent : accent.withValues(alpha: 0.35),
            width: _hovered ? 2 : 1.2,
          ),
          boxShadow: [
            BoxShadow(
              color: accent.withValues(alpha: _hovered ? 0.24 : 0.12),
              blurRadius: _hovered ? 22 : 12,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: accent.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      'Table $tableNumber',
                      style: TextStyle(
                        color: accent,
                        fontWeight: FontWeight.w700,
                        fontSize: 13,
                      ),
                    ),
                  ),
                  const Spacer(),
                  Icon(
                    Icons.event_seat_outlined,
                    size: 15,
                    color: Colors.grey.shade600,
                  ),
                  const SizedBox(width: 4),
                  Text(
                    '$capacity seats',
                    style: TextStyle(
                      color: Colors.grey.shade700,
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.xs),
              Center(
                child: AnimatedBuilder(
                  animation: _pulseController,
                  builder: (context, child) {
                    final angle = _pulseController.value * 2 * math.pi;
                    final bobY = math.sin(angle) * (_hovered ? 4.0 : 2.5);
                    final tiltY = math.cos(angle) * (_hovered ? 0.16 : 0.08);
                    final tiltX = _hovered ? -0.14 : -0.06;
                    return Transform(
                      alignment: Alignment.center,
                      transform: Matrix4.identity()
                        ..setEntry(3, 2, 0.002)
                        ..translateByDouble(0, bobY, 0, 1)
                        ..rotateX(tiltX)
                        ..rotateY(tiltY),
                      child: SizedBox(
                        width: 146,
                        height: 102,
                        child: CustomPaint(
                          painter: _Table3DPainter(
                            accent: accent,
                            seats: seats,
                            hasActiveOrders: todayOrders > 0,
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Today: $todayOrders orders',
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  Text(
                    '₹$todayEarnings',
                    style: TextStyle(
                      color: accent,
                      fontWeight: FontWeight.w700,
                      fontSize: 14,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                'Total: $totalOrders • Paid: $paidOrders • Cancelled: $cancelledOrders • ₹$totalEarnings',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(
                  context,
                ).textTheme.bodySmall?.copyWith(color: Colors.grey.shade600),
              ),
              if (waiterName.isNotEmpty) ...[
                const SizedBox(height: 4),
                Row(
                  children: [
                    Icon(Icons.room_service_outlined, size: 13, color: accent),
                    const SizedBox(width: 4),
                    Expanded(
                      child: Text(
                        'Waiter: $waiterName',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                          color: accent,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
              const Spacer(),
              Row(
                children: [
                  Expanded(
                    child: FilledButton.icon(
                      style: FilledButton.styleFrom(
                        backgroundColor: accent,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 10),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      onPressed: widget.onOpenQr,
                      icon: const AppSvgIcon(
                        assetPath: AppSvgAssets.navQr,
                        size: 20,
                        withShadow: false,
                      ),
                      label: const Text('QR'),
                    ),
                  ),
                  if (widget.onEdit != null) ...[
                    const SizedBox(width: 4),
                    AppSvgIconButton(
                      assetPath: AppSvgAssets.edit,
                      size: 28,
                      tooltip: 'Edit Table',
                      onPressed: widget.onEdit,
                    ),
                  ],
                  if (widget.onDelete != null) ...[
                    const SizedBox(width: 2),
                    AppSvgIconButton(
                      assetPath: AppSvgAssets.delete,
                      size: 28,
                      tooltip: 'Delete Table',
                      onPressed: widget.onDelete,
                    ),
                  ],
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Table3DPainter extends CustomPainter {
  const _Table3DPainter({
    required this.accent,
    required this.seats,
    required this.hasActiveOrders,
  });

  final Color accent;
  final int seats;
  final bool hasActiveOrders;

  Color _darken(Color c, double amount) {
    final hsl = HSLColor.fromColor(c);
    return hsl
        .withLightness((hsl.lightness - amount).clamp(0.0, 1.0))
        .toColor();
  }

  Color _lighten(Color c, double amount) {
    final hsl = HSLColor.fromColor(c);
    return hsl
        .withLightness((hsl.lightness + amount).clamp(0.0, 1.0))
        .toColor();
  }

  void _drawChair(
    Canvas canvas,
    Offset center,
    Color chairColor,
    bool isFront,
  ) {
    final shadowPaint = Paint()
      ..color = Colors.black.withValues(alpha: 0.12)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2);
    canvas.drawOval(
      Rect.fromCenter(center: center.translate(0, 10), width: 20, height: 8),
      shadowPaint,
    );

    final legPaint = Paint()
      ..color = _darken(chairColor, 0.25)
      ..strokeWidth = 2.2
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(
      center.translate(-6, 2),
      center.translate(-6, 10),
      legPaint,
    );
    canvas.drawLine(center.translate(6, 2), center.translate(6, 10), legPaint);

    // Seat cushion
    final seatRect = RRect.fromRectAndRadius(
      Rect.fromCenter(center: center, width: 18, height: 10),
      const Radius.circular(4),
    );
    canvas.drawRRect(seatRect, Paint()..color = _darken(chairColor, 0.08));

    // Backrest (behind if back chair, subtle rim if front chair)
    final backRect = RRect.fromRectAndRadius(
      Rect.fromCenter(
        center: center.translate(0, isFront ? 4 : -7),
        width: 16,
        height: isFront ? 5 : 9,
      ),
      const Radius.circular(3.5),
    );
    canvas.drawRRect(
      backRect,
      Paint()..color = _lighten(chairColor, isFront ? 0.04 : 0.12),
    );
  }

  @override
  void paint(Canvas canvas, Size size) {
    final cx = size.width / 2;
    final cy = size.height / 2;

    // Floor ambient shadow
    canvas.drawOval(
      Rect.fromCenter(center: Offset(cx, cy + 32), width: 112, height: 24),
      Paint()
        ..color = accent.withValues(alpha: 0.18)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6),
    );

    final chairColor = _lighten(accent, 0.05);

    // Back chairs
    if (seats >= 2) {
      _drawChair(canvas, Offset(cx - 24, cy - 22), chairColor, false);
      if (seats >= 4) {
        _drawChair(canvas, Offset(cx + 24, cy - 22), chairColor, false);
      }
    }

    // Side chairs for 6+ seats
    if (seats >= 6) {
      _drawChair(canvas, Offset(cx - 54, cy + 2), chairColor, false);
      _drawChair(canvas, Offset(cx + 54, cy + 2), chairColor, false);
    }

    // 3D Table legs
    final legPaint = Paint()
      ..color = _darken(accent, 0.28)
      ..strokeWidth = 4.2
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(
      Offset(cx - 34, cy + 2),
      Offset(cx - 34, cy + 28),
      legPaint,
    );
    canvas.drawLine(
      Offset(cx + 34, cy + 2),
      Offset(cx + 34, cy + 28),
      legPaint,
    );
    canvas.drawLine(
      Offset(cx - 18, cy - 6),
      Offset(cx - 18, cy + 20),
      legPaint,
    );
    canvas.drawLine(
      Offset(cx + 18, cy - 6),
      Offset(cx + 18, cy + 20),
      legPaint,
    );

    // 3D Isometric Tabletop (Extruded Side + Glossy Top)
    final topPath = Path()
      ..moveTo(cx, cy - 22)
      ..lineTo(cx + 48, cy - 4)
      ..lineTo(cx, cy + 16)
      ..lineTo(cx - 48, cy - 4)
      ..close();

    final depth = 9.0;
    final leftSidePath = Path()
      ..moveTo(cx - 48, cy - 4)
      ..lineTo(cx, cy + 16)
      ..lineTo(cx, cy + 16 + depth)
      ..lineTo(cx - 48, cy - 4 + depth)
      ..close();

    final rightSidePath = Path()
      ..moveTo(cx + 48, cy - 4)
      ..lineTo(cx, cy + 16)
      ..lineTo(cx, cy + 16 + depth)
      ..lineTo(cx + 48, cy - 4 + depth)
      ..close();

    canvas.drawPath(leftSidePath, Paint()..color = _darken(accent, 0.18));
    canvas.drawPath(rightSidePath, Paint()..color = _darken(accent, 0.28));

    final topGradient =
        LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [_lighten(accent, 0.22), accent],
        ).createShader(
          Rect.fromCenter(center: Offset(cx, cy - 3), width: 96, height: 38),
        );
    canvas.drawPath(topPath, Paint()..shader = topGradient);

    // Specular edge highlight
    canvas.drawPath(
      topPath,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2
        ..color = Colors.white.withValues(alpha: 0.45),
    );

    // Mini 3D centerpiece / plate on tabletop
    canvas.drawOval(
      Rect.fromCenter(center: Offset(cx, cy - 3), width: 22, height: 11),
      Paint()..color = Colors.white.withValues(alpha: 0.92),
    );
    canvas.drawOval(
      Rect.fromCenter(center: Offset(cx, cy - 3.5), width: 12, height: 6),
      Paint()
        ..color = hasActiveOrders
            ? const Color(0xFF10B981)
            : accent.withValues(alpha: 0.4),
    );

    // Front chairs
    if (seats >= 2) {
      _drawChair(canvas, Offset(cx - 22, cy + 20), chairColor, true);
      if (seats >= 3) {
        _drawChair(canvas, Offset(cx + 22, cy + 20), chairColor, true);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _Table3DPainter oldDelegate) {
    return oldDelegate.accent != accent ||
        oldDelegate.seats != seats ||
        oldDelegate.hasActiveOrders != hasActiveOrders;
  }
}
