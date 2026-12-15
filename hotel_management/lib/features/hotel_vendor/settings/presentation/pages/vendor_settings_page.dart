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
import 'package:hotel_management/core/widgets/app_status_badge.dart';
import 'package:hotel_management/core/widgets/app_text_field.dart';
import 'package:hotel_management/core/widgets/multi_image_picker_section.dart';
import 'package:hotel_management/core/utils/external_launcher.dart';
import 'package:hotel_management/features/authentication/domain/entities/auth_user.dart';
import 'package:hotel_management/features/hotel_vendor/kitchen_staff/presentation/widgets/kitchen_staff_section.dart';

class VendorSettingsPage extends StatefulWidget {
  const VendorSettingsPage({
    required this.user,
    required this.onLogout,
    super.key,
  });

  final AuthUser user;
  final VoidCallback onLogout;

  @override
  State<VendorSettingsPage> createState() => _VendorSettingsPageState();
}

class _VendorSettingsPageState extends State<VendorSettingsPage> {
  final ApiClient _api = sl<ApiClient>();
  Map<String, dynamic>? _subscriptionSummary;
  List<Map<String, dynamic>> _availablePlans = [];
  Map<String, dynamic>? _platformContact;
  bool _loadingSub = true;

  // Dynamic Billing Settings
  bool _gstEnabled = false;
  bool _platformFeeEnabled = false;
  final _gstPctCtrl = TextEditingController(text: '5.00');
  final _platformFeeCtrl = TextEditingController(text: '0.00');
  final _addressCtrl = TextEditingController();
  List<String> _hotelImages = [];
  bool _savingBilling = false;
  bool _savingHotelDetails = false;

  // Hotel Coupons
  List<Map<String, dynamic>> _coupons = [];

  @override
  void initState() {
    super.initState();
    _loadProfile();
    _loadBillingAndCoupons();
  }

  @override
  void dispose() {
    _gstPctCtrl.dispose();
    _platformFeeCtrl.dispose();
    _addressCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadBillingAndCoupons() async {
    try {
      final results = await Future.wait([
        _api.get<Map<String, dynamic>>('/vendor/billing-settings'),
        _api.get<Map<String, dynamic>>('/vendor/coupons'),
      ]);
      final billing = results[0].data?['data'] as Map<String, dynamic>? ?? {};
      final couponsRaw = results[1].data?['data'] as List<dynamic>? ?? [];
      if (mounted) {
        setState(() {
          _gstEnabled = billing['gstEnabled'] == true;
          _platformFeeEnabled = billing['platformFeeEnabled'] == true;
          _gstPctCtrl.text = billing['gstPercentage']?.toString() ?? '5.00';
          _platformFeeCtrl.text =
              billing['platformFeeAmount']?.toString() ?? '0.00';
          _coupons = couponsRaw.cast<Map<String, dynamic>>();
        });
      }
    } catch (_) {}
  }

  Future<void> _saveBillingSettings() async {
    if (!AppInputValidators.isValidPrice(_gstPctCtrl.text, allowZero: true) ||
        !AppInputValidators.isValidPrice(
          _platformFeeCtrl.text,
          allowZero: true,
        )) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Enter valid numeric GST % and Platform Fee amounts.'),
        ),
      );
      return;
    }
    setState(() => _savingBilling = true);
    try {
      await _api.put<Map<String, dynamic>>(
        '/vendor/billing-settings',
        data: {
          'gstEnabled': _gstEnabled,
          'gstPercentage': double.parse(_gstPctCtrl.text.trim()),
          'platformFeeEnabled': _platformFeeEnabled,
          'platformFeeAmount': double.parse(_platformFeeCtrl.text.trim()),
        },
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Billing & GST settings saved.')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(formatErrorMessage(e))),
        );
      }
    } finally {
      if (mounted) setState(() => _savingBilling = false);
    }
  }

  Future<void> _showCouponDialog({Map<String, dynamic>? coupon}) async {
    final isEdit = coupon != null;
    final codeCtrl = TextEditingController(
      text: coupon?['code']?.toString() ?? '',
    );
    final descCtrl = TextEditingController(
      text: coupon?['description']?.toString() ?? '',
    );
    final valCtrl = TextEditingController(
      text: coupon?['discountValue']?.toString() ?? '',
    );
    final minCtrl = TextEditingController(
      text: coupon?['minOrderAmount']?.toString() ?? '0.00',
    );
    final maxCtrl = TextEditingController(
      text: coupon?['maxDiscountAmount']?.toString() ?? '',
    );
    String discountType = coupon?['discountType']?.toString() ?? 'PERCENTAGE';
    bool isActive = coupon?['isActive'] != false;
    String? dialogErr;
    bool saving = false;

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: Text(isEdit ? 'Edit Coupon' : 'Create Hotel Coupon'),
          content: SizedBox(
            width: 400,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (dialogErr != null) ...[
                    Container(
                      padding: const EdgeInsets.all(AppSpacing.sm),
                      decoration: BoxDecoration(
                        color: Theme.of(ctx).colorScheme.errorContainer,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        dialogErr!,
                        style: TextStyle(
                          color: Theme.of(ctx).colorScheme.onErrorContainer,
                          fontSize: 13,
                        ),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.sm),
                  ],
                  AppTextField(
                    controller: codeCtrl,
                    label: 'Coupon Code * (e.g. RAM10)',
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  DropdownButtonFormField<String>(
                    initialValue: discountType,
                    decoration:
                        const InputDecoration(labelText: 'Discount Type'),
                    items: const [
                      DropdownMenuItem(
                        value: 'PERCENTAGE',
                        child: Text('Percentage (%)'),
                      ),
                      DropdownMenuItem(
                        value: 'FIXED',
                        child: Text('Flat Amount (₹)'),
                      ),
                    ],
                    onChanged: (v) {
                      if (v != null) setDialogState(() => discountType = v);
                    },
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  AppTextField(
                    controller: valCtrl,
                    label: discountType == 'PERCENTAGE'
                        ? 'Discount % *'
                        : 'Discount Amount (₹) *',
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    inputFormatters: AppInputValidators.priceFormatters,
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  Row(
                    children: [
                      Expanded(
                        child: AppTextField(
                          controller: minCtrl,
                          label: 'Min Order (₹)',
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          inputFormatters: AppInputValidators.priceFormatters,
                        ),
                      ),
                      if (discountType == 'PERCENTAGE') ...[
                        const SizedBox(width: AppSpacing.sm),
                        Expanded(
                          child: AppTextField(
                            controller: maxCtrl,
                            label: 'Max Discount (₹)',
                            keyboardType:
                                const TextInputType.numberWithOptions(
                              decimal: true,
                            ),
                            inputFormatters: AppInputValidators.priceFormatters,
                          ),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  AppTextField(
                    controller: descCtrl,
                    label: 'Description (optional)',
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Active'),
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
            FilledButton(
              onPressed: saving
                  ? null
                  : () async {
                      final code = codeCtrl.text.trim().toUpperCase();
                      if (code.length < 2) {
                        setDialogState(
                          () => dialogErr = 'Coupon code must be >= 2 chars.',
                        );
                        return;
                      }
                      if (!AppInputValidators.isValidPrice(valCtrl.text)) {
                        setDialogState(
                          () => dialogErr = 'Enter a valid discount value > 0.',
                        );
                        return;
                      }
                      setDialogState(() {
                        saving = true;
                        dialogErr = null;
                      });
                      final payload = {
                        'code': code,
                        'discountType': discountType,
                        'discountValue': valCtrl.text.trim(),
                        'minOrderAmount': minCtrl.text.trim().isEmpty
                            ? '0.00'
                            : minCtrl.text.trim(),
                        if (discountType == 'PERCENTAGE' &&
                            maxCtrl.text.trim().isNotEmpty)
                          'maxDiscountAmount': maxCtrl.text.trim()
                        else
                          'maxDiscountAmount': null,
                        'description': descCtrl.text.trim(),
                        'isActive': isActive,
                      };
                      try {
                        if (isEdit) {
                          await _api.put<Map<String, dynamic>>(
                            '/vendor/coupons/${coupon['id']}',
                            data: payload,
                          );
                        } else {
                          await _api.post<Map<String, dynamic>>(
                            '/vendor/coupons',
                            data: payload,
                          );
                        }
                        if (ctx.mounted) Navigator.of(ctx).pop();
                        await _loadBillingAndCoupons();
                      } catch (e) {
                        if (ctx.mounted) {
                          setDialogState(() {
                            saving = false;
                            dialogErr = formatErrorMessage(e);
                          });
                        }
                      }
                    },
              child: Text(saving ? 'Saving...' : (isEdit ? 'Update' : 'Create')),
            ),
          ],
        ),
      ),
    );
    codeCtrl.dispose();
    descCtrl.dispose();
    valCtrl.dispose();
    minCtrl.dispose();
    maxCtrl.dispose();
  }

  Future<void> _deleteCoupon(Map<String, dynamic> coupon) async {
    try {
      await _api.delete<Map<String, dynamic>>(
        '/vendor/coupons/${coupon['id']}',
      );
      await _loadBillingAndCoupons();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(formatErrorMessage(e))),
        );
      }
    }
  }

  Future<void> _saveHotelDetails() async {
    setState(() => _savingHotelDetails = true);
    try {
      await _api.put<Map<String, dynamic>>(
        ApiEndpoints.vendorProfile,
        data: {
          'address': _addressCtrl.text.trim(),
          'images': _hotelImages,
        },
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Hotel address & photos updated!'),
          backgroundColor: AppColors.success,
        ),
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(formatErrorMessage(e))),
        );
      }
    } finally {
      if (mounted) setState(() => _savingHotelDetails = false);
    }
  }

  Widget _buildHotelGalleryCard(TextTheme textTheme) {
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Hotel Address & Photos',
            style: textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 4),
          Text(
            'Shown to customers at the top of your QR menu (up to 5 photos).',
            style: textTheme.bodySmall,
          ),
          const SizedBox(height: AppSpacing.sm),
          AppTextField(
            controller: _addressCtrl,
            label: 'Hotel Address',
            maxLines: 2,
          ),
          const SizedBox(height: AppSpacing.md),
          MultiImagePickerSection(
            images: _hotelImages,
            uploadEndpoint: '/vendor/uploads/image',
            title: 'Hotel Photos (up to 5)',
            onChanged: (next) => setState(() => _hotelImages = next),
          ),
          const SizedBox(height: AppSpacing.md),
          AppButton(
            label: _savingHotelDetails ? 'Saving...' : 'Save Hotel Details',
            icon: Icons.save_outlined,
            onPressed: _savingHotelDetails ? null : _saveHotelDetails,
          ),
        ],
      ),
    );
  }

  Future<void> _loadProfile() async {
    try {
      final res = await _api.get<Map<String, dynamic>>(
        ApiEndpoints.vendorProfile,
      );
      Map<String, dynamic>? contactData;
      try {
        final contactRes = await _api.get<Map<String, dynamic>>(
          ApiEndpoints.vendorPlatformContact,
        );
        contactData = contactRes.data?['data'] as Map<String, dynamic>?;
      } catch (_) {}
      final data = res.data?['data'] as Map<String, dynamic>? ?? {};
      final rawImgs = data['images'] as List<dynamic>? ?? const [];
      final imgs = rawImgs
          .map((e) => e.toString().trim())
          .where((e) => e.isNotEmpty)
          .toList();
      if (imgs.isEmpty &&
          data['coverImageUrl'] != null &&
          data['coverImageUrl'].toString().trim().isNotEmpty) {
        imgs.add(data['coverImageUrl'].toString().trim());
      }
      if (mounted) {
        setState(() {
          _subscriptionSummary =
              data['subscriptionSummary'] as Map<String, dynamic>?;
          _availablePlans = (data['availablePlans'] as List<dynamic>? ?? const [])
              .cast<Map<String, dynamic>>();
          _platformContact = contactData;
          _addressCtrl.text = data['address']?.toString() ?? '';
          _hotelImages = imgs;
          _loadingSub = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _loadingSub = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return SingleChildScrollView(
      padding: AppSpacing.pagePaddingMobile,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 680),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              AppCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Text(
                            widget.user.hotelName ?? 'Hotel Vendor Account',
                            style: textTheme.titleLarge,
                          ),
                        ),
                        AppStatusBadge(
                          label: widget.user.role.label,
                          tone: AppStatusTone.info,
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      'Manager: ${widget.user.fullName}',
                      style: textTheme.bodyMedium,
                    ),
                    Text(
                      'Email: ${widget.user.email}',
                      style: textTheme.bodySmall,
                    ),
                    if (widget.user.hotelId != null)
                      Text(
                        'Hotel ID: ${widget.user.hotelId}',
                        style: textTheme.bodySmall,
                      ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              _buildHotelGalleryCard(textTheme),
              const SizedBox(height: AppSpacing.md),
              _buildSubscriptionCard(textTheme),
              const SizedBox(height: AppSpacing.md),
              _buildBillingSettingsCard(textTheme),
              const SizedBox(height: AppSpacing.md),
              _buildCouponsCard(textTheme),
              const SizedBox(height: AppSpacing.md),
              const KitchenStaffSection(),
              const SizedBox(height: AppSpacing.lg),
              AppButton(
                label: 'Sign Out',
                icon: Icons.logout,
                variant: AppButtonVariant.destructive,
                onPressed: () async {
                  final confirmed = await AppDialog.showConfirmation(
                    context,
                    title: 'Sign Out',
                    message:
                        'Are you sure you want to sign out of the Vendor Portal?',
                    confirmLabel: 'Sign Out',
                    isDestructive: true,
                  );
                  if (confirmed) {
                    widget.onLogout();
                  }
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSubscriptionCard(TextTheme textTheme) {
    if (_loadingSub) {
      return const AppCard(
        child: Padding(
          padding: EdgeInsets.all(AppSpacing.md),
          child: Center(child: CircularProgressIndicator()),
        ),
      );
    }

    final sub = _subscriptionSummary;
    if (sub == null) {
      return AppCard(
        child: ListTile(
          leading: const Icon(
            Icons.workspace_premium_outlined,
            color: AppColors.warning,
          ),
          title: Text('Subscription Plan', style: textTheme.titleMedium),
          subtitle: const Text('No active subscription assigned yet.'),
        ),
      );
    }

    final isPermanent = sub['isPermanent'] == true;
    final totalDays = (sub['totalDays'] as num?)?.toInt() ?? 30;
    final daysRemaining = (sub['daysRemaining'] as num?)?.toInt() ?? 0;
    final progress = (sub['progress'] as num?)?.toDouble() ?? 1.0;
    final status = (sub['status'] as String?) ?? 'ACTIVE';
    final planName = (sub['planName'] as String?) ?? 'Free Starter';
    final subType = (sub['subscriptionType'] as String?) ?? 'FREE';
    final displayCycle =
        (sub['displayCycle'] as String?) ??
        (subType == 'FREE' ? 'FREE' : (sub['billingCycle'] as String?) ?? 'MONTHLY');
    final maxTables = (sub['maxTables'] as num?)?.toInt();
    final maxProducts = (sub['maxProducts'] as num?)?.toInt();
    final adminPhone = _platformContact?['supportPhone']?.toString().trim();
    final adminEmail = _platformContact?['supportEmail']?.toString().trim();

    final barColor = isPermanent
        ? AppColors.success
        : daysRemaining <= 0
        ? AppColors.error
        : daysRemaining <= 7
        ? AppColors.warning
        : AppColors.primary;

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '$planName ($displayCycle)',
                      style: textTheme.titleMedium,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      maxTables != null || maxProducts != null
                          ? 'Limits: ${maxTables ?? 'Unlimited'} tables • ${maxProducts ?? 'Unlimited'} products'
                          : 'Daily Subscription Validity',
                      style: textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
              AppStatusBadge(
                label: subType == 'FREE' ? 'FREE' : status,
                tone: status == 'ACTIVE'
                    ? AppStatusTone.success
                    : AppStatusTone.error,
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                isPermanent
                    ? (subType == 'FREE' ? 'Free Starter Plan' : 'Lifetime Access')
                    : '$daysRemaining ${daysRemaining == 1 ? 'Day' : 'Days'} Remaining',
                style: textTheme.headlineSmall?.copyWith(color: barColor),
              ),
              if (!isPermanent)
                Text(
                  '$daysRemaining / $totalDays days',
                  style: textTheme.labelMedium?.copyWith(
                    color: AppColors.textSecondary,
                  ),
                ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          ClipRRect(
            borderRadius: BorderRadius.circular(AppSpacing.radiusFull),
            child: LinearProgressIndicator(
              value: progress.clamp(0.0, 1.0),
              minHeight: 12,
              backgroundColor: AppColors.surfaceVariant,
              valueColor: AlwaysStoppedAnimation<Color>(barColor),
            ),
          ),
          if (!isPermanent && sub['expiresAt'] != null) ...[
            const SizedBox(height: AppSpacing.sm),
            Text(
              'Expires on: ${sub['expiresAt'].toString().split('T').first}',
              style: textTheme.bodySmall,
            ),
          ],
          if (_availablePlans.isNotEmpty) ...[
            const Divider(height: 24),
            Text(
              'Available Plans',
              style: textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 8),
            ..._availablePlans.map((p) {
              final pName = p['name']?.toString() ?? 'Plan';
              final pType = p['planType']?.toString() ?? 'PAID';
              final mPrice = p['monthlyPrice']?.toString() ?? '0';
              final yPrice = p['yearlyPrice']?.toString() ?? '0';
              final tables = p['maxTables'];
              final prods = p['maxProducts'];
              return Container(
                margin: const EdgeInsets.only(bottom: 8),
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: AppColors.surfaceVariant.withValues(alpha: 0.45),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: AppColors.border),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            pName,
                            style: textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          Text(
                            '${tables ?? 'Unlimited'} tables • ${prods ?? 'Unlimited'} products',
                            style: textTheme.bodySmall,
                          ),
                        ],
                      ),
                    ),
                    Text(
                      pType == 'FREE'
                          ? 'Free'
                          : '₹$mPrice/mo\n₹$yPrice/yr',
                      textAlign: TextAlign.right,
                      style: textTheme.labelMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                        color: AppColors.primary,
                      ),
                    ),
                  ],
                ),
              );
            }),
          ],
          if ((adminPhone != null && adminPhone.isNotEmpty) ||
              (adminEmail != null && adminEmail.isNotEmpty)) ...[
            const SizedBox(height: AppSpacing.sm),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.primaryContainer.withValues(alpha: 0.5),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: AppColors.primary.withValues(alpha: 0.25),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Need to upgrade or purchase a plan?',
                    style: textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Contact Main Admin directly to activate or extend your subscription:',
                    style: textTheme.bodySmall,
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      if (adminPhone != null && adminPhone.isNotEmpty)
                        FilledButton.icon(
                          onPressed: () => launchExternalContact(
                            context,
                            uriString: 'tel:$adminPhone',
                            displayValue: adminPhone,
                          ),
                          icon: const Icon(Icons.call_rounded, size: 18),
                          label: Text('Call $adminPhone'),
                        ),
                      if (adminEmail != null && adminEmail.isNotEmpty)
                        OutlinedButton.icon(
                          onPressed: () => launchExternalContact(
                            context,
                            uriString: 'mailto:$adminEmail',
                            displayValue: adminEmail,
                          ),
                          icon: const Icon(Icons.email_outlined, size: 18),
                          label: Text(adminEmail),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildBillingSettingsCard(TextTheme textTheme) {
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Bill Structure (GST & Platform Fee)',
            style: textTheme.titleMedium,
          ),
          const SizedBox(height: 4),
          Text(
            'Control GST (CGST + SGST) and Platform Fee shown on every customer bill.',
            style: textTheme.bodySmall,
          ),
          const SizedBox(height: AppSpacing.sm),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Enable GST on Customer Bills'),
            subtitle: const Text('Splits evenly into CGST & SGST on the bill'),
            value: _gstEnabled,
            onChanged: (v) => setState(() => _gstEnabled = v),
          ),
          if (_gstEnabled) ...[
            AppTextField(
              controller: _gstPctCtrl,
              label: 'Total GST % (e.g. 5.00 = 2.5% CGST + 2.5% SGST)',
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              inputFormatters: AppInputValidators.priceFormatters,
            ),
            const SizedBox(height: AppSpacing.sm),
          ],
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Charge Platform Fee'),
            value: _platformFeeEnabled,
            onChanged: (v) => setState(() => _platformFeeEnabled = v),
          ),
          if (_platformFeeEnabled) ...[
            AppTextField(
              controller: _platformFeeCtrl,
              label: 'Platform Fee Amount (₹)',
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              inputFormatters: AppInputValidators.priceFormatters,
            ),
            const SizedBox(height: AppSpacing.sm),
          ],
          const SizedBox(height: AppSpacing.xs),
          AppButton(
            label: _savingBilling ? 'Saving...' : 'Save Billing Settings',
            icon: Icons.save_outlined,
            fullWidth: false,
            onPressed: _savingBilling ? null : _saveBillingSettings,
          ),
        ],
      ),
    );
  }

  Widget _buildCouponsCard(TextTheme textTheme) {
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Hotel Coupon Codes (${_coupons.length})',
                  style: textTheme.titleMedium,
                ),
              ),
              AppButton(
                label: 'Add Coupon',
                icon: Icons.local_offer_outlined,
                fullWidth: false,
                onPressed: () => _showCouponDialog(),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          if (_coupons.isEmpty)
            Text(
              'No coupons created yet. Customers can apply active coupons on checkout.',
              style: textTheme.bodySmall,
            )
          else
            ..._coupons.map((c) {
              final isPct = c['discountType'] == 'PERCENTAGE';
              final active = c['isActive'] != false;
              return ListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                title: Text(
                  '${c['code']} • ${isPct ? '${c['discountValue']}% OFF' : '₹${c['discountValue']} OFF'}',
                  style: textTheme.titleSmall,
                ),
                subtitle: Text(
                  'Min order: ₹${c['minOrderAmount'] ?? '0.00'}'
                  '${c['maxDiscountAmount'] != null ? ' • Max: ₹${c['maxDiscountAmount']}' : ''}',
                ),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Switch(
                      value: active,
                      onChanged: (val) async {
                        await _api.put<Map<String, dynamic>>(
                          '/vendor/coupons/${c['id']}',
                          data: {'isActive': val},
                        );
                        await _loadBillingAndCoupons();
                      },
                    ),
                    IconButton(
                      icon: const Icon(Icons.edit_outlined, size: 20),
                      tooltip: 'Edit Coupon',
                      onPressed: () => _showCouponDialog(coupon: c),
                    ),
                    IconButton(
                      icon: Icon(
                        Icons.delete_outline,
                        size: 20,
                        color: Theme.of(context).colorScheme.error,
                      ),
                      tooltip: 'Delete Coupon',
                      onPressed: () => _deleteCoupon(c),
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
