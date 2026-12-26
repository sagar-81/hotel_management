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
import 'package:hotel_management/core/widgets/app_dialog.dart';
import 'package:hotel_management/core/widgets/app_loading_indicator.dart';
import 'package:hotel_management/core/widgets/app_state_view.dart';
import 'package:hotel_management/core/widgets/app_status_badge.dart';
import 'package:hotel_management/core/widgets/app_svg_icon.dart';
import 'package:hotel_management/core/widgets/app_text_field.dart';
import 'package:hotel_management/core/widgets/saas_controls.dart';
import 'package:hotel_management/features/authentication/domain/entities/auth_user.dart';

class _ModuleDef {
  const _ModuleDef(this.key, this.label);
  final String key;
  final String label;
}

const List<_ModuleDef> _drawerModules = [
  _ModuleDef('dashboard', 'Dashboard'),
  _ModuleDef('menu', 'Menu & Products'),
  _ModuleDef('tables', 'Tables & QR'),
  _ModuleDef('orders', 'Orders'),
  _ModuleDef('payments', 'Payments'),
  _ModuleDef('reports', 'Reports'),
  _ModuleDef('settings', 'Settings'),
  _ModuleDef('support', 'Support & Policies'),
  _ModuleDef('notifications', 'Alerts'),
  _ModuleDef('tableAnalytics', 'Table Earnings'),
  _ModuleDef('waiters', 'Waiters'),
  _ModuleDef('khata', 'Khata / Udhar'),
  _ModuleDef('galla', 'Galla & Profit'),
  _ModuleDef('staffPayroll', 'Staff Pagar'),
  _ModuleDef('guestRecall', 'Guest Recall'),
  _ModuleDef('subVendors', 'Sub-Vendors'),
];

/// Manage Sub-Vendors & granular per-drawer View / Add / Edit / Delete permissions.
class VendorSubVendorsPage extends StatefulWidget {
  const VendorSubVendorsPage({required this.user, super.key});

  final AuthUser user;

  @override
  State<VendorSubVendorsPage> createState() => _VendorSubVendorsPageState();
}

class _VendorSubVendorsPageState extends State<VendorSubVendorsPage> {
  final ApiClient _api = sl<ApiClient>();
  bool _loading = true;
  String? _error;
  List<Map<String, dynamic>> _subVendors = [];

  @override
  void initState() {
    super.initState();
    _loadSubVendors();
  }

  Future<void> _loadSubVendors() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final res = await _api.get<Map<String, dynamic>>(
        ApiEndpoints.vendorSubVendors,
      );
      final list = (res.data?['data'] as List<dynamic>? ?? const [])
          .whereType<Map<String, dynamic>>()
          .toList();
      if (!mounted) return;
      setState(() {
        _subVendors = list;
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

  Map<String, Map<String, bool>> _buildInitialMatrix(
    Map<String, dynamic>? raw,
  ) {
    final matrix = <String, Map<String, bool>>{};
    for (final m in _drawerModules) {
      final existing = raw?[m.key] as Map<String, dynamic>?;
      matrix[m.key] = {
        'view': existing?['view'] == true,
        'add': existing?['add'] == true,
        'edit': existing?['edit'] == true,
        'delete': existing?['delete'] == true,
      };
    }
    return matrix;
  }

  Future<void> _showSubVendorDialog({Map<String, dynamic>? existing}) async {
    final isEdit = existing != null;
    final nameCtrl = TextEditingController(
      text: existing?['fullName']?.toString() ?? '',
    );
    final emailCtrl = TextEditingController(
      text: existing?['email']?.toString() ?? '',
    );
    final phoneCtrl = TextEditingController(
      text: existing?['phone']?.toString() ?? '',
    );
    final passCtrl = TextEditingController();
    bool isActive = existing?['isActive'] != false;
    final matrix = _buildInitialMatrix(
      existing?['permissions'] as Map<String, dynamic>?,
    );
    if (!isEdit) {
      matrix['dashboard']?['view'] = true;
    }
    String? err;
    bool saving = false;

    void applyPreset(String preset) {
      for (final m in _drawerModules) {
        if (preset == 'ALL') {
          matrix[m.key] = {
            'view': true,
            'add': true,
            'edit': true,
            'delete': true,
          };
        } else if (preset == 'VIEW_ONLY') {
          matrix[m.key] = {
            'view': m.key != 'subVendors',
            'add': false,
            'edit': false,
            'delete': false,
          };
        } else if (preset == 'CLEAR') {
          matrix[m.key] = {
            'view': false,
            'add': false,
            'edit': false,
            'delete': false,
          };
        }
      }
    }

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: Text(isEdit ? 'Edit Sub-Vendor Access' : 'Add Sub-Vendor'),
          content: SizedBox(
            width: 640,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (err != null) ...[
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: AppColors.errorContainer,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        err!,
                        style: const TextStyle(color: AppColors.error),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.sm),
                  ],
                  Row(
                    children: [
                      Expanded(
                        child: AppTextField(
                          controller: nameCtrl,
                          label: 'Sub-Vendor Name *',
                          hintText: 'e.g. Ram',
                        ),
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      Expanded(
                        child: AppTextField(
                          controller: phoneCtrl,
                          label: 'Mobile Number',
                          keyboardType: TextInputType.phone,
                          inputFormatters: AppInputValidators.phoneFormatters,
                          maxLength: 10,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  Row(
                    children: [
                      Expanded(
                        child: AppTextField(
                          controller: emailCtrl,
                          label: 'Login Email *',
                          enabled: !isEdit,
                          keyboardType: TextInputType.emailAddress,
                        ),
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      Expanded(
                        child: AppTextField(
                          controller: passCtrl,
                          label: isEdit
                              ? 'New Password (optional)'
                              : 'Login Password * (min 6 chars)',
                          isPassword: true,
                        ),
                      ),
                    ],
                  ),
                  if (isEdit) ...[
                    const SizedBox(height: 6),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Account Active'),
                      value: isActive,
                      onChanged: (v) => setDialogState(() => isActive = v),
                    ),
                  ],
                  const SizedBox(height: AppSpacing.md),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Drawer & Action Permissions',
                          style: Theme.of(ctx).textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      TextButton(
                        onPressed: () =>
                            setDialogState(() => applyPreset('ALL')),
                        child: const Text('Select All'),
                      ),
                      TextButton(
                        onPressed: () =>
                            setDialogState(() => applyPreset('VIEW_ONLY')),
                        child: const Text('View Only'),
                      ),
                      TextButton(
                        onPressed: () =>
                            setDialogState(() => applyPreset('CLEAR')),
                        child: const Text('Clear'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Container(
                    decoration: BoxDecoration(
                      border: Border.all(color: AppColors.border),
                      borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
                    ),
                    child: Column(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 8,
                          ),
                          decoration: const BoxDecoration(
                            color: AppColors.surfaceVariant,
                            borderRadius: BorderRadius.vertical(
                              top: Radius.circular(AppSpacing.radiusSm),
                            ),
                          ),
                          child: const Row(
                            children: [
                              Expanded(
                                flex: 3,
                                child: Text(
                                  'Drawer Section',
                                  style: TextStyle(
                                    fontWeight: FontWeight.w700,
                                    fontSize: 12,
                                  ),
                                ),
                              ),
                              SizedBox(
                                width: 54,
                                child: Center(
                                  child: Text(
                                    'View',
                                    style: TextStyle(
                                      fontWeight: FontWeight.w700,
                                      fontSize: 12,
                                    ),
                                  ),
                                ),
                              ),
                              SizedBox(
                                width: 54,
                                child: Center(
                                  child: Text(
                                    'Add',
                                    style: TextStyle(
                                      fontWeight: FontWeight.w700,
                                      fontSize: 12,
                                    ),
                                  ),
                                ),
                              ),
                              SizedBox(
                                width: 54,
                                child: Center(
                                  child: Text(
                                    'Edit',
                                    style: TextStyle(
                                      fontWeight: FontWeight.w700,
                                      fontSize: 12,
                                    ),
                                  ),
                                ),
                              ),
                              SizedBox(
                                width: 54,
                                child: Center(
                                  child: Text(
                                    'Delete',
                                    style: TextStyle(
                                      fontWeight: FontWeight.w700,
                                      fontSize: 12,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        ..._drawerModules.map((mod) {
                          final row = matrix[mod.key]!;
                          return Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 2,
                            ),
                            decoration: const BoxDecoration(
                              border: Border(
                                top: BorderSide(color: AppColors.divider),
                              ),
                            ),
                            child: Row(
                              children: [
                                Expanded(
                                  flex: 3,
                                  child: Text(
                                    mod.label,
                                    style: const TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                                for (final act in [
                                  'view',
                                  'add',
                                  'edit',
                                  'delete',
                                ])
                                  SizedBox(
                                    width: 54,
                                    child: Center(
                                      child: Checkbox(
                                        value: row[act] == true,
                                        onChanged: (v) {
                                          setDialogState(() {
                                            final checked = v == true;
                                            row[act] = checked;
                                            // If Add/Edit/Delete is checked, auto-enable View
                                            if (checked && act != 'view') {
                                              row['view'] = true;
                                            }
                                            // If View is unchecked, uncheck Add/Edit/Delete
                                            if (!checked && act == 'view') {
                                              row['add'] = false;
                                              row['edit'] = false;
                                              row['delete'] = false;
                                            }
                                          });
                                        },
                                      ),
                                    ),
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
          actions: [
            TextButton(
              onPressed: saving ? null : () => Navigator.of(ctx).pop(),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: saving
                  ? null
                  : () async {
                      final name = nameCtrl.text.trim();
                      final email = emailCtrl.text.trim();
                      final pass = passCtrl.text;
                      if (name.length < 2) {
                        setDialogState(() => err = 'Enter valid name.');
                        return;
                      }
                      if (!isEdit && !email.contains('@')) {
                        setDialogState(() => err = 'Enter valid login email.');
                        return;
                      }
                      if (!isEdit && pass.length < 6) {
                        setDialogState(
                          () => err = 'Password must be at least 6 chars.',
                        );
                        return;
                      }
                      setDialogState(() {
                        saving = true;
                        err = null;
                      });
                      try {
                        if (isEdit) {
                          await _api.put<Map<String, dynamic>>(
                            '${ApiEndpoints.vendorSubVendors}/${existing['id']}',
                            data: {
                              'fullName': name,
                              'phone': phoneCtrl.text.trim(),
                              if (pass.length >= 6) 'password': pass,
                              'isActive': isActive,
                              'permissions': matrix,
                            },
                          );
                        } else {
                          await _api.post<Map<String, dynamic>>(
                            ApiEndpoints.vendorSubVendors,
                            data: {
                              'fullName': name,
                              'email': email,
                              'phone': phoneCtrl.text.trim(),
                              'password': pass,
                              'permissions': matrix,
                            },
                          );
                        }
                        if (ctx.mounted) Navigator.of(ctx).pop();
                        await _loadSubVendors();
                      } catch (e) {
                        if (ctx.mounted) {
                          setDialogState(() {
                            saving = false;
                            err = formatErrorMessage(e);
                          });
                        }
                      }
                    },
              child: Text(saving ? 'Saving...' : 'Save Sub-Vendor'),
            ),
          ],
        ),
      ),
    );

    nameCtrl.dispose();
    emailCtrl.dispose();
    phoneCtrl.dispose();
    passCtrl.dispose();
  }

  Future<void> _deleteSubVendor(Map<String, dynamic> sv) async {
    final ok = await AppDialog.showConfirmation(
      context,
      title: 'Remove Sub-Vendor?',
      message:
          'Deactivate "${sv['fullName']}" (${sv['email']})? They will no longer be able to log in.',
      confirmLabel: 'Remove',
      isDestructive: true,
    );
    if (!ok || !mounted) return;
    try {
      await _api.delete<Map<String, dynamic>>(
        '${ApiEndpoints.vendorSubVendors}/${sv['id']}',
      );
      await _loadSubVendors();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(formatErrorMessage(e))),
        );
      }
    }
  }

  List<String> _summarizePermissions(Map<String, dynamic>? raw) {
    if (raw == null || raw.isEmpty) return const ['No permissions assigned'];
    final chips = <String>[];
    for (final m in _drawerModules) {
      final p = raw[m.key] as Map<String, dynamic>?;
      if (p == null || p['view'] != true) continue;
      final acts = <String>[
        'View',
        if (p['add'] == true) 'Add',
        if (p['edit'] == true) 'Edit',
        if (p['delete'] == true) 'Delete',
      ];
      chips.add('${m.label}: ${acts.join('/')}');
    }
    return chips.isEmpty ? const ['No drawer access'] : chips;
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const AppLoadingIndicator(message: 'Loading Sub-Vendors...');
    }
    if (_error != null) {
      return AppErrorState(message: _error!, onRetry: _loadSubVendors);
    }

    final canAdd = widget.user.canAdd('subVendors');
    final canEdit = widget.user.canEdit('subVendors');
    final canDelete = widget.user.canDelete('subVendors');

    return SingleChildScrollView(
      padding: ResponsiveBreakpoints.pagePadding(context),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1120),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SaasPageHeader(
                title: 'Sub-Vendors & Access Control',
                subtitle:
                    'Create manager/staff vendor logins with exact View, Add, Edit & Delete access per drawer section.',
                leadingBadge: AppStatusBadge(
                  label: '${_subVendors.length} Sub-Vendors',
                  tone: AppStatusTone.info,
                ),
                actions: [
                  if (canAdd)
                    ElevatedButton.icon(
                      onPressed: () => _showSubVendorDialog(),
                      icon: const Icon(Icons.person_add_alt_1_rounded, size: 18),
                      label: const Text('Add Sub-Vendor'),
                    ),
                  IconButton.outlined(
                    onPressed: _loadSubVendors,
                    icon: const Icon(Icons.refresh_rounded, size: 18),
                    tooltip: 'Refresh',
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.md),
              if (_subVendors.isEmpty)
                AppEmptyState(
                  icon: Icons.admin_panel_settings_outlined,
                  title: 'No Sub-Vendors yet',
                  message:
                      'Create a Sub-Vendor (e.g. "Ram") and choose exactly which drawer sections they can View, Add, Edit, or Delete.',
                  actionLabel: canAdd ? 'Add Sub-Vendor' : null,
                  onAction: canAdd ? () => _showSubVendorDialog() : null,
                )
              else
                ..._subVendors.map((sv) {
                  final active = sv['isActive'] != false;
                  final summary = _summarizePermissions(
                    sv['permissions'] as Map<String, dynamic>?,
                  );
                  return Padding(
                    padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                    child: AppCard(
                      padding: AppSpacing.cardPaddingLg,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              CircleAvatar(
                                radius: 20,
                                backgroundColor: AppColors.primaryContainer,
                                child: Text(
                                  (sv['fullName']?.toString() ?? 'S')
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
                                      sv['fullName']?.toString() ?? '',
                                      style: Theme.of(context)
                                          .textTheme
                                          .titleMedium
                                          ?.copyWith(
                                            fontWeight: FontWeight.w800,
                                          ),
                                    ),
                                    Text(
                                      '${sv['email']}${sv['phone'] != null && sv['phone'].toString().isNotEmpty ? ' · ${sv['phone']}' : ''}',
                                      style: Theme.of(context)
                                          .textTheme
                                          .bodySmall,
                                    ),
                                  ],
                                ),
                              ),
                              AppStatusBadge(
                                label: active ? 'ACTIVE' : 'DISABLED',
                                tone: active
                                    ? AppStatusTone.success
                                    : AppStatusTone.error,
                              ),
                              if (canEdit) ...[
                                const SizedBox(width: 8),
                                AppSvgIconButton(
                                  assetPath: AppSvgAssets.edit,
                                  tooltip: 'Edit Permissions',
                                  onPressed: () =>
                                      _showSubVendorDialog(existing: sv),
                                ),
                              ],
                              if (canDelete) ...[
                                const SizedBox(width: 4),
                                AppSvgIconButton(
                                  assetPath: AppSvgAssets.delete,
                                  tooltip: 'Remove Sub-Vendor',
                                  onPressed: () => _deleteSubVendor(sv),
                                ),
                              ],
                            ],
                          ),
                          const SizedBox(height: AppSpacing.sm),
                          Wrap(
                            spacing: 6,
                            runSpacing: 6,
                            children: summary
                                .map(
                                  (label) => Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 4,
                                    ),
                                    decoration: BoxDecoration(
                                      color: AppColors.surfaceVariant,
                                      borderRadius: BorderRadius.circular(
                                        AppSpacing.radiusFull,
                                      ),
                                      border: Border.all(
                                        color: AppColors.border,
                                      ),
                                    ),
                                    child: Text(
                                      label,
                                      style: const TextStyle(
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                )
                                .toList(),
                          ),
                        ],
                      ),
                    ),
                  );
                }),
            ],
          ),
        ),
      ),
    );
  }
}
