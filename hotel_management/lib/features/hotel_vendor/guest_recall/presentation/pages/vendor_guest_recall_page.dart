import 'package:flutter/material.dart';
import 'package:hotel_management/app/di/injection_container.dart';
import 'package:hotel_management/core/errors/exceptions.dart';
import 'package:hotel_management/core/network/api_client.dart';
import 'package:hotel_management/core/network/api_endpoints.dart';
import 'package:hotel_management/core/theme/app_colors.dart';
import 'package:hotel_management/core/theme/app_spacing.dart';
import 'package:hotel_management/core/utils/external_launcher.dart';
import 'package:hotel_management/core/widgets/app_card.dart';
import 'package:hotel_management/core/widgets/app_loading_indicator.dart';
import 'package:hotel_management/core/widgets/app_state_view.dart';
import 'package:hotel_management/core/widgets/app_status_badge.dart';

/// Guest Recall & VIP Directory — lets vendors message guests who haven't
/// visited in 30+ days via 1-tap WhatsApp with a welcome-back offer.
class VendorGuestRecallPage extends StatefulWidget {
  const VendorGuestRecallPage({super.key});

  @override
  State<VendorGuestRecallPage> createState() => _VendorGuestRecallPageState();
}

class _VendorGuestRecallPageState extends State<VendorGuestRecallPage> {
  final ApiClient _api = sl<ApiClient>();
  bool _loading = true;
  String? _error;
  Map<String, dynamic> _summary = const {};
  List<Map<String, dynamic>> _guests = [];
  String _segment = 'MISSING';
  String _hotelName = 'our hotel';

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final results = await Future.wait([
        _api.get<Map<String, dynamic>>(
          ApiEndpoints.vendorGuestRecall,
          queryParameters: {'days': 30},
        ),
        _api.get<Map<String, dynamic>>(ApiEndpoints.vendorProfile),
      ]);
      final data = results[0].data?['data'] as Map<String, dynamic>? ?? const {};
      final profile =
          results[1].data?['data'] as Map<String, dynamic>? ?? const {};
      if (!mounted) return;
      setState(() {
        _summary = data['summary'] as Map<String, dynamic>? ?? const {};
        _guests = (data['guests'] as List<dynamic>? ?? [])
            .whereType<Map<String, dynamic>>()
            .toList();
        final hn = profile['name']?.toString().trim();
        if (hn != null && hn.isNotEmpty) _hotelName = hn;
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

  Future<void> _sendRecallWhatsApp(Map<String, dynamic> guest) async {
    final name = guest['customerName']?.toString() ?? 'Guest';
    final phone = guest['customerPhone']?.toString() ?? '';
    final digits = phone.replaceAll(RegExp(r'\D'), '');
    final phoneWithCode = digits.length == 10 ? '91$digits' : digits;
    final msg =
        'Namaste $name ji! 🙏 We miss seeing you at $_hotelName. Visit us this week & show this message for a special welcome-back treat! 🍽️✨';
    final waUrl =
        'https://wa.me/$phoneWithCode?text=${Uri.encodeComponent(msg)}';
    await launchExternalContact(context, uriString: waUrl, displayValue: msg);
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const AppLoadingIndicator(message: 'Loading Guest Directory...');
    }
    if (_error != null) {
      return AppErrorState(
        title: 'Unable to load guest directory',
        message: _error!,
        onRetry: _loadData,
      );
    }

    final filtered = switch (_segment) {
      'MISSING' => _guests.where((g) => g['isMissing'] == true).toList(),
      'VIP' => _guests.where((g) => g['isVip'] == true).toList(),
      _ => _guests,
    };

    return Padding(
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            spacing: 10,
            runSpacing: 10,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                'Guest Recall & VIP Directory',
                style: Theme.of(context).textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w900,
                ),
              ),
              ChoiceChip(
                label: Text('Missing 30+ Days (${_summary['missingCount'] ?? 0})'),
                selected: _segment == 'MISSING',
                onSelected: (_) => setState(() => _segment = 'MISSING'),
              ),
              ChoiceChip(
                label: Text('VIP Guests (${_summary['vipCount'] ?? 0})'),
                selected: _segment == 'VIP',
                onSelected: (_) => setState(() => _segment = 'VIP'),
              ),
              ChoiceChip(
                label: Text('All Guests (${_summary['totalGuests'] ?? 0})'),
                selected: _segment == 'ALL',
                onSelected: (_) => setState(() => _segment = 'ALL'),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          Expanded(
            child: filtered.isEmpty
                ? const AppEmptyState(
                    icon: Icons.people_outline_rounded,
                    title: 'No guests in this segment yet',
                    message:
                        'As guests order with their mobile number, VIP & 30-day recall lists appear here automatically.',
                  )
                : ListView.separated(
                    itemCount: filtered.length,
                    separatorBuilder: (_, _) =>
                        const SizedBox(height: AppSpacing.xs),
                    itemBuilder: (_, idx) {
                      final g = filtered[idx];
                      final days = g['daysSinceLastVisit'] ?? 0;
                      return AppCard(
                        child: ListTile(
                          contentPadding: EdgeInsets.zero,
                          leading: CircleAvatar(
                            backgroundColor: g['isVip'] == true
                                ? const Color(0xFFFEF3C7)
                                : AppColors.primaryContainer,
                            child: Text(
                              (g['customerName']?.toString() ?? 'G')[0]
                                  .toUpperCase(),
                              style: const TextStyle(
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                          ),
                          title: Row(
                            children: [
                              Expanded(
                                child: Text(
                                  '${g['customerName']} • ${g['customerPhone']}',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                              if (g['isVip'] == true)
                                const AppStatusBadge(
                                  label: 'VIP',
                                  tone: AppStatusTone.warning,
                                ),
                            ],
                          ),
                          subtitle: Text(
                            'Visits: ${g['visitCount']} • Total Spent: ₹${g['totalSpent']} • Last visit: $days days ago',
                          ),
                          trailing: FilledButton.icon(
                            style: FilledButton.styleFrom(
                              backgroundColor: const Color(0xFF16A34A),
                            ),
                            onPressed: () => _sendRecallWhatsApp(g),
                            icon: const Icon(Icons.chat_rounded, size: 16),
                            label: const Text('WhatsApp'),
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
