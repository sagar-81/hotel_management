import 'package:flutter/material.dart';
import 'package:hotel_management/app/di/injection_container.dart';
import 'package:hotel_management/core/errors/exceptions.dart';
import 'package:hotel_management/core/network/api_client.dart';
import 'package:hotel_management/core/network/api_endpoints.dart';
import 'package:hotel_management/core/services/location_service.dart';
import 'package:hotel_management/core/theme/app_colors.dart';
import 'package:hotel_management/core/theme/app_spacing.dart';
import 'package:hotel_management/core/utils/input_validators.dart';
import 'package:hotel_management/core/widgets/animated_logout_button.dart';
import 'package:hotel_management/core/widgets/app_button.dart';
import 'package:hotel_management/core/widgets/app_card.dart';
import 'package:hotel_management/core/widgets/app_dialog.dart';
import 'package:hotel_management/core/widgets/app_status_badge.dart';
import 'package:hotel_management/core/widgets/app_svg_icon.dart';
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
  final _cityCtrl = TextEditingController();
  final _stateCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  final _googleReviewCtrl = TextEditingController();
  final _latCtrl = TextEditingController();
  final _lngCtrl = TextEditingController();
  final _radiusCtrl = TextEditingController(text: '200');
  bool _requireCustomerLocation = false;
  bool _detectingLocation = false;
  bool _savingLocation = false;
  List<String> _logoImages = [];
  List<String> _bannerImages = [];
  List<String> _hotelImages = [];
  bool _savingBilling = false;
  bool _savingHotelDetails = false;
  bool _savingTimings = false;
  bool _hoursEnabled = false;
  TimeOfDay _openTime = const TimeOfDay(hour: 9, minute: 0);
  TimeOfDay _closeTime = const TimeOfDay(hour: 21, minute: 0);
  int _closingAlertMinutes = 30;
  int _lastOrderCutoffMinutes = 15;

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
    _cityCtrl.dispose();
    _stateCtrl.dispose();
    _phoneCtrl.dispose();
    _emailCtrl.dispose();
    _googleReviewCtrl.dispose();
    _latCtrl.dispose();
    _lngCtrl.dispose();
    _radiusCtrl.dispose();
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
    final code = coupon['code']?.toString() ?? 'this coupon';
    final confirmed = await AppDialog.showConfirmation(
      context,
      title: 'Delete Coupon?',
      message: 'Delete coupon "$code"? Customers will no longer be able to apply it.',
      confirmLabel: 'Delete',
      isDestructive: true,
    );
    if (!confirmed || !mounted) return;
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
    final phone = _phoneCtrl.text.trim();
    if (phone.isNotEmpty && !AppInputValidators.isValidPhone10(phone)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Contact phone must be a valid 10-digit mobile number.'),
        ),
      );
      return;
    }
    final email = _emailCtrl.text.trim();
    if (email.isNotEmpty && !AppInputValidators.isValidEmail(email)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please enter a valid Contact Email.')),
      );
      return;
    }
    setState(() => _savingHotelDetails = true);
    try {
      await _api.put<Map<String, dynamic>>(
        ApiEndpoints.vendorProfile,
        data: {
          'address': _addressCtrl.text.trim(),
          'city': _cityCtrl.text.trim().isEmpty ? null : _cityCtrl.text.trim(),
          'state':
              _stateCtrl.text.trim().isEmpty ? null : _stateCtrl.text.trim(),
          'phone': phone.isEmpty ? null : phone,
          'email': email.isEmpty ? null : email,
          'googleReviewUrl': _googleReviewCtrl.text.trim().isEmpty
              ? null
              : _googleReviewCtrl.text.trim(),
          'logoUrl': _logoImages.isNotEmpty ? _logoImages.first : null,
          'coverImageUrl':
              _bannerImages.isNotEmpty ? _bannerImages.first : null,
          'images': _hotelImages,
        },
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Hotel branding, banner, gallery & address updated!'),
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
            'Hotel Branding, Banner & Address',
            style: textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 4),
          Text(
            'Set your Hotel Logo, Banner Cover, up to 5 Gallery Photos, and contact details shown to customers.',
            style: textTheme.bodySmall,
          ),
          const SizedBox(height: AppSpacing.md),
          MultiImagePickerSection(
            images: _logoImages,
            maxImages: 1,
            uploadEndpoint: '/vendor/uploads/image',
            title: 'Hotel Logo',
            addButtonLabel: 'Upload Logo',
            previewWidth: 72,
            previewHeight: 72,
            onChanged: (next) => setState(() => _logoImages = next),
          ),
          const SizedBox(height: AppSpacing.md),
          MultiImagePickerSection(
            images: _bannerImages,
            maxImages: 1,
            uploadEndpoint: '/vendor/uploads/image',
            title: 'Hotel Banner (Cover Photo)',
            addButtonLabel: 'Upload Banner',
            previewWidth: 164,
            previewHeight: 76,
            onChanged: (next) => setState(() => _bannerImages = next),
          ),
          const SizedBox(height: AppSpacing.md),
          MultiImagePickerSection(
            images: _hotelImages,
            uploadEndpoint: '/vendor/uploads/image',
            title: 'Hotel Gallery Photos (up to 5)',
            onChanged: (next) => setState(() => _hotelImages = next),
          ),
          const SizedBox(height: AppSpacing.md),
          AppTextField(
            controller: _addressCtrl,
            label: 'Full Hotel Address',
            prefixIcon: Icons.location_on_outlined,
            maxLines: 2,
          ),
          const SizedBox(height: AppSpacing.sm),
          Row(
            children: [
              Expanded(
                child: AppTextField(
                  controller: _cityCtrl,
                  label: 'City',
                  prefixIcon: Icons.location_city_outlined,
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: AppTextField(
                  controller: _stateCtrl,
                  label: 'State',
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          Row(
            children: [
              Expanded(
                child: AppTextField(
                  controller: _phoneCtrl,
                  label: 'Hotel Phone (10 digits)',
                  prefixIcon: Icons.phone_outlined,
                  keyboardType: TextInputType.phone,
                  inputFormatters: AppInputValidators.phoneFormatters,
                  maxLength: 10,
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: AppTextField(
                  controller: _emailCtrl,
                  label: 'Hotel Contact Email',
                  prefixIcon: Icons.email_outlined,
                  keyboardType: TextInputType.emailAddress,
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          AppTextField(
            controller: _googleReviewCtrl,
            label: 'Google Maps Review Link (for 5★ Review Booster)',
            hintText: 'https://g.page/r/your-hotel-id/review',
            prefixIcon: Icons.star_rate_rounded,
            keyboardType: TextInputType.url,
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

  String _formatTodApi(TimeOfDay t) =>
      '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';

  String _formatTodDisplay(TimeOfDay t) {
    final h12 = t.hour % 12 == 0 ? 12 : t.hour % 12;
    final period = t.hour >= 12 ? 'PM' : 'AM';
    return '$h12:${t.minute.toString().padLeft(2, '0')} $period';
  }

  TimeOfDay _subtractMinutes(TimeOfDay t, int mins) {
    final total = ((t.hour * 60 + t.minute - mins) % 1440 + 1440) % 1440;
    return TimeOfDay(hour: total ~/ 60, minute: total % 60);
  }

  Future<void> _saveHotelTimings() async {
    setState(() => _savingTimings = true);
    try {
      await _api.put<Map<String, dynamic>>(
        ApiEndpoints.vendorProfile,
        data: {
          'openTime': _hoursEnabled ? _formatTodApi(_openTime) : null,
          'closeTime': _hoursEnabled ? _formatTodApi(_closeTime) : null,
          'closingAlertMinutes': _closingAlertMinutes,
          'lastOrderCutoffMinutes': _lastOrderCutoffMinutes,
        },
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Hotel open/close timings & closing alert saved!'),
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
      if (mounted) setState(() => _savingTimings = false);
    }
  }

  Widget _buildHotelTimingsCard(TextTheme textTheme) {
    final alertStart = _subtractMinutes(_closeTime, _closingAlertMinutes);
    final cutoffStart = _subtractMinutes(_closeTime, _lastOrderCutoffMinutes);

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Icon(Icons.access_time_rounded, color: AppColors.primary),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Open / Close Timings & Closing Alert',
                  style: textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            'Set hotel hours, warning alert before closing (default 30 min), and optional last-order cutoff popup.',
            style: textTheme.bodySmall,
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Enforce Hotel Open / Close Hours'),
            subtitle: Text(
              _hoursEnabled
                  ? 'Customers see closing warnings and "Hotel Closed" popup outside hours'
                  : '24/7 Open — no automatic closing popup',
            ),
            value: _hoursEnabled,
            onChanged: (v) => setState(() => _hoursEnabled = v),
          ),
          if (_hoursEnabled) ...[
            const SizedBox(height: AppSpacing.xs),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    icon: const Icon(Icons.wb_sunny_outlined, size: 18),
                    label: Text('Open: ${_formatTodDisplay(_openTime)}'),
                    onPressed: () async {
                      final picked = await showTimePicker(
                        context: context,
                        initialTime: _openTime,
                      );
                      if (picked != null) {
                        setState(() => _openTime = picked);
                      }
                    },
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: OutlinedButton.icon(
                    icon: const Icon(Icons.nightlight_outlined, size: 18),
                    label: Text('Close: ${_formatTodDisplay(_closeTime)}'),
                    onPressed: () async {
                      final picked = await showTimePicker(
                        context: context,
                        initialTime: _closeTime,
                      );
                      if (picked != null) {
                        setState(() => _closeTime = picked);
                      }
                    },
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
            Text(
              'Closing Warning Alert (before close)',
              style: textTheme.labelMedium?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                for (final mins in [0, 15, 30, 45, 60])
                  ChoiceChip(
                    label: Text(mins == 0 ? 'Off' : '$mins min before'),
                    selected: _closingAlertMinutes == mins,
                    onSelected: (_) =>
                        setState(() => _closingAlertMinutes = mins),
                  ),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
            Text(
              'Show "Hotel Closed" & Stop Orders (before close)',
              style: textTheme.labelMedium?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                for (final mins in [0, 10, 15, 30])
                  ChoiceChip(
                    label: Text(mins == 0 ? 'At Close Time' : '$mins min before'),
                    selected: _lastOrderCutoffMinutes == mins,
                    onSelected: (_) =>
                        setState(() => _lastOrderCutoffMinutes = mins),
                  ),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: const Color(0xFFEFF6FF),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: const Color(0xFFBFDBFE)),
              ),
              child: Text(
                'Schedule Preview: Open ${_formatTodDisplay(_openTime)} – ${_formatTodDisplay(_closeTime)}'
                '${_closingAlertMinutes > 0 ? ' • Warning alert from ${_formatTodDisplay(alertStart)}' : ''}'
                '${_lastOrderCutoffMinutes > 0 ? ' • "Hotel Closed" popup from ${_formatTodDisplay(cutoffStart)}' : ''}.',
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: Color(0xFF1E3A8A),
                ),
              ),
            ),
          ],
          const SizedBox(height: AppSpacing.md),
          AppButton(
            label: _savingTimings ? 'Saving...' : 'Save Timings & Alerts',
            icon: Icons.schedule_rounded,
            onPressed: _savingTimings ? null : _saveHotelTimings,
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
      final logo = data['logoUrl']?.toString().trim() ?? '';
      final banner = data['coverImageUrl']?.toString().trim() ?? '';
      final openStr = data['openTime']?.toString().trim() ?? '';
      final closeStr = data['closeTime']?.toString().trim() ?? '';
      TimeOfDay? parseTod(String s) {
        final m = RegExp(r'^([01]?\d|2[0-3]):([0-5]\d)$').firstMatch(s);
        if (m == null) return null;
        return TimeOfDay(
          hour: int.parse(m.group(1)!),
          minute: int.parse(m.group(2)!),
        );
      }
      final parsedOpen = parseTod(openStr);
      final parsedClose = parseTod(closeStr);
      if (mounted) {
        setState(() {
          _subscriptionSummary =
              data['subscriptionSummary'] as Map<String, dynamic>?;
          _availablePlans = (data['availablePlans'] as List<dynamic>? ?? const [])
              .cast<Map<String, dynamic>>();
          _platformContact = contactData;
          _addressCtrl.text = data['address']?.toString() ?? '';
          _cityCtrl.text = data['city']?.toString() ?? '';
          _stateCtrl.text = data['state']?.toString() ?? '';
          _phoneCtrl.text =
              (data['phone'] ?? data['ownerMobile'] ?? '').toString();
          _emailCtrl.text =
              (data['email'] ?? data['ownerEmail'] ?? '').toString();
          _googleReviewCtrl.text =
              (data['googleReviewUrl'] ?? '').toString();
          _logoImages = logo.isNotEmpty ? [logo] : [];
          _bannerImages = banner.isNotEmpty ? [banner] : [];
          _hotelImages = imgs;
          _hoursEnabled = parsedOpen != null && parsedClose != null;
          if (parsedOpen != null) _openTime = parsedOpen;
          if (parsedClose != null) _closeTime = parsedClose;
          _closingAlertMinutes =
              (data['closingAlertMinutes'] as num?)?.toInt() ?? 30;
          _lastOrderCutoffMinutes =
              (data['lastOrderCutoffMinutes'] as num?)?.toInt() ?? 0;
          _latCtrl.text = data['latitude']?.toString() ?? '';
          _lngCtrl.text = data['longitude']?.toString() ?? '';
          _radiusCtrl.text =
              ((data['orderRadiusMeters'] as num?)?.toInt() ?? 200).toString();
          _requireCustomerLocation = data['requireCustomerLocation'] == true;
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
              _buildHotelTimingsCard(textTheme),
              const SizedBox(height: AppSpacing.md),
              _buildSubscriptionCard(textTheme),
              const SizedBox(height: AppSpacing.md),
              _buildLocationGeofenceCard(textTheme),
              const SizedBox(height: AppSpacing.md),
              _buildBillingSettingsCard(textTheme),
              const SizedBox(height: AppSpacing.md),
              _buildCouponsCard(textTheme),
              const SizedBox(height: AppSpacing.md),
              const KitchenStaffSection(),
              const SizedBox(height: AppSpacing.lg),
              AppButton(
                label: 'Sign Out',
                svgAsset: AppSvgAssets.logout,
                variant: AppButtonVariant.destructive,
                onPressed: () => showLogoutConfirmationDialog(
                  context,
                  portalLabel: widget.user.hotelName ?? 'Hotel Vendor',
                  userName: widget.user.fullName,
                  onLogout: widget.onLogout,
                ),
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

  Future<void> _detectLiveLocation() async {
    setState(() => _detectingLocation = true);
    try {
      final pos = await LocationService.getCurrentPosition();
      if (!mounted) return;
      setState(() {
        _latCtrl.text = pos.latitude.toStringAsFixed(6);
        _lngCtrl.text = pos.longitude.toStringAsFixed(6);
      });
      final acc = pos.accuracyMeters != null
          ? ' (±${pos.accuracyMeters!.round()}m accuracy)'
          : '';
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Live location detected: ${_latCtrl.text}, ${_lngCtrl.text}$acc',
          ),
        ),
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(formatErrorMessage(e))),
        );
      }
    } finally {
      if (mounted) setState(() => _detectingLocation = false);
    }
  }

  Future<void> _saveLocationSettings() async {
    final latText = _latCtrl.text.trim();
    final lngText = _lngCtrl.text.trim();
    final lat = latText.isEmpty ? null : double.tryParse(latText);
    final lng = lngText.isEmpty ? null : double.tryParse(lngText);
    final radius = int.tryParse(_radiusCtrl.text.trim()) ?? 200;

    if ((latText.isNotEmpty && (lat == null || lat < -90 || lat > 90)) ||
        (lngText.isNotEmpty && (lng == null || lng < -180 || lng > 180))) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Enter valid Latitude and Longitude.')),
      );
      return;
    }
    if (radius < 20 || radius > 50000) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Order radius must be between 20m and 50,000m.'),
        ),
      );
      return;
    }
    if (_requireCustomerLocation && (lat == null || lng == null)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Detect or enter your Hotel Location first before requiring customer location.',
          ),
        ),
      );
      return;
    }

    setState(() => _savingLocation = true);
    try {
      await _api.put<Map<String, dynamic>>(
        ApiEndpoints.vendorProfile,
        data: {
          'latitude': lat,
          'longitude': lng,
          'orderRadiusMeters': radius,
          'requireCustomerLocation': _requireCustomerLocation,
        },
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Hotel live location & order radius saved.'),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(formatErrorMessage(e))),
        );
      }
    } finally {
      if (mounted) setState(() => _savingLocation = false);
    }
  }

  Widget _buildLocationGeofenceCard(TextTheme textTheme) {
    final currentRadius = int.tryParse(_radiusCtrl.text.trim()) ?? 200;
    final hasCoords =
        _latCtrl.text.trim().isNotEmpty && _lngCtrl.text.trim().isNotEmpty;

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.my_location_rounded,
                color: AppColors.primary,
                size: 20,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Live Hotel Location & Order Radius',
                  style: textTheme.titleMedium,
                ),
              ),
              if (hasCoords)
                const AppStatusBadge(
                  label: 'Pinned',
                  tone: AppStatusTone.success,
                ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            'Detect your hotel\'s exact GPS location and set how far away customers can place orders.',
            style: textTheme.bodySmall,
          ),
          const SizedBox(height: AppSpacing.sm),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              ElevatedButton.icon(
                onPressed: _detectingLocation ? null : _detectLiveLocation,
                icon: _detectingLocation
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Icon(Icons.gps_fixed_rounded, size: 18),
                label: Text(
                  _detectingLocation
                      ? 'Detecting GPS...'
                      : 'Detect Exact Live Location',
                ),
              ),
              if (hasCoords)
                OutlinedButton.icon(
                  onPressed: () {
                    final lat = _latCtrl.text.trim();
                    final lng = _lngCtrl.text.trim();
                    launchExternalContact(
                      context,
                      uriString: 'https://maps.google.com/?q=$lat,$lng',
                      displayValue: '$lat, $lng',
                    );
                  },
                  icon: const Icon(Icons.map_outlined, size: 18),
                  label: const Text('View on Google Maps'),
                ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          Row(
            children: [
              Expanded(
                child: AppTextField(
                  controller: _latCtrl,
                  label: 'Latitude',
                  hintText: 'e.g. 18.520430',
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                    signed: true,
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: AppTextField(
                  controller: _lngCtrl,
                  label: 'Longitude',
                  hintText: 'e.g. 73.856744',
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                    signed: true,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          Text(
            'Allowed Order Radius (meters)',
            style: textTheme.labelLarge,
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [50, 100, 200, 500, 1000, 2000].map((m) {
              final selected = currentRadius == m;
              final label = m >= 1000 ? '${m ~/ 1000} km' : '${m}m';
              return ChoiceChip(
                label: Text(label),
                selected: selected,
                onSelected: (_) {
                  setState(() => _radiusCtrl.text = '$m');
                },
              );
            }).toList(),
          ),
          const SizedBox(height: AppSpacing.sm),
          AppTextField(
            controller: _radiusCtrl,
            label: 'Custom Order Radius (20m – 50,000m)',
            hintText: 'e.g. 200',
            keyboardType: TextInputType.number,
          ),
          const SizedBox(height: AppSpacing.sm),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Require Customer Location for Orders'),
            subtitle: const Text(
              'ON: Customer browser asks GPS permission and blocks orders outside your radius. '
              'OFF: No GPS popup for guests (recommended if indoor GPS is weak).',
            ),
            value: _requireCustomerLocation,
            onChanged: (v) => setState(() => _requireCustomerLocation = v),
          ),
          const SizedBox(height: AppSpacing.xs),
          AppButton(
            label: _savingLocation ? 'Saving...' : 'Save Location & Radius',
            icon: Icons.save_outlined,
            fullWidth: false,
            onPressed: _savingLocation ? null : _saveLocationSettings,
          ),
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
                    AppSvgIconButton(
                      assetPath: AppSvgAssets.edit,
                      size: 28,
                      tooltip: 'Edit Coupon',
                      onPressed: () => _showCouponDialog(coupon: c),
                    ),
                    const SizedBox(width: 4),
                    AppSvgIconButton(
                      assetPath: AppSvgAssets.delete,
                      size: 28,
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
