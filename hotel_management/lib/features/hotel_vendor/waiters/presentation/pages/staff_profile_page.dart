import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:hotel_management/app/di/injection_container.dart';
import 'package:hotel_management/core/constants/app_constants.dart';
import 'package:hotel_management/core/errors/exceptions.dart';
import 'package:hotel_management/core/network/api_client.dart';
import 'package:hotel_management/core/theme/app_colors.dart';
import 'package:hotel_management/core/theme/app_spacing.dart';
import 'package:hotel_management/core/utils/media_url.dart';
import 'package:hotel_management/core/widgets/app_card.dart';
import 'package:hotel_management/core/widgets/app_loading_indicator.dart';
import 'package:hotel_management/core/widgets/app_state_view.dart';
import 'package:hotel_management/core/widgets/app_status_badge.dart';
import 'package:hotel_management/features/authentication/domain/entities/auth_user.dart';

/// Dedicated profile screen for Waiters and Kitchen Staff showing their photo,
/// hotel details, assigned tables, today's order metrics, and photo upload.
class StaffProfilePage extends StatefulWidget {
  const StaffProfilePage({required this.user, super.key});

  final AuthUser user;

  @override
  State<StaffProfilePage> createState() => _StaffProfilePageState();
}

class _StaffProfilePageState extends State<StaffProfilePage> {
  final ApiClient _api = sl<ApiClient>();
  final ImagePicker _picker = ImagePicker();

  bool _loading = true;
  bool _uploading = false;
  bool _togglingOnline = false;
  String? _error;
  Map<String, dynamic> _data = const {};

  @override
  void initState() {
    super.initState();
    _loadProfile();
  }

  Future<void> _loadProfile() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final res = await _api.get<Map<String, dynamic>>('/vendor/staff/me');
      if (!mounted) return;
      setState(() {
        _data = res.data?['data'] as Map<String, dynamic>? ?? const {};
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

  Future<void> _changeWaiterPhoto() async {
    try {
      final picked = await _picker.pickImage(
        source: ImageSource.gallery,
        imageQuality: 85,
      );
      if (picked == null) return;
      setState(() => _uploading = true);
      final bytes = await picked.readAsBytes();
      final lower = picked.name.toLowerCase();
      final mime = lower.endsWith('.png')
          ? 'image/png'
          : lower.endsWith('.webp')
          ? 'image/webp'
          : 'image/jpeg';
      final uploadRes = await _api.post<Map<String, dynamic>>(
        '/vendor/uploads/image',
        data: {
          'fileName': picked.name,
          'mimeType': mime,
          'dataBase64': base64Encode(bytes),
        },
      );
      final url = uploadRes.data?['data']?['url']?.toString();
      if (url != null && url.isNotEmpty) {
        await _api.patch<Map<String, dynamic>>(
          '/vendor/staff/me',
          data: {'photoUrl': url},
        );
        await _loadProfile();
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Profile photo updated!'),
            backgroundColor: AppColors.success,
          ),
        );
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(formatErrorMessage(e))));
    } finally {
      if (mounted) setState(() => _uploading = false);
    }
  }

  Future<void> _toggleOnline(bool nextOnline) async {
    if (_togglingOnline) return;
    setState(() => _togglingOnline = true);
    try {
      await _api.patch<Map<String, dynamic>>(
        '/vendor/staff/me',
        data: {'isOnline': nextOnline},
      );
      await _loadProfile();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor:
              nextOnline ? AppColors.success : const Color(0xFFB45309),
          content: Text(
            nextOnline
                ? 'Duty Status: ONLINE (Receiving orders)'
                : 'Duty Status: OFFLINE (No orders will be assigned)',
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(formatErrorMessage(e))));
    } finally {
      if (mounted) setState(() => _togglingOnline = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const AppLoadingIndicator(message: 'Loading staff profile...');
    }
    if (_error != null) {
      return AppErrorState(message: _error!, onRetry: _loadProfile);
    }

    final textTheme = Theme.of(context).textTheme;
    final userMap = _data['user'] as Map<String, dynamic>? ?? const {};
    final hotelMap = _data['hotel'] as Map<String, dynamic>? ?? const {};
    final waiterMap = _data['waiterProfile'] as Map<String, dynamic>?;
    final kitchenMap = _data['kitchenProfile'] as Map<String, dynamic>?;
    final statsMap = _data['stats'] as Map<String, dynamic>? ?? const {};

    final displayName =
        waiterMap?['name']?.toString() ??
        kitchenMap?['name']?.toString() ??
        userMap['fullName']?.toString() ??
        widget.user.fullName;
    final phone =
        waiterMap?['phone']?.toString() ??
        kitchenMap?['phone']?.toString() ??
        userMap['phone']?.toString() ??
        widget.user.phone ??
        '-';
    final email = userMap['email']?.toString() ?? widget.user.email;
    final photoRaw = waiterMap?['photoUrl']?.toString() ?? '';
    final photoUrl = resolveMediaUrl(photoRaw);
    final hotelName =
        hotelMap['name']?.toString() ??
        widget.user.hotelName ??
        AppConstants.appName;
    final hotelAddress = [
      if (hotelMap['address']?.toString().trim().isNotEmpty == true)
        hotelMap['address'].toString().trim(),
      if (hotelMap['city']?.toString().trim().isNotEmpty == true)
        hotelMap['city'].toString().trim(),
    ].join(', ');

    final assignedTables =
        (waiterMap?['assignedTables'] as List<dynamic>? ?? const [])
            .whereType<Map<String, dynamic>>()
            .toList();

    return RefreshIndicator(
      onRefresh: _loadProfile,
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: AppSpacing.pagePaddingMobile,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 760),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Profile Hero Gradient Card
                Container(
                  padding: const EdgeInsets.all(AppSpacing.lg),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [
                        Color(0xFF0F172A),
                        Color(0xFF1E3A8A),
                        Color(0xFF2447FF),
                      ],
                    ),
                    borderRadius: BorderRadius.circular(22),
                    boxShadow: const [
                      BoxShadow(
                        color: Color(0x331E3A8A),
                        blurRadius: 20,
                        offset: Offset(0, 8),
                      ),
                    ],
                  ),
                  child: Column(
                    children: [
                      Stack(
                        alignment: Alignment.bottomRight,
                        children: [
                          Container(
                            width: 96,
                            height: 96,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: Colors.white,
                              border: Border.all(
                                color: Colors.white,
                                width: 3,
                              ),
                            ),
                            clipBehavior: Clip.antiAlias,
                            child: photoUrl.isNotEmpty
                                ? Image.network(
                                    photoUrl,
                                    fit: BoxFit.cover,
                                    errorBuilder: (_, _, _) => Center(
                                      child: Text(
                                        displayName.isNotEmpty
                                            ? displayName[0].toUpperCase()
                                            : 'S',
                                        style: const TextStyle(
                                          fontSize: 34,
                                          fontWeight: FontWeight.w900,
                                          color: AppColors.primary,
                                        ),
                                      ),
                                    ),
                                  )
                                : Center(
                                    child: Text(
                                      displayName.isNotEmpty
                                          ? displayName[0].toUpperCase()
                                          : 'S',
                                      style: const TextStyle(
                                        fontSize: 34,
                                        fontWeight: FontWeight.w900,
                                        color: AppColors.primary,
                                      ),
                                    ),
                                  ),
                          ),
                          if (waiterMap != null)
                            InkWell(
                              onTap: _uploading ? null : _changeWaiterPhoto,
                              child: Container(
                                padding: const EdgeInsets.all(7),
                                decoration: const BoxDecoration(
                                  color: Colors.white,
                                  shape: BoxShape.circle,
                                ),
                                child: _uploading
                                    ? const SizedBox(
                                        width: 16,
                                        height: 16,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                        ),
                                      )
                                    : const Icon(
                                        Icons.camera_alt_rounded,
                                        size: 17,
                                        color: AppColors.primary,
                                      ),
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Text(
                        displayName,
                        style: textTheme.headlineSmall?.copyWith(
                          color: Colors.white,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 6),
                      AppStatusBadge(
                        label: kitchenMap != null
                            ? '${kitchenMap['roleLabel'] ?? 'Kitchen Staff'} (Restricted Access)'
                            : '${widget.user.role.label} (Restricted Access)',
                        tone: AppStatusTone.info,
                      ),
                      const SizedBox(height: 8),
                      Text(
                        '$hotelName • $phone',
                        style: const TextStyle(
                          color: Colors.white70,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.md),

                if (waiterMap != null) ...[
                  AppCard(
                    child: SwitchListTile.adaptive(
                      contentPadding: EdgeInsets.zero,
                      secondary: Icon(
                        waiterMap['isOnline'] != false
                            ? Icons.wifi_tethering_rounded
                            : Icons.portable_wifi_off_rounded,
                        color: waiterMap['isOnline'] != false
                            ? AppColors.success
                            : AppColors.warning,
                      ),
                      title: Text(
                        waiterMap['isOnline'] != false
                            ? 'Duty Status: ONLINE'
                            : 'Duty Status: OFFLINE',
                        style: const TextStyle(fontWeight: FontWeight.w800),
                      ),
                      subtitle: Text(
                        waiterMap['isOnline'] != false
                            ? 'You can receive assigned table orders.'
                            : 'You will not receive new order assignments while offline.',
                      ),
                      value: waiterMap['isOnline'] != false,
                      onChanged: _togglingOnline ? null : _toggleOnline,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  Row(
                    children: [
                      Expanded(
                        child: AppCard(
                          gradient: const LinearGradient(
                            colors: [Color(0xFFFFFFFF), Color(0xFFE0ECFF)],
                          ),
                          child: Column(
                            children: [
                              Text(
                                '${statsMap['todayOrders'] ?? 0}',
                                style: textTheme.headlineSmall?.copyWith(
                                  color: AppColors.primary,
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                              const SizedBox(height: 4),
                              const Text(
                                'Today Orders',
                                style: TextStyle(fontWeight: FontWeight.w700),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      Expanded(
                        child: AppCard(
                          gradient: const LinearGradient(
                            colors: [Color(0xFFFFFFFF), Color(0xFFDCFCE7)],
                          ),
                          child: Column(
                            children: [
                              Text(
                                '${statsMap['todayCompletedOrders'] ?? 0}',
                                style: textTheme.headlineSmall?.copyWith(
                                  color: AppColors.success,
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                              const SizedBox(height: 4),
                              const Text(
                                'Completed Today',
                                style: TextStyle(fontWeight: FontWeight.w700),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      Expanded(
                        child: AppCard(
                          gradient: const LinearGradient(
                            colors: [Color(0xFFFFFFFF), Color(0xFFF3E8FF)],
                          ),
                          child: Column(
                            children: [
                              Text(
                                '${statsMap['completedOrders'] ?? statsMap['totalOrders'] ?? 0}',
                                style: textTheme.headlineSmall?.copyWith(
                                  color: const Color(0xFF7C3AED),
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                              const SizedBox(height: 4),
                              const Text(
                                'All Completed',
                                style: TextStyle(fontWeight: FontWeight.w700),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.md),
                ],

                AppCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Staff Identity & Hotel Info',
                        style: textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 10),
                      _ProfileInfoRow('Name', displayName),
                      _ProfileInfoRow('Mobile', phone),
                      _ProfileInfoRow('Login Email', email),
                      _ProfileInfoRow('Hotel', hotelName),
                      if (hotelAddress.isNotEmpty)
                        _ProfileInfoRow('Address', hotelAddress),
                      if (assignedTables.isNotEmpty) ...[
                        const SizedBox(height: 8),
                        const Text(
                          'Default Assigned Tables:',
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            color: AppColors.textSecondary,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: assignedTables
                              .map(
                                (t) => Chip(
                                  avatar: const Icon(
                                    Icons.table_restaurant_rounded,
                                    size: 16,
                                    color: AppColors.primary,
                                  ),
                                  label: Text(
                                    'Table ${t['tableNumber']} (${t['capacity']} seats)',
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                              )
                              .toList(),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ProfileInfoRow extends StatelessWidget {
  const _ProfileInfoRow(this.label, this.value);

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          SizedBox(
            width: 110,
            child: Text(
              label,
              style: const TextStyle(
                color: AppColors.textSecondary,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
  }
}
