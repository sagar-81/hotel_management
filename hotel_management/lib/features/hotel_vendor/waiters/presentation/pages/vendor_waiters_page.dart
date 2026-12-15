import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:hotel_management/app/di/injection_container.dart';
import 'package:hotel_management/core/errors/exceptions.dart';
import 'package:hotel_management/core/network/api_client.dart';
import 'package:hotel_management/core/network/api_endpoints.dart';
import 'package:hotel_management/core/theme/app_colors.dart';
import 'package:hotel_management/core/theme/app_spacing.dart';
import 'package:hotel_management/core/utils/input_validators.dart';
import 'package:hotel_management/core/utils/media_url.dart';
import 'package:hotel_management/core/widgets/app_button.dart';
import 'package:hotel_management/core/widgets/app_card.dart';
import 'package:hotel_management/core/widgets/app_dialog.dart';
import 'package:hotel_management/core/widgets/app_loading_indicator.dart';
import 'package:hotel_management/core/widgets/app_state_view.dart';
import 'package:hotel_management/core/widgets/app_status_badge.dart';
import 'package:hotel_management/core/widgets/app_text_field.dart';
import 'package:hotel_management/features/hotel_vendor/waiters/data/models/waiter_member.dart';

/// Vendor Waiters team management page (photo, name, 10-digit mobile)
/// shown as gradient cards so waiters can be assigned to orders.
class VendorWaitersPage extends StatefulWidget {
  const VendorWaitersPage({super.key});

  @override
  State<VendorWaitersPage> createState() => _VendorWaitersPageState();
}

class _VendorWaitersPageState extends State<VendorWaitersPage> {
  final ApiClient _api = sl<ApiClient>();
  final ImagePicker _picker = ImagePicker();

  bool _isLoading = true;
  String? _error;
  List<WaiterMember> _waiters = [];

  @override
  void initState() {
    super.initState();
    _loadWaiters();
  }

  Future<void> _loadWaiters() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final res = await _api.get<Map<String, dynamic>>(
        ApiEndpoints.vendorWaiters,
      );
      final rawList = res.data?['data'] as List<dynamic>? ?? [];
      final list = rawList
          .whereType<Map<String, dynamic>>()
          .map(WaiterMember.fromJson)
          .toList();
      if (!mounted) return;
      setState(() {
        _waiters = list;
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

  String _inferMimeType(XFile file) {
    final mime = file.mimeType?.toLowerCase();
    if (mime != null && mime.startsWith('image/')) return mime;
    final lower = file.name.toLowerCase();
    if (lower.endsWith('.png')) return 'image/png';
    if (lower.endsWith('.webp')) return 'image/webp';
    return 'image/jpeg';
  }

  Future<void> _showWaiterDialog({WaiterMember? existing}) async {
    final nameCtrl = TextEditingController(text: existing?.name ?? '');
    final phoneCtrl = TextEditingController(text: existing?.phone ?? '');
    String? photoUrl = existing?.photoUrl;
    bool isActive = existing?.isActive ?? true;
    bool uploading = false;
    bool saving = false;
    String? dialogErr;

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) {
          final previewUrl = resolveMediaUrl(photoUrl);
          return AlertDialog(
            title: Text(existing == null ? 'Add Waiter' : 'Edit Waiter'),
            content: SizedBox(
              width: 390,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (dialogErr != null) ...[
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: AppColors.errorContainer,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          dialogErr!,
                          style: const TextStyle(
                            color: AppColors.error,
                            fontSize: 12.5,
                          ),
                        ),
                      ),
                      const SizedBox(height: AppSpacing.sm),
                    ],
                    Center(
                      child: Column(
                        children: [
                          CircleAvatar(
                            radius: 40,
                            backgroundColor: AppColors.primaryContainer,
                            backgroundImage: previewUrl.isNotEmpty
                                ? NetworkImage(previewUrl)
                                : null,
                            child: previewUrl.isEmpty
                                ? const Icon(
                                    Icons.person_rounded,
                                    size: 38,
                                    color: AppColors.primary,
                                  )
                                : null,
                          ),
                          const SizedBox(height: 8),
                          Wrap(
                            spacing: 8,
                            children: [
                              OutlinedButton.icon(
                                onPressed: uploading
                                    ? null
                                    : () async {
                                        try {
                                          final picked =
                                              await _picker.pickImage(
                                                source: ImageSource.gallery,
                                                imageQuality: 85,
                                              );
                                          if (picked == null) return;
                                          setDialogState(() {
                                            uploading = true;
                                            dialogErr = null;
                                          });
                                          final bytes =
                                              await picked.readAsBytes();
                                          final res = await _api
                                              .post<Map<String, dynamic>>(
                                                '/vendor/uploads/image',
                                                data: {
                                                  'fileName': picked.name,
                                                  'mimeType':
                                                      _inferMimeType(picked),
                                                  'dataBase64':
                                                      base64Encode(bytes),
                                                },
                                              );
                                          final uploadedUrl =
                                              res.data?['data']?['url']
                                                  ?.toString();
                                          if (ctx.mounted) {
                                            setDialogState(() {
                                              uploading = false;
                                              if (uploadedUrl != null &&
                                                  uploadedUrl.isNotEmpty) {
                                                photoUrl = uploadedUrl;
                                              }
                                            });
                                          }
                                        } catch (e) {
                                          if (ctx.mounted) {
                                            setDialogState(() {
                                              uploading = false;
                                              dialogErr = formatErrorMessage(e);
                                            });
                                          }
                                        }
                                      },
                                icon: uploading
                                    ? const SizedBox(
                                        width: 14,
                                        height: 14,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                        ),
                                      )
                                    : const Icon(
                                        Icons.add_a_photo_outlined,
                                        size: 16,
                                      ),
                                label: Text(
                                  uploading
                                      ? 'Uploading...'
                                      : (previewUrl.isNotEmpty
                                            ? 'Change Photo'
                                            : 'Upload Photo'),
                                ),
                              ),
                              if (photoUrl != null && photoUrl!.isNotEmpty)
                                TextButton(
                                  onPressed: () =>
                                      setDialogState(() => photoUrl = null),
                                  child: const Text('Remove'),
                                ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: AppSpacing.md),
                    AppTextField(
                      controller: nameCtrl,
                      label: 'Waiter Name *',
                      prefixIcon: Icons.badge_outlined,
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    AppTextField(
                      controller: phoneCtrl,
                      label: 'Mobile Number (10 digits) *',
                      prefixIcon: Icons.phone_outlined,
                      keyboardType: TextInputType.phone,
                      inputFormatters: AppInputValidators.phoneFormatters,
                      maxLength: 10,
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Active / On Duty'),
                      value: isActive,
                      onChanged: (v) => setDialogState(() => isActive = v),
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
              AppButton(
                label: saving
                    ? 'Saving...'
                    : (existing == null ? 'Add Waiter' : 'Save'),
                fullWidth: false,
                onPressed: saving
                    ? null
                    : () async {
                        final name = nameCtrl.text.trim();
                        final phone = phoneCtrl.text.trim();
                        if (name.length < 2) {
                          setDialogState(
                            () => dialogErr = 'Waiter name is required.',
                          );
                          return;
                        }
                        if (!AppInputValidators.isValidPhone10(phone)) {
                          setDialogState(
                            () => dialogErr =
                                'Enter a valid 10-digit mobile number.',
                          );
                          return;
                        }
                        setDialogState(() {
                          saving = true;
                          dialogErr = null;
                        });
                        try {
                          final payload = {
                            'name': name,
                            'phone': phone,
                            'photoUrl': photoUrl,
                            'isActive': isActive,
                          };
                          if (existing == null) {
                            await _api.post<Map<String, dynamic>>(
                              ApiEndpoints.vendorWaiters,
                              data: payload,
                            );
                          } else {
                            await _api.put<Map<String, dynamic>>(
                              '${ApiEndpoints.vendorWaiters}/${existing.id}',
                              data: payload,
                            );
                          }
                          if (ctx.mounted) Navigator.of(ctx).pop();
                          await _loadWaiters();
                        } catch (e) {
                          if (ctx.mounted) {
                            setDialogState(() {
                              saving = false;
                              dialogErr = formatErrorMessage(e);
                            });
                          }
                        }
                      },
              ),
            ],
          );
        },
      ),
    );
    nameCtrl.dispose();
    phoneCtrl.dispose();
  }

  Future<void> _deleteWaiter(WaiterMember waiter) async {
    final confirmed = await AppDialog.showConfirmation(
      context,
      title: 'Remove Waiter',
      message: 'Remove "${waiter.name}" from your waiters team?',
      confirmLabel: 'Remove',
      isDestructive: true,
    );
    if (!confirmed || !mounted) return;
    try {
      await _api.delete<Map<String, dynamic>>(
        '${ApiEndpoints.vendorWaiters}/${waiter.id}',
      );
      await _loadWaiters();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(formatErrorMessage(e))));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Padding(
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.all(AppSpacing.md),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  Color(0xFF0F172A),
                  Color(0xFF1E3A8A),
                  Color(0xFF1D4ED8),
                ],
              ),
              borderRadius: BorderRadius.circular(18),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x331E3A8A),
                  blurRadius: 16,
                  offset: Offset(0, 8),
                ),
              ],
            ),
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: AppSpacing.sm,
              runSpacing: AppSpacing.sm,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Waiters & Table Service Team (${_waiters.length})',
                      style: textTheme.titleLarge?.copyWith(
                        color: Colors.white,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Assign a waiter when accepting orders so guests see their server photo, name & call button.',
                      style: textTheme.bodySmall?.copyWith(
                        color: Colors.white.withValues(alpha: 0.85),
                      ),
                    ),
                  ],
                ),
                ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.white,
                    foregroundColor: const Color(0xFF1E3A8A),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  onPressed: () => _showWaiterDialog(),
                  icon: const Icon(Icons.person_add_alt_1_rounded),
                  label: const Text(
                    'Add Waiter',
                    style: TextStyle(fontWeight: FontWeight.w800),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          Expanded(
            child: _isLoading
                ? const AppLoadingIndicator(message: 'Loading waiters...')
                : _error != null
                ? AppErrorState(message: _error!, onRetry: _loadWaiters)
                : _waiters.isEmpty
                ? AppEmptyState(
                    icon: Icons.badge_outlined,
                    title: 'No Waiters Added Yet',
                    message:
                        'Add your waiters with photo, name & 10-digit mobile number to assign them to table orders.',
                    actionLabel: 'Add First Waiter',
                    onAction: () => _showWaiterDialog(),
                  )
                : RefreshIndicator(
                    onRefresh: _loadWaiters,
                    child: LayoutBuilder(
                      builder: (context, constraints) {
                        final w = constraints.maxWidth;
                        final cols = w >= 920
                            ? 3
                            : w >= 560
                            ? 2
                            : 1;
                        return GridView.builder(
                          itemCount: _waiters.length,
                          gridDelegate:
                              SliverGridDelegateWithFixedCrossAxisCount(
                                crossAxisCount: cols,
                                crossAxisSpacing: AppSpacing.md,
                                mainAxisSpacing: AppSpacing.md,
                                mainAxisExtent: 112,
                              ),
                          itemBuilder: (_, idx) {
                            final waiter = _waiters[idx];
                            final photo = waiter.resolvedPhotoUrl;
                            return AppCard(
                              padding: const EdgeInsets.all(12),
                              gradient: const LinearGradient(
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                                colors: [
                                  Color(0xFFFFFFFF),
                                  Color(0xFFE0ECFF),
                                ],
                              ),
                              borderColor: waiter.isActive
                                  ? AppColors.primary.withValues(alpha: 0.28)
                                  : Colors.grey.shade300,
                              child: Row(
                                children: [
                                  Container(
                                    width: 60,
                                    height: 60,
                                    decoration: BoxDecoration(
                                      shape: BoxShape.circle,
                                      gradient: AppColors.primaryGradient,
                                      border: Border.all(
                                        color: Colors.white,
                                        width: 2,
                                      ),
                                    ),
                                    clipBehavior: Clip.antiAlias,
                                    child: photo.isNotEmpty
                                        ? Image.network(
                                            photo,
                                            fit: BoxFit.cover,
                                            errorBuilder: (_, _, _) => Center(
                                              child: Text(
                                                waiter.name.isNotEmpty
                                                    ? waiter.name[0]
                                                          .toUpperCase()
                                                    : 'W',
                                                style: const TextStyle(
                                                  color: Colors.white,
                                                  fontWeight: FontWeight.w800,
                                                  fontSize: 22,
                                                ),
                                              ),
                                            ),
                                          )
                                        : Center(
                                            child: Text(
                                              waiter.name.isNotEmpty
                                                  ? waiter.name[0].toUpperCase()
                                                  : 'W',
                                              style: const TextStyle(
                                                color: Colors.white,
                                                fontWeight: FontWeight.w800,
                                                fontSize: 22,
                                              ),
                                            ),
                                          ),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      mainAxisAlignment:
                                          MainAxisAlignment.center,
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Row(
                                          children: [
                                            Expanded(
                                              child: Text(
                                                waiter.name,
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: textTheme.titleSmall
                                                    ?.copyWith(
                                                      fontWeight:
                                                          FontWeight.w800,
                                                    ),
                                              ),
                                            ),
                                            AppStatusBadge(
                                              label: waiter.isActive
                                                  ? 'Active'
                                                  : 'Off Duty',
                                              tone: waiter.isActive
                                                  ? AppStatusTone.success
                                                  : AppStatusTone.neutral,
                                            ),
                                          ],
                                        ),
                                        const SizedBox(height: 4),
                                        Row(
                                          children: [
                                            const Icon(
                                              Icons.phone_rounded,
                                              size: 14,
                                              color: AppColors.primary,
                                            ),
                                            const SizedBox(width: 4),
                                            Text(
                                              waiter.phone,
                                              style: textTheme.bodySmall
                                                  ?.copyWith(
                                                    fontWeight: FontWeight.w700,
                                                    color:
                                                        AppColors.textSecondary,
                                                  ),
                                            ),
                                          ],
                                        ),
                                      ],
                                    ),
                                  ),
                                  Column(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      IconButton(
                                        icon: const Icon(
                                          Icons.edit_outlined,
                                          size: 20,
                                        ),
                                        tooltip: 'Edit Waiter',
                                        padding: EdgeInsets.zero,
                                        constraints: const BoxConstraints(),
                                        onPressed: () =>
                                            _showWaiterDialog(existing: waiter),
                                      ),
                                      const SizedBox(height: 10),
                                      IconButton(
                                        icon: const Icon(
                                          Icons.delete_outline,
                                          size: 20,
                                          color: AppColors.error,
                                        ),
                                        tooltip: 'Remove Waiter',
                                        padding: EdgeInsets.zero,
                                        constraints: const BoxConstraints(),
                                        onPressed: () => _deleteWaiter(waiter),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            );
                          },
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
