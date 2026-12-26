import 'dart:async';
import 'package:flutter/material.dart';
import 'package:hotel_management/app/di/injection_container.dart';
import 'package:hotel_management/core/errors/exceptions.dart';
import 'package:hotel_management/core/localization/app_localizations.dart';
import 'package:hotel_management/core/network/api_client.dart';
import 'package:hotel_management/core/network/api_endpoints.dart';
import 'package:hotel_management/core/services/kot_print_service.dart';
import 'package:hotel_management/core/services/realtime_socket_service.dart';
import 'package:hotel_management/core/services/royal_bill_service.dart';
import 'package:hotel_management/core/services/voice_alert_service.dart';
import 'package:hotel_management/core/theme/app_colors.dart';
import 'package:hotel_management/core/theme/app_spacing.dart';
import 'package:hotel_management/core/widgets/app_button.dart';
import 'package:hotel_management/core/widgets/app_card.dart';
import 'package:hotel_management/core/widgets/app_dialog.dart';
import 'package:hotel_management/core/widgets/app_loading_indicator.dart';
import 'package:hotel_management/core/widgets/app_state_view.dart';
import 'package:hotel_management/core/widgets/app_status_badge.dart';
import 'package:hotel_management/core/widgets/app_svg_icon.dart';
import 'package:hotel_management/core/widgets/order_date_time_badge.dart';
import 'package:hotel_management/core/widgets/app_text_field.dart';
import 'package:hotel_management/core/utils/external_launcher.dart';
import 'package:hotel_management/core/utils/input_validators.dart';
import 'package:hotel_management/features/hotel_vendor/khata/presentation/pages/vendor_khata_page.dart';
import 'package:hotel_management/features/hotel_vendor/kitchen_staff/data/models/kitchen_staff_member.dart';
import 'package:hotel_management/features/hotel_vendor/kitchen_staff/presentation/widgets/kitchen_staff_section.dart';
import 'package:hotel_management/features/hotel_vendor/waiters/data/models/waiter_member.dart';
import 'package:hotel_management/features/hotel_vendor/waiters/presentation/pages/vendor_waiters_page.dart';
import 'package:hotel_management/shared/enums/user_role.dart';

/// Kitchen & Vendor Orders page with AI Voice announcements, KOT auto-print,
/// live status updates, and Paid/Unpaid visibility.
class VendorOrdersPage extends StatefulWidget {
  const VendorOrdersPage({
    this.userRole = UserRole.hotelVendor,
    this.currentUserId,
    super.key,
  });

  final UserRole userRole;
  final String? currentUserId;

  @override
  State<VendorOrdersPage> createState() => _VendorOrdersPageState();
}

class _VendorOrdersPageState extends State<VendorOrdersPage> {
  bool get _isKitchen => widget.userRole == UserRole.kitchenStaff;
  bool get _isWaiter => widget.userRole == UserRole.waiter;
  bool get _isVendor =>
      widget.userRole == UserRole.hotelVendor ||
      widget.userRole == UserRole.superAdmin;
  final ApiClient _api = sl<ApiClient>();

  bool _isLoading = true;
  String? _error;
  List<Map<String, dynamic>> _orders = [];
  List<WaiterMember> _waiters = [];
  BillHotelProfile? _hotelProfile;
  bool _hasKitchenLogin = false;
  bool _waiterOnline = true;
  bool _togglingWaiterOnline = false;
  String? _statusFilter;
  String _dateFilter = 'all';
  DateTime? _customDate;

  bool _aiVoiceEnabled = true;
  bool _autoPrintKot = true;
  final Set<String> _announcedOrderIds = {};
  StreamSubscription<Map<String, dynamic>>? _orderSub;
  StreamSubscription<Map<String, dynamic>>? _orderStatusSub;
  StreamSubscription<Map<String, dynamic>>? _orderUpdatedSub;
  Timer? _prepTicker;

  @override
  void initState() {
    super.initState();
    _prepTicker = Timer.periodic(const Duration(seconds: 30), (_) {
      if (mounted) setState(() {});
    });
    RealtimeSocketService.connect();
    _orderSub = RealtimeSocketService.orderCreated.listen((event) async {
      final id = event['orderId']?.toString();
      if (id != null && !_announcedOrderIds.contains(id)) {
        _announcedOrderIds.add(id);
        final speech = event['voiceAnnouncement']?.toString() ?? '';
        if (_aiVoiceEnabled && speech.isNotEmpty) {
          await VoiceAlertService.playRingAndAnnounce(
            orderId: id,
            message: speech,
          );
        }
        if (_autoPrintKot && mounted) {
          await _printKot(id, autoPrint: true);
        }
      }
      if (mounted) _loadOrders(initial: false);
    });
    _orderStatusSub =
        RealtimeSocketService.orderStatusUpdated.listen((event) {
      final orderId = event['orderId']?.toString();
      final status = event['status']?.toString().toUpperCase();
      if (orderId == null || status == null || !mounted) return;
      setState(() {
        _orders = _orders.map((o) {
          if (o['id']?.toString() == orderId) {
            return {
              ...o,
              'status': status,
              if (event['updatedAt'] != null) 'updatedAt': event['updatedAt'],
            };
          }
          return o;
        }).toList();
      });
    });
    _orderUpdatedSub = RealtimeSocketService.orderUpdated.listen((event) {
      final orderId = event['orderId']?.toString();
      final updatedOrder = event['order'] as Map<String, dynamic>?;
      if (orderId == null || updatedOrder == null || !mounted) return;
      setState(() {
        _orders = _orders.map((o) {
          if (o['id']?.toString() == orderId) {
            return updatedOrder;
          }
          return o;
        }).toList();
      });
    });
    _loadWaiters();
    _loadHotelProfile();
    if (_isWaiter) _loadWaiterDutyStatus();
    _loadOrders(initial: true);
  }

  Future<void> _loadWaiterDutyStatus() async {
    try {
      final res = await _api.get<Map<String, dynamic>>('/vendor/staff/me');
      final waiterMap =
          res.data?['data']?['waiterProfile'] as Map<String, dynamic>?;
      if (waiterMap != null && mounted) {
        setState(() {
          _waiterOnline = waiterMap['isOnline'] != false;
        });
      }
    } catch (_) {}
  }

  Future<void> _toggleWaiterOnline(bool nextOnline) async {
    if (_togglingWaiterOnline) return;
    setState(() => _togglingWaiterOnline = true);
    try {
      await _api.patch<Map<String, dynamic>>(
        '/vendor/staff/me',
        data: {'isOnline': nextOnline},
      );
      if (!mounted) return;
      setState(() => _waiterOnline = nextOnline);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor:
              nextOnline ? AppColors.success : const Color(0xFFB45309),
          content: Text(
            nextOnline
                ? 'You are now ONLINE — ready for new order assignments.'
                : 'You are now OFFLINE — you will not be assigned new orders.',
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(formatErrorMessage(e))),
      );
    } finally {
      if (mounted) setState(() => _togglingWaiterOnline = false);
    }
  }

  Future<void> _loadHotelProfile() async {
    try {
      final res = await _api.get<Map<String, dynamic>>(
        ApiEndpoints.vendorProfile,
      );
      final data = res.data?['data'] as Map<String, dynamic>?;
      if (data != null && mounted) {
        setState(() {
          _hotelProfile = BillHotelProfile.fromVendorJson(data);
        });
      }
    } catch (_) {}
  }

  Future<void> _loadWaiters() async {
    try {
      final res = await _api.get<Map<String, dynamic>>(
        ApiEndpoints.vendorWaiters,
      );
      final list = (res.data?['data'] as List<dynamic>? ?? [])
          .whereType<Map<String, dynamic>>()
          .map(WaiterMember.fromJson)
          .where((w) => w.isActive)
          .toList();
      var hasKitchenLogin = false;
      try {
        final kRes = await _api.get<Map<String, dynamic>>(
          ApiEndpoints.vendorKitchenStaff,
        );
        final kList = (kRes.data?['data'] as List<dynamic>? ?? [])
            .whereType<Map<String, dynamic>>();
        hasKitchenLogin = kList.any(
          (k) => k['isActive'] != false && k['hasLoginAccess'] == true,
        );
      } catch (_) {}
      if (mounted) {
        setState(() {
          _waiters = list;
          _hasKitchenLogin = hasKitchenLogin;
        });
      }
    } catch (_) {}
  }

  @override
  void dispose() {
    _prepTicker?.cancel();
    _orderSub?.cancel();
    _orderStatusSub?.cancel();
    _orderUpdatedSub?.cancel();
    super.dispose();
  }

  Future<void> _addExtraPrepTime(Map<String, dynamic> order, int extraMinutes) async {
    try {
      await _api.patch<Map<String, dynamic>>(
        '${ApiEndpoints.vendorOrders}/${order['id']}/prep-time',
        data: {'extraMinutes': extraMinutes},
      );
      if (mounted) {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
            SnackBar(
              content: Text(
                'Added +$extraMinutes min waiting time for Order #${order['orderNumber']}',
              ),
              duration: const Duration(seconds: 2),
            ),
          );
      }
      await _loadOrders(initial: false);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(formatErrorMessage(e))),
        );
      }
    }
  }

  Future<void> _showAddItemToOrderDialog(Map<String, dynamic> order) async {
    final orderId = order['id']?.toString();
    if (orderId == null || orderId.isEmpty) return;
    final List<Map<String, dynamic>> products = [];
    try {
      var page = 1;
      var hasMore = true;
      while (hasMore && page <= 10) {
        final res = await _api.get<Map<String, dynamic>>(
          ApiEndpoints.vendorMenuProducts,
          queryParameters: {'page': page, 'limit': 100},
        );
        final pageItems = (res.data?['data'] as List<dynamic>? ?? [])
            .whereType<Map<String, dynamic>>()
            .toList();
        products.addAll(pageItems);
        final pagination =
            res.data?['pagination'] as Map<String, dynamic>? ?? const {};
        final totalPages = (pagination['totalPages'] as num?)?.toInt() ?? 1;
        hasMore = page < totalPages && pageItems.isNotEmpty;
        page++;
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to load products: ${formatErrorMessage(e)}')),
        );
      }
      return;
    }

    if (!mounted) return;
    if (products.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('No menu products found. Add a product first.'),
        ),
      );
      return;
    }

    String search = '';
    String selectedProductId = products.first['id'].toString();
    String? selectedVariant;
    final Set<String> selectedAddonNames = {};
    int qty = 1;
    bool submitting = false;

    List<Map<String, dynamic>> filterProducts(String q) {
      final clean = q.trim().toLowerCase();
      if (clean.isEmpty) return products;
      return products.where((p) {
        final name = (p['name']?.toString() ?? '').toLowerCase();
        final local = (p['nameLocal']?.toString() ?? '').toLowerCase();
        return name.contains(clean) || local.contains(clean);
      }).toList();
    }

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) {
          final filtered = filterProducts(search);
          final effectiveId = filtered.any((p) => p['id'].toString() == selectedProductId)
              ? selectedProductId
              : (filtered.isNotEmpty ? filtered.first['id'].toString() : null);
          final selectedProduct = effectiveId == null
              ? null
              : filtered.firstWhere((p) => p['id'].toString() == effectiveId);
          final variants =
              (selectedProduct?['variants'] as List<dynamic>? ?? [])
                  .whereType<Map<String, dynamic>>()
                  .toList();
          final addons = (selectedProduct?['addons'] as List<dynamic>? ?? [])
              .whereType<Map<String, dynamic>>()
              .where((a) => a['isAvailable'] != false)
              .toList();
          final effectiveVariant = selectedVariant != null &&
                  variants.any((v) => v['name']?.toString() == selectedVariant)
              ? selectedVariant
              : (variants.isNotEmpty
                  ? (variants.firstWhere(
                        (v) => v['isDefault'] == true,
                        orElse: () => variants.first,
                      )['name']?.toString())
                  : null);

          final basePrice =
              double.tryParse('${selectedProduct?['price'] ?? 0}') ?? 0.0;
          final variantDelta = effectiveVariant == null
              ? 0.0
              : double.tryParse(
                    '${variants.firstWhere((v) => v['name']?.toString() == effectiveVariant, orElse: () => const {})['priceDelta'] ?? 0}',
                  ) ??
                  0.0;
          final addonsSum = addons
              .where((a) => selectedAddonNames.contains(a['name']?.toString()))
              .fold<double>(
                0.0,
                (sum, a) =>
                    sum + (double.tryParse('${a['price'] ?? 0}') ?? 0.0),
              );
          final unitTotal =
              (basePrice + variantDelta + addonsSum).clamp(0.0, 99999999.0);
          final lineTotal = unitTotal * qty;

          return AlertDialog(
            title: Text('Add Item to #${order['orderNumber'] ?? ''}'),
            content: SizedBox(
              width: 420,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    TextField(
                      decoration: const InputDecoration(
                        labelText: 'Search dish / water bottle / item',
                        prefixIcon: Icon(Icons.search),
                        border: OutlineInputBorder(),
                      ),
                      onChanged: (v) {
                        setDialogState(() {
                          search = v;
                          final nextFiltered = filterProducts(v);
                          if (nextFiltered.isNotEmpty &&
                              !nextFiltered.any(
                                (p) => p['id'].toString() == selectedProductId,
                              )) {
                            selectedProductId =
                                nextFiltered.first['id'].toString();
                            selectedVariant = null;
                            selectedAddonNames.clear();
                          }
                        });
                      },
                    ),
                    const SizedBox(height: 12),
                    if (filtered.isEmpty)
                      const Text('No matching products found.')
                    else
                      DropdownButtonFormField<String>(
                        initialValue: effectiveId,
                        isExpanded: true,
                        decoration: const InputDecoration(
                          labelText: 'Select Product',
                          border: OutlineInputBorder(),
                        ),
                        items: filtered.map((p) {
                          final local =
                              p['nameLocal']?.toString().trim() ?? '';
                          final label = local.isNotEmpty
                              ? '${p['name']} ($local) — ₹${p['price'] ?? '0'}'
                              : '${p['name']} — ₹${p['price'] ?? '0'}';
                          return DropdownMenuItem<String>(
                            value: p['id'].toString(),
                            child: Text(label, overflow: TextOverflow.ellipsis),
                          );
                        }).toList(),
                        onChanged: (id) {
                          if (id == null) return;
                          setDialogState(() {
                            selectedProductId = id;
                            selectedVariant = null;
                            selectedAddonNames.clear();
                          });
                        },
                      ),
                    if (variants.isNotEmpty) ...[
                      const SizedBox(height: 12),
                      DropdownButtonFormField<String>(
                        initialValue: effectiveVariant,
                        decoration: const InputDecoration(
                          labelText: 'Portion / Unit',
                          border: OutlineInputBorder(),
                        ),
                        items: variants
                            .map((v) {
                              final delta =
                                  double.tryParse('${v['priceDelta'] ?? 0}') ??
                                      0.0;
                              final vPrice = (basePrice + delta).clamp(
                                0.0,
                                99999999.0,
                              );
                              return DropdownMenuItem<String>(
                                value: v['name']?.toString(),
                                child: Text(
                                  '${v['name']} (₹${vPrice.toStringAsFixed(0)})',
                                ),
                              );
                            })
                            .toList(),
                        onChanged: (v) =>
                            setDialogState(() => selectedVariant = v),
                      ),
                    ],
                    if (addons.isNotEmpty) ...[
                      const SizedBox(height: 12),
                      Text(
                        'Optional Add-ons',
                        style: Theme.of(ctx).textTheme.labelMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: addons.map((a) {
                          final aName = a['name']?.toString() ?? 'Extra';
                          final aPrice = a['price']?.toString() ?? '0';
                          final checked = selectedAddonNames.contains(aName);
                          return FilterChip(
                            selected: checked,
                            label: Text('$aName (+₹$aPrice)'),
                            onSelected: (val) {
                              setDialogState(() {
                                if (val) {
                                  selectedAddonNames.add(aName);
                                } else {
                                  selectedAddonNames.remove(aName);
                                }
                              });
                            },
                          );
                        }).toList(),
                      ),
                    ],
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        const Text(
                          'Quantity:',
                          style: TextStyle(fontWeight: FontWeight.w700),
                        ),
                        const Spacer(),
                        IconButton(
                          onPressed: qty > 1
                              ? () => setDialogState(() => qty--)
                              : null,
                          icon: const Icon(Icons.remove_circle_outline),
                        ),
                        Text(
                          '$qty',
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        IconButton(
                          onPressed: () => setDialogState(() => qty++),
                          icon: const Icon(Icons.add_circle_outline),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            actions: [
              TextButton(
                onPressed: submitting ? null : () => Navigator.of(ctx).pop(),
                child: const Text('Cancel'),
              ),
              FilledButton.icon(
                onPressed: submitting || selectedProduct == null
                    ? null
                    : () async {
                        setDialogState(() => submitting = true);
                        try {
                          final res = await _api.post<Map<String, dynamic>>(
                            '${ApiEndpoints.vendorOrders}/$orderId/items',
                            data: {
                              'items': [
                                {
                                  'productId': selectedProduct['id'],
                                  'quantity': qty,
                                  if (effectiveVariant != null &&
                                      effectiveVariant.isNotEmpty)
                                    'variantName': effectiveVariant,
                                  if (selectedAddonNames.isNotEmpty)
                                    'addonNames': selectedAddonNames.toList(),
                                },
                              ],
                            },
                          );
                          final updated =
                              res.data?['data'] as Map<String, dynamic>?;
                          if (updated != null && mounted) {
                            setState(() {
                              _orders = _orders.map((o) {
                                return o['id']?.toString() == orderId
                                    ? updated
                                    : o;
                              }).toList();
                            });
                          }
                          if (ctx.mounted) Navigator.of(ctx).pop();
                          if (mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text(
                                  'Item added to order bill! Customer notified live.',
                                ),
                              ),
                            );
                          }
                        } catch (e) {
                          setDialogState(() => submitting = false);
                          if (mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(content: Text(formatErrorMessage(e))),
                            );
                          }
                        }
                      },
                icon: const Icon(Icons.add_shopping_cart_rounded),
                label: Text(
                  submitting
                      ? 'Adding...'
                      : 'Add to Bill • ₹${lineTotal.toStringAsFixed(0)}',
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Future<void> _loadOrders({required bool initial}) async {
    if (initial) {
      setState(() {
        _isLoading = true;
        _error = null;
      });
    }
    try {
      final res = await _api.get<Map<String, dynamic>>(
        ApiEndpoints.vendorOrders,
        queryParameters: {
          'limit': 50,
          'dateFilter': _dateFilter,
          if (_dateFilter == 'custom' && _customDate != null) ...{
            'startDate': _customDate!.toIso8601String(),
            'endDate': _customDate!.toIso8601String(),
          },
          if (_statusFilter != null) 'status': _statusFilter,
        },
      );
      final list =
          (res.data?['data'] as List<dynamic>? ?? [])
              .cast<Map<String, dynamic>>();

      if (initial) {
        for (final o in list) {
          _announcedOrderIds.add(o['id'].toString());
        }
      } else {
        final newOrders = <Map<String, dynamic>>[];
        for (final o in list) {
          final id = o['id'].toString();
          if (!_announcedOrderIds.contains(id) && o['status'] == 'PENDING') {
            _announcedOrderIds.add(id);
            newOrders.add(o);
          }
        }
        // Process oldest-first sequentially so simultaneous Table 1, 2, 3 orders
        // queue their AI voice announcements and KOT dialogs cleanly.
        for (final o in newOrders.reversed) {
          final id = o['id'].toString();
          final table = o['table'] as Map<String, dynamic>?;
          final tableNo = table?['tableNumber']?.toString() ?? 'Counter';
          final items =
              (o['items'] as List<dynamic>? ?? []).cast<Map<String, dynamic>>();
          final hasStarter = items.any((i) => i['mealCourse'] == 'STARTER');
          final hasMain = items.any((i) => i['mealCourse'] != 'STARTER');
          final course = hasStarter && hasMain
              ? 'Starter and Lunch'
              : hasStarter
              ? 'Starter'
              : 'Lunch';
          final summary = items
              .map((i) => '${i['quantity']} ${i['productName']}')
              .join(', ');
          final speech =
              'You have a new $course order for Table $tableNo: $summary.';
          if (_aiVoiceEnabled) {
            await VoiceAlertService.announceNewOrder(speech);
          }
          if (_autoPrintKot && mounted) {
            await _printKot(id, autoPrint: true);
          }
        }
      }

      if (!mounted) return;
      setState(() {
        _orders = list;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      if (initial) {
        setState(() {
          _error = formatErrorMessage(e);
          _isLoading = false;
        });
      }
    }
  }

  Future<void> _updateStatus(
    String orderId,
    String nextStatus, {
    Map<String, dynamic>? order,
  }) async {
    String? chosenPaymentMethod;
    if (nextStatus == 'PAID') {
      final orderNo = order?['orderNumber']?.toString() ?? orderId;
      final total = order?['totalAmount']?.toString() ?? '0.00';
      final method = await showDialog<String>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text('Complete Payment • #$orderNo'),
          content: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 380),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Total Bill: ₹$total\nSelect how the customer paid so Galla Cash & UPI count stays exact:',
                  style: Theme.of(ctx).textTheme.bodyMedium,
                ),
                const SizedBox(height: 16),
                ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.success,
                    foregroundColor: Colors.white,
                  ),
                  onPressed: () => Navigator.of(ctx).pop('CASH'),
                  icon: const Icon(Icons.payments_rounded),
                  label: const Text('Cash Payment (गल्ला Cash)'),
                ),
                const SizedBox(height: 10),
                ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    foregroundColor: Colors.white,
                  ),
                  onPressed: () => Navigator.of(ctx).pop('UPI'),
                  icon: const Icon(Icons.qr_code_2_rounded),
                  label: const Text('Online / UPI Payment'),
                ),
                if (order != null) ...[
                  const SizedBox(height: 10),
                  OutlinedButton.icon(
                    onPressed: () => Navigator.of(ctx).pop('SPLIT'),
                    icon: const Icon(Icons.call_split_rounded),
                    label: const Text('Split Cash + UPI'),
                  ),
                ],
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
      if (method == null || !mounted) return;
      if (method == 'SPLIT' && order != null) {
        await _splitAndPayDialog(order);
        return;
      }
      chosenPaymentMethod = method;
    } else if (nextStatus == 'CANCELLED' || nextStatus == 'REJECTED') {
      final orderNo = order?['orderNumber']?.toString() ?? orderId;
      final confirmed = await AppDialog.showConfirmation(
        context,
        title: '${nextStatus == 'CANCELLED' ? 'Cancel' : 'Reject'} Order?',
        message: 'Are you sure you want to mark Order #$orderNo as $nextStatus?',
        confirmLabel: nextStatus == 'CANCELLED' ? 'Cancel Order' : 'Reject Order',
        isDestructive: true,
      );
      if (!confirmed || !mounted) return;
    }

    String? chosenWaiterId;
    final currentStatus = (order?['status']?.toString() ?? '').toUpperCase();
    final hasWaiter = order?['waiter'] != null;
    if (currentStatus == 'PENDING' &&
        (nextStatus == 'PREPARING' || nextStatus == 'ACCEPTED') &&
        !hasWaiter &&
        _waiters.isNotEmpty) {
      final picked = await _pickWaiterDialog(
        title: 'Accept Order & Assign Waiter',
        confirmSkipLabel: 'Accept Without Waiter',
      );
      if (picked == _WaiterPickCancelled.instance) return;
      chosenWaiterId = picked as String?;
    }

    try {
      await _api.patch<Map<String, dynamic>>(
        '${ApiEndpoints.vendorOrders}/$orderId/status',
        data: {
          'status': nextStatus,
          'paymentMethod': ?chosenPaymentMethod,
          'waiterId': ?chosenWaiterId,
        },
      );
      await _loadOrders(initial: false);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Status update failed: ${formatErrorMessage(e)}')),
      );
    }
  }

  Future<Object?> _pickWaiterDialog({
    required String title,
    String? currentWaiterId,
    String confirmSkipLabel = 'Clear / Unassign',
  }) async {
    await _loadWaiters();
    if (!mounted) return _WaiterPickCancelled.instance;
    if (_waiters.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('No active waiters yet. Tap "Waiters Team" to add one.'),
        ),
      );
      return _WaiterPickCancelled.instance;
    }

    return showDialog<Object?>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: SizedBox(
          width: 390,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: _waiters.map((w) {
                final selected = w.id == currentWaiterId;
                final canAssign = w.isOnline && w.isActive;
                final photo = w.resolvedPhotoUrl;
                return Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Opacity(
                    opacity: canAssign ? 1.0 : 0.55,
                    child: InkWell(
                      borderRadius: BorderRadius.circular(14),
                      onTap: canAssign
                          ? () => Navigator.of(ctx).pop(w.id)
                          : () {
                              ScaffoldMessenger.of(ctx).showSnackBar(
                                SnackBar(
                                  content: Text(
                                    '${w.name} is currently Offline and cannot be assigned an order.',
                                  ),
                                ),
                              );
                            },
                      child: Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            colors: selected
                                ? [
                                    const Color(0xFFE0ECFF),
                                    const Color(0xFFDBEAFE),
                                  ]
                                : [Colors.white, const Color(0xFFF8FAFC)],
                          ),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: selected
                                ? AppColors.primary
                                : Colors.grey.shade300,
                            width: selected ? 2 : 1,
                          ),
                        ),
                        child: Row(
                          children: [
                            CircleAvatar(
                              radius: 22,
                              backgroundColor: AppColors.primaryContainer,
                              backgroundImage: photo.isNotEmpty
                                  ? NetworkImage(photo)
                                  : null,
                              child: photo.isEmpty
                                  ? Text(
                                      w.name.isNotEmpty
                                          ? w.name[0].toUpperCase()
                                          : 'W',
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w800,
                                        color: AppColors.primary,
                                      ),
                                    )
                                  : null,
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    w.name,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                  Text(
                                    canAssign
                                        ? w.phone
                                        : '${w.phone} • Offline (Unavailable)',
                                    style: Theme.of(ctx).textTheme.bodySmall,
                                  ),
                                ],
                              ),
                            ),
                            AppStatusBadge(
                              label: canAssign ? 'ONLINE' : 'OFFLINE',
                              tone: canAssign
                                  ? AppStatusTone.success
                                  : AppStatusTone.warning,
                            ),
                            if (selected) ...[
                              const SizedBox(width: 6),
                              const Icon(
                                Icons.check_circle,
                                color: AppColors.primary,
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                  ),
                );
              }).toList(),
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () =>
                Navigator.of(ctx).pop(_WaiterPickCancelled.instance),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(null),
            child: Text(confirmSkipLabel),
          ),
        ],
      ),
    );
  }

  Future<void> _assignWaiterToOrder(Map<String, dynamic> order) async {
    final currentWaiter = order['waiter'] as Map<String, dynamic>?;
    final currentId = currentWaiter?['id']?.toString();
    final picked = await _pickWaiterDialog(
      title: 'Assign Waiter • #${order['orderNumber'] ?? ''}',
      currentWaiterId: currentId,
    );
    if (picked == _WaiterPickCancelled.instance || !mounted) return;
    try {
      await _api.patch<Map<String, dynamic>>(
        '${ApiEndpoints.vendorOrders}/${order['id']}/waiter',
        data: {'waiterId': picked},
      );
      await _loadOrders(initial: false);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to assign waiter: ${formatErrorMessage(e)}')),
      );
    }
  }

  Future<void> _transferTableDialog(Map<String, dynamic> order) async {
    final currentTable = order['table'] as Map<String, dynamic>?;
    final currentTableId = currentTable?['id']?.toString();
    List<Map<String, dynamic>> tables = [];
    try {
      final res = await _api.get<Map<String, dynamic>>(
        ApiEndpoints.vendorTablesQr,
      );
      tables = (res.data?['data'] as List<dynamic>? ?? [])
          .whereType<Map<String, dynamic>>()
          .where((t) => t['isActive'] != false && t['id']?.toString() != currentTableId)
          .toList();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to load tables: ${formatErrorMessage(e)}')),
      );
      return;
    }

    if (!mounted) return;
    if (tables.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No other active tables available.')),
      );
      return;
    }

    String targetTableId = tables.first['id']?.toString() ?? '';
    bool saving = false;

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: Text('Transfer Table • #${order['orderNumber'] ?? ''}'),
          content: SizedBox(
            width: 340,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Current Table: ${currentTable?['tableNumber'] ?? '-'}',
                  style: Theme.of(ctx).textTheme.bodyMedium,
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  initialValue: targetTableId,
                  decoration: const InputDecoration(
                    labelText: 'Move to Table *',
                    border: OutlineInputBorder(),
                  ),
                  items: tables
                      .map(
                        (t) => DropdownMenuItem<String>(
                          value: t['id'].toString(),
                          child: Text(
                            'Table ${t['tableNumber']} (${t['capacity'] ?? 4} seats)',
                          ),
                        ),
                      )
                      .toList(),
                  onChanged: saving
                      ? null
                      : (v) {
                          if (v != null) {
                            setDialogState(() => targetTableId = v);
                          }
                        },
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: saving ? null : () => Navigator.of(ctx).pop(),
              child: const Text('Cancel'),
            ),
            FilledButton.icon(
              icon: const Icon(Icons.swap_horiz_rounded, size: 18),
              label: Text(saving ? 'Moving...' : 'Move Order'),
              onPressed: saving
                  ? null
                  : () async {
                      setDialogState(() => saving = true);
                      try {
                        await _api.patch<Map<String, dynamic>>(
                          '${ApiEndpoints.vendorOrders}/${order['id']}/transfer-table',
                          data: {'tableId': targetTableId},
                        );
                        if (ctx.mounted) Navigator.of(ctx).pop();
                        await _loadOrders(initial: false);
                        if (mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text('Order moved to new table!'),
                            ),
                          );
                        }
                      } catch (e) {
                        if (ctx.mounted) {
                          setDialogState(() => saving = false);
                          ScaffoldMessenger.of(ctx).showSnackBar(
                            SnackBar(content: Text('Transfer failed: ${formatErrorMessage(e)}')),
                          );
                        }
                      }
                    },
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _splitAndPayDialog(Map<String, dynamic> order) async {
    final total =
        double.tryParse('${order['totalAmount'] ?? 0}') ?? 0.0;
    final cashCtrl = TextEditingController(text: total.toStringAsFixed(2));
    final upiCtrl = TextEditingController(text: '0.00');
    int splitCount = 1;
    bool saving = false;
    String? err;

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) {
          final perGuest = total / splitCount;
          return AlertDialog(
            title: Text('Split Bill & Pay • #${order['orderNumber'] ?? ''}'),
            content: SizedBox(
              width: 390,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      'Bill Total: ₹${total.toStringAsFixed(2)}',
                      style: Theme.of(ctx).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w800,
                        color: AppColors.primary,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        const Expanded(child: Text('Split Among Guests:')),
                        IconButton(
                          icon: const Icon(Icons.remove_circle_outline),
                          onPressed: splitCount > 1
                              ? () => setDialogState(() => splitCount--)
                              : null,
                        ),
                        Text(
                          '$splitCount',
                          style: const TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 16,
                          ),
                        ),
                        IconButton(
                          icon: const Icon(Icons.add_circle_outline),
                          onPressed: splitCount < 20
                              ? () => setDialogState(() => splitCount++)
                              : null,
                        ),
                      ],
                    ),
                    if (splitCount > 1)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: Text(
                          'Each Guest Pays: ₹${perGuest.toStringAsFixed(2)}',
                          style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            color: Color(0xFF0D9488),
                          ),
                        ),
                      ),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        ActionChip(
                          label: const Text('Full Cash'),
                          onPressed: () {
                            cashCtrl.text = total.toStringAsFixed(2);
                            upiCtrl.text = '0.00';
                            setDialogState(() => err = null);
                          },
                        ),
                        ActionChip(
                          label: const Text('Full UPI'),
                          onPressed: () {
                            cashCtrl.text = '0.00';
                            upiCtrl.text = total.toStringAsFixed(2);
                            setDialogState(() => err = null);
                          },
                        ),
                        ActionChip(
                          label: const Text('50% Cash + 50% UPI'),
                          onPressed: () {
                            final half = (total / 2);
                            cashCtrl.text = half.toStringAsFixed(2);
                            upiCtrl.text = (total - half).toStringAsFixed(2);
                            setDialogState(() => err = null);
                          },
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    AppTextField(
                      controller: cashCtrl,
                      label: 'Cash Amount (₹)',
                      keyboardType:
                          const TextInputType.numberWithOptions(decimal: true),
                      inputFormatters: AppInputValidators.priceFormatters,
                    ),
                    const SizedBox(height: 10),
                    AppTextField(
                      controller: upiCtrl,
                      label: 'UPI / Card Amount (₹)',
                      keyboardType:
                          const TextInputType.numberWithOptions(decimal: true),
                      inputFormatters: AppInputValidators.priceFormatters,
                    ),
                    if (err != null) ...[
                      const SizedBox(height: 8),
                      Text(
                        err!,
                        style: TextStyle(color: Theme.of(ctx).colorScheme.error),
                      ),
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
              FilledButton.icon(
                icon: const Icon(Icons.check_circle_outline, size: 18),
                label: Text(saving ? 'Saving...' : 'Confirm & Mark Paid'),
                onPressed: saving
                    ? null
                    : () async {
                        final cash = double.tryParse(cashCtrl.text.trim()) ?? 0;
                        final upi = double.tryParse(upiCtrl.text.trim()) ?? 0;
                        if (cash < 0 || upi < 0) {
                          setDialogState(() => err = 'Amounts cannot be negative.');
                          return;
                        }
                        if (((cash + upi) - total).abs() > 0.50) {
                          setDialogState(
                            () => err =
                                'Cash + UPI (₹${(cash + upi).toStringAsFixed(2)}) must match Bill Total (₹${total.toStringAsFixed(2)}).',
                          );
                          return;
                        }
                        setDialogState(() {
                          saving = true;
                          err = null;
                        });
                        try {
                          await _api.patch<Map<String, dynamic>>(
                            '${ApiEndpoints.vendorOrders}/${order['id']}/status',
                            data: {
                              'status': 'PAID',
                              'paymentSplit': {
                                'cashAmount': double.parse(cash.toStringAsFixed(2)),
                                'upiAmount': double.parse(upi.toStringAsFixed(2)),
                                'splitCount': splitCount,
                                'perPersonAmount':
                                    double.parse(perGuest.toStringAsFixed(2)),
                              },
                            },
                          );
                          if (ctx.mounted) Navigator.of(ctx).pop();
                          await _loadOrders(initial: false);
                        } catch (e) {
                          if (ctx.mounted) {
                            setDialogState(() {
                              saving = false;
                              err = formatErrorMessage(e);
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
    cashCtrl.dispose();
    upiCtrl.dispose();
  }

  Future<void> _printKot(String orderId, {bool autoPrint = false}) async {
    try {
      final res = await _api.get<Map<String, dynamic>>(
        '${ApiEndpoints.vendorOrders}/$orderId/kot',
      );
      final kotData = res.data?['data'] as Map<String, dynamic>? ?? {};
      if (!mounted) return;
      await KotPrintService.showKotPrintDialog(
        context,
        kotData,
        autoPrint: autoPrint,
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('KOT error: ${formatErrorMessage(e)}')),
      );
    }
  }

  Future<void> _sendToThermalPrinter(String orderId) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      final res = await _api.post<Map<String, dynamic>>(
        '${ApiEndpoints.vendorOrders}/$orderId/print',
      );
      final data = res.data?['data'] as Map<String, dynamic>? ?? {};
      final printed = data['printed'] == true;
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            printed
                ? 'Printed directly to Kitchen Thermal Printer!'
                : 'Printer not connected (${data['reason'] ?? 'Check Printer Setup'}).',
          ),
        ),
      );
    } catch (e) {
      messenger.showSnackBar(
        SnackBar(content: Text('Print failed: ${formatErrorMessage(e)}')),
      );
    }
  }

  Future<void> _openKitchenStaffDialog() async {
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Manage Kitchen Staff'),
        content: const SizedBox(
          width: 480,
          child: SingleChildScrollView(child: KitchenStaffSection()),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  String _formatWhatsAppKot(Map<String, dynamic> order) {
    final table = order['table'] as Map<String, dynamic>?;
    final tableNo = table?['tableNumber']?.toString() ?? '-';
    final orderNo = order['orderNumber']?.toString() ?? '';
    final timeStr = formatOrderDateTime(extractOrderTimestamp(order));
    final items = (order['items'] as List<dynamic>? ?? [])
        .cast<Map<String, dynamic>>();

    final starters = items.where((i) => i['mealCourse'] == 'STARTER').toList();
    final mains = items.where((i) => i['mealCourse'] != 'STARTER').toList();

    final buf = StringBuffer()
      ..writeln('🍽️ *NEW KITCHEN ORDER (KOT)*')
      ..writeln('🪑 *Table:* $tableNo')
      ..writeln('🧾 *Order:* #$orderNo');
    if (timeStr.isNotEmpty) {
      buf.writeln('🕒 *Time:* $timeStr');
    }
    if (starters.isNotEmpty) {
      buf.writeln('\n🥗 *STARTERS:*');
      for (final s in starters) {
        final local = s['productNameLocal']?.toString().trim();
        final note = s['specialInstructions']?.toString().trim();
        final localSuffix =
            (local != null && local.isNotEmpty) ? ' ($local)' : '';
        buf.writeln('• ${s['quantity']} × ${s['productName']}$localSuffix');
        if (note != null && note.isNotEmpty) {
          buf.writeln('   📝 Note: $note');
        }
      }
    }
    if (mains.isNotEmpty) {
      buf.writeln('\n🍛 *MAIN COURSE:*');
      for (final m in mains) {
        final local = m['productNameLocal']?.toString().trim();
        final note = m['specialInstructions']?.toString().trim();
        final localSuffix =
            (local != null && local.isNotEmpty) ? ' ($local)' : '';
        buf.writeln('• ${m['quantity']} × ${m['productName']}$localSuffix');
        if (note != null && note.isNotEmpty) {
          buf.writeln('   📝 Note: $note');
        }
      }
    }
    final notes = order['notes']?.toString().trim();
    if (notes != null && notes.isNotEmpty) {
      buf.writeln('\n📝 *Note:* $notes');
    }
    return buf.toString();
  }

  Future<void> _showQuickOrderDialog() async {
    List<Map<String, dynamic>> tables = [];
    final List<Map<String, dynamic>> products = [];
    try {
      final tableRes = await _api.get<Map<String, dynamic>>(
        ApiEndpoints.vendorTablesQr,
      );
      tables = (tableRes.data?['data'] as List<dynamic>? ?? [])
          .whereType<Map<String, dynamic>>()
          .where((t) => t['isActive'] != false)
          .toList();

      var page = 1;
      var hasMore = true;
      while (hasMore && page <= 10) {
        final prodRes = await _api.get<Map<String, dynamic>>(
          ApiEndpoints.vendorMenuProducts,
          queryParameters: {'page': page, 'limit': 100},
        );
        final pageItems = (prodRes.data?['data'] as List<dynamic>? ?? [])
            .whereType<Map<String, dynamic>>()
            .where((p) => p['isAvailable'] != false)
            .toList();
        products.addAll(pageItems);
        final pagination =
            prodRes.data?['pagination'] as Map<String, dynamic>? ?? const {};
        final totalPages = (pagination['totalPages'] as num?)?.toInt() ?? 1;
        hasMore = page < totalPages && pageItems.isNotEmpty;
        page++;
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Quick Order load failed: ${formatErrorMessage(e)}')),
        );
      }
      return;
    }

    if (!mounted) return;
    if (products.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('No available dishes found. Add products first.'),
        ),
      );
      return;
    }

    bool isTakeaway = tables.isEmpty;
    String? selectedTableId = tables.isNotEmpty ? tables.first['id']?.toString() : null;
    String? selectedWaiterId;
    final nameCtrl = TextEditingController();
    final phoneCtrl = TextEditingController();
    final orderNoteCtrl = TextEditingController();
    final itemNoteCtrl = TextEditingController();
    String search = '';
    String selectedProductId = products.first['id'].toString();
    String? selectedVariant;
    final Set<String> selectedAddons = {};
    int qty = 1;
    final List<Map<String, dynamic>> quickCart = [];
    String? err;
    bool submitting = false;

    List<Map<String, dynamic>> filterProds(String q) {
      final clean = q.trim().toLowerCase();
      if (clean.isEmpty) return products;
      return products.where((p) {
        final n = (p['name']?.toString() ?? '').toLowerCase();
        final nl = (p['nameLocal']?.toString() ?? '').toLowerCase();
        return n.contains(clean) || nl.contains(clean);
      }).toList();
    }

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) {
          final filtered = filterProds(search);
          final effectiveId = filtered.any((p) => p['id'].toString() == selectedProductId)
              ? selectedProductId
              : (filtered.isNotEmpty ? filtered.first['id'].toString() : null);
          final selectedProduct = effectiveId == null
              ? null
              : filtered.firstWhere((p) => p['id'].toString() == effectiveId);
          final variants =
              (selectedProduct?['variants'] as List<dynamic>? ?? [])
                  .whereType<Map<String, dynamic>>()
                  .toList();
          final addons = (selectedProduct?['addons'] as List<dynamic>? ?? [])
              .whereType<Map<String, dynamic>>()
              .where((a) => a['isAvailable'] != false)
              .toList();
          final effectiveVariant = selectedVariant != null &&
                  variants.any((v) => v['name']?.toString() == selectedVariant)
              ? selectedVariant
              : (variants.isNotEmpty
                  ? (variants.firstWhere(
                        (v) => v['isDefault'] == true,
                        orElse: () => variants.first,
                      )['name']?.toString())
                  : null);

          double cartEstimate = 0;
          for (final c in quickCart) {
            cartEstimate += (c['lineEstimate'] as double? ?? 0.0);
          }

          return AlertDialog(
            title: const Text('Quick Table Order (No QR Needed)'),
            content: SizedBox(
              width: 480,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    SegmentedButton<bool>(
                      segments: const [
                        ButtonSegment<bool>(
                          value: false,
                          icon: Icon(Icons.table_restaurant_outlined, size: 17),
                          label: Text('Table'),
                        ),
                        ButtonSegment<bool>(
                          value: true,
                          icon: Icon(Icons.takeout_dining_outlined, size: 17),
                          label: Text('Takeaway'),
                        ),
                      ],
                      selected: {isTakeaway},
                      onSelectionChanged: submitting
                          ? null
                          : (s) => setDialogState(() => isTakeaway = s.first),
                    ),
                    if (!isTakeaway) ...[
                      const SizedBox(height: 10),
                      DropdownButtonFormField<String>(
                        initialValue: selectedTableId,
                        decoration: const InputDecoration(
                          labelText: 'Select Table *',
                          border: OutlineInputBorder(),
                          isDense: true,
                        ),
                        items: tables
                            .map(
                              (t) => DropdownMenuItem<String>(
                                value: t['id'].toString(),
                                child: Text(
                                  'Table ${t['tableNumber']} (${t['capacity'] ?? 4} seats)',
                                ),
                              ),
                            )
                            .toList(),
                        onChanged: submitting
                            ? null
                            : (v) => setDialogState(() => selectedTableId = v),
                      ),
                    ],
                    if (_isVendor && _waiters.isNotEmpty) ...[
                      const SizedBox(height: 10),
                      DropdownButtonFormField<String?>(
                        initialValue: selectedWaiterId,
                        decoration: const InputDecoration(
                          labelText: 'Assign Waiter (optional)',
                          border: OutlineInputBorder(),
                          isDense: true,
                        ),
                        items: [
                          const DropdownMenuItem<String?>(
                            value: null,
                            child: Text('No waiter selected'),
                          ),
                          ..._waiters.map(
                            (w) => DropdownMenuItem<String?>(
                              value: w.id,
                              child: Text(
                                '${w.name}${w.isOnline ? '' : ' (Offline)'}',
                              ),
                            ),
                          ),
                        ],
                        onChanged: submitting
                            ? null
                            : (v) => setDialogState(() => selectedWaiterId = v),
                      ),
                    ],
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: AppTextField(
                            controller: nameCtrl,
                            label: 'Guest Name (optional)',
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: AppTextField(
                            controller: phoneCtrl,
                            label: 'Phone (optional)',
                            keyboardType: TextInputType.phone,
                            inputFormatters: AppInputValidators.phoneFormatters,
                            maxLength: 10,
                          ),
                        ),
                      ],
                    ),
                    const Divider(height: 20),
                    Text(
                      'Add Dish to Order',
                      style: Theme.of(ctx).textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      decoration: const InputDecoration(
                        labelText: 'Search Dish (English / मराठी / हिंदी)',
                        prefixIcon: Icon(Icons.search),
                        border: OutlineInputBorder(),
                        isDense: true,
                      ),
                      onChanged: (v) => setDialogState(() {
                        search = v;
                        selectedVariant = null;
                        selectedAddons.clear();
                      }),
                    ),
                    const SizedBox(height: 8),
                    if (filtered.isNotEmpty && selectedProduct != null) ...[
                      DropdownButtonFormField<String>(
                        initialValue: effectiveId,
                        isExpanded: true,
                        decoration: const InputDecoration(
                          labelText: 'Dish *',
                          border: OutlineInputBorder(),
                          isDense: true,
                        ),
                        items: filtered.map((p) {
                          final n = p['name']?.toString() ?? 'Dish';
                          final nl = p['nameLocal']?.toString().trim();
                          final dual =
                              (nl != null && nl.isNotEmpty) ? '$n / $nl' : n;
                          return DropdownMenuItem<String>(
                            value: p['id'].toString(),
                            child: Text(
                              _isWaiter ? dual : '$dual • ₹${p['price'] ?? 0}',
                              overflow: TextOverflow.ellipsis,
                            ),
                          );
                        }).toList(),
                        onChanged: submitting
                            ? null
                            : (v) {
                                if (v == null) return;
                                setDialogState(() {
                                  selectedProductId = v;
                                  selectedVariant = null;
                                  selectedAddons.clear();
                                  qty = 1;
                                });
                              },
                      ),
                      if (variants.isNotEmpty) ...[
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: variants.map((v) {
                            final vn = v['name']?.toString() ?? '';
                            final delta =
                                double.tryParse('${v['priceDelta'] ?? 0}') ?? 0;
                            final base = double.tryParse(
                                  '${selectedProduct['price'] ?? 0}',
                                ) ??
                                0;
                            final vPrice = (base + delta).clamp(0, 999999);
                            return ChoiceChip(
                              label: Text(
                                _isWaiter
                                    ? vn
                                    : '$vn (₹${vPrice.toStringAsFixed(0)})',
                              ),
                              selected: effectiveVariant == vn,
                              onSelected: (_) =>
                                  setDialogState(() => selectedVariant = vn),
                            );
                          }).toList(),
                        ),
                      ],
                      if (addons.isNotEmpty) ...[
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: addons.map((a) {
                            final an = a['name']?.toString() ?? '';
                            final ap = a['price']?.toString() ?? '0';
                            return FilterChip(
                              label: Text(
                                _isWaiter ? '+ $an' : '+ $an (₹$ap)',
                              ),
                              selected: selectedAddons.contains(an),
                              onSelected: (sel) => setDialogState(() {
                                if (sel) {
                                  selectedAddons.add(an);
                                } else {
                                  selectedAddons.remove(an);
                                }
                              }),
                            );
                          }).toList(),
                        ),
                      ],
                      const SizedBox(height: 8),
                      TextField(
                        controller: itemNoteCtrl,
                        decoration: const InputDecoration(
                          labelText: 'Cooking Note (Jain, Extra Spicy, No Onion)',
                          border: OutlineInputBorder(),
                          isDense: true,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 6,
                        children: [
                          'Jain (No Onion-Garlic)',
                          'Extra Spicy',
                          'Less Spicy',
                        ].map((preset) {
                          return ActionChip(
                            label: Text(preset, style: const TextStyle(fontSize: 11)),
                            onPressed: () =>
                                setDialogState(() => itemNoteCtrl.text = preset),
                          );
                        }).toList(),
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          IconButton(
                            onPressed: qty > 1
                                ? () => setDialogState(() => qty--)
                                : null,
                            icon: const Icon(Icons.remove_circle_outline),
                          ),
                          Text(
                            '$qty',
                            style: const TextStyle(fontWeight: FontWeight.w800),
                          ),
                          IconButton(
                            onPressed: () => setDialogState(() => qty++),
                            icon: const Icon(Icons.add_circle_outline),
                          ),
                          const Spacer(),
                          FilledButton.tonalIcon(
                            icon: const Icon(Icons.add_rounded, size: 18),
                            label: const Text('Add Dish'),
                            onPressed: () {
                              final base = double.tryParse(
                                    '${selectedProduct['price'] ?? 0}',
                                  ) ??
                                  0;
                              final delta = effectiveVariant == null
                                  ? 0.0
                                  : double.tryParse(
                                        '${variants.firstWhere((v) => v['name']?.toString() == effectiveVariant, orElse: () => const {})['priceDelta'] ?? 0}',
                                      ) ??
                                      0.0;
                              double addonsSum = 0;
                              for (final a in addons) {
                                final an = a['name']?.toString() ?? '';
                                if (selectedAddons.contains(an)) {
                                  addonsSum +=
                                      double.tryParse('${a['price'] ?? 0}') ??
                                          0.0;
                                }
                              }
                              final unitPrice =
                                  (base + delta).clamp(0.0, 999999.0) +
                                      addonsSum;
                              final note = itemNoteCtrl.text.trim();
                              setDialogState(() {
                                quickCart.add({
                                  'productId': selectedProduct['id'].toString(),
                                  'productName':
                                      selectedProduct['name']?.toString() ??
                                          'Dish',
                                  'productNameLocal':
                                      selectedProduct['nameLocal']?.toString(),
                                  'quantity': qty,
                                  'variantName': effectiveVariant,
                                  'addonNames': selectedAddons.toList(),
                                  'cookingNote': note.isEmpty ? null : note,
                                  'lineEstimate': unitPrice * qty,
                                });
                                qty = 1;
                                selectedAddons.clear();
                                itemNoteCtrl.clear();
                                err = null;
                              });
                            },
                          ),
                        ],
                      ),
                    ],
                    if (quickCart.isNotEmpty) ...[
                      const Divider(height: 18),
                      Text(
                        'Selected Items (${quickCart.length})',
                        style: Theme.of(ctx).textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 6),
                      ...quickCart.asMap().entries.map((entry) {
                        final idx = entry.key;
                        final c = entry.value;
                        final nl = c['productNameLocal']?.toString().trim();
                        final cn = c['cookingNote']?.toString().trim();
                        final vn = c['variantName']?.toString();
                        return ListTile(
                          dense: true,
                          contentPadding: EdgeInsets.zero,
                          title: Text(
                            '${c['quantity']} × ${c['productName']}'
                            '${vn != null ? ' ($vn)' : ''}',
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                          subtitle: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              if (nl != null && nl.isNotEmpty) Text(nl),
                              if (cn != null && cn.isNotEmpty)
                                Text(
                                  'Note: $cn',
                                  style: const TextStyle(
                                    color: Color(0xFF92400E),
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                            ],
                          ),
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              if (!_isWaiter)
                                Text(
                                  '₹${(c['lineEstimate'] as double).toStringAsFixed(0)}',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              IconButton(
                                icon: const Icon(Icons.close, size: 18),
                                onPressed: () => setDialogState(
                                  () => quickCart.removeAt(idx),
                                ),
                              ),
                            ],
                          ),
                        );
                      }),
                      if (!_isWaiter)
                        Text(
                          'Estimated Subtotal: ₹${cartEstimate.toStringAsFixed(2)}',
                          style: const TextStyle(fontWeight: FontWeight.w800),
                        ),
                    ],
                    const SizedBox(height: 8),
                    AppTextField(
                      controller: orderNoteCtrl,
                      label: 'Kitchen Order Note (optional)',
                    ),
                    if (err != null) ...[
                      const SizedBox(height: 8),
                      Text(
                        err!,
                        style: TextStyle(color: Theme.of(ctx).colorScheme.error),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            actions: [
              TextButton(
                onPressed: submitting ? null : () => Navigator.of(ctx).pop(),
                child: const Text('Cancel'),
              ),
              FilledButton.icon(
                icon: const Icon(Icons.bolt_rounded, size: 18),
                label: Text(submitting ? 'Placing...' : 'Place Quick Order'),
                onPressed: submitting
                    ? null
                    : () async {
                        if (quickCart.isEmpty) {
                          setDialogState(
                            () => err = 'Add at least one dish first.',
                          );
                          return;
                        }
                        if (!isTakeaway &&
                            (selectedTableId == null ||
                                selectedTableId!.isEmpty)) {
                          setDialogState(
                            () => err = 'Please select a table or Takeaway.',
                          );
                          return;
                        }
                        setDialogState(() {
                          submitting = true;
                          err = null;
                        });
                        try {
                          await _api.post<Map<String, dynamic>>(
                            '${ApiEndpoints.vendorOrders}/quick',
                            data: {
                              if (!isTakeaway) 'tableId': selectedTableId,
                              'isTakeaway': isTakeaway,
                              if (_isVendor && selectedWaiterId != null)
                                'waiterId': selectedWaiterId,
                              if (nameCtrl.text.trim().isNotEmpty)
                                'customerName': nameCtrl.text.trim(),
                              if (phoneCtrl.text.trim().isNotEmpty)
                                'customerPhone': phoneCtrl.text.trim(),
                              if (orderNoteCtrl.text.trim().isNotEmpty)
                                'notes': orderNoteCtrl.text.trim(),
                              'items': quickCart
                                  .map(
                                    (c) => {
                                      'productId': c['productId'],
                                      'quantity': c['quantity'],
                                      if (c['variantName'] != null)
                                        'variantName': c['variantName'],
                                      'addonNames': c['addonNames'],
                                      if (c['cookingNote'] != null)
                                        'cookingNote': c['cookingNote'],
                                    },
                                  )
                                  .toList(),
                            },
                          );
                          if (ctx.mounted) Navigator.of(ctx).pop();
                          await _loadOrders(initial: false);
                          if (mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text('Quick order sent to kitchen!'),
                              ),
                            );
                          }
                        } catch (e) {
                          if (ctx.mounted) {
                            setDialogState(() {
                              submitting = false;
                              err = formatErrorMessage(e);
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
    orderNoteCtrl.dispose();
    itemNoteCtrl.dispose();
  }

  Future<void> _showMergeBillDialog(Map<String, dynamic> targetOrder) async {
    final targetId = targetOrder['id']?.toString() ?? '';
    final candidates = _orders.where((o) {
      final id = o['id']?.toString() ?? '';
      final s = (o['status']?.toString() ?? '').toUpperCase();
      return id.isNotEmpty &&
          id != targetId &&
          s != 'PAID' &&
          s != 'CANCELLED' &&
          s != 'REJECTED';
    }).toList();

    if (candidates.isEmpty) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'No other open unpaid orders available to merge into this bill.',
          ),
        ),
      );
      return;
    }

    String selectedSourceId = candidates.first['id'].toString();
    String? err;
    bool saving = false;

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: Text('Merge Another Table into #${targetOrder['orderNumber'] ?? ''}'),
          content: SizedBox(
            width: 390,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Combine all dishes from another unpaid table into this bill so the family pays one single receipt.',
                  style: Theme.of(ctx).textTheme.bodySmall,
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  initialValue: selectedSourceId,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    labelText: 'Select Order / Table to Merge *',
                    border: OutlineInputBorder(),
                  ),
                  items: candidates.map((c) {
                    final tbl = (c['table'] as Map<String, dynamic>?)?['tableNumber']
                            ?.toString() ??
                        (c['isTakeaway'] == true ? 'Takeaway' : '-');
                    return DropdownMenuItem<String>(
                      value: c['id'].toString(),
                      child: Text(
                        'Table $tbl • #${c['orderNumber'] ?? ''} • ₹${c['totalAmount'] ?? 0}',
                        overflow: TextOverflow.ellipsis,
                      ),
                    );
                  }).toList(),
                  onChanged: saving
                      ? null
                      : (v) {
                          if (v != null) {
                            setDialogState(() => selectedSourceId = v);
                          }
                        },
                ),
                if (err != null) ...[
                  const SizedBox(height: 8),
                  Text(
                    err!,
                    style: TextStyle(color: Theme.of(ctx).colorScheme.error),
                  ),
                ],
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: saving ? null : () => Navigator.of(ctx).pop(),
              child: const Text('Cancel'),
            ),
            FilledButton.icon(
              icon: const Icon(Icons.merge_rounded, size: 18),
              label: Text(saving ? 'Merging...' : 'Merge into Single Bill'),
              onPressed: saving
                  ? null
                  : () async {
                      setDialogState(() {
                        saving = true;
                        err = null;
                      });
                      try {
                        await _api.post<Map<String, dynamic>>(
                          '${ApiEndpoints.vendorOrders}/$targetId/merge',
                          data: {'sourceOrderId': selectedSourceId},
                        );
                        if (ctx.mounted) Navigator.of(ctx).pop();
                        await _loadOrders(initial: false);
                        if (mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text('Orders merged into one bill!'),
                            ),
                          );
                        }
                      } catch (e) {
                        if (ctx.mounted) {
                          setDialogState(() {
                            saving = false;
                            err = formatErrorMessage(e);
                          });
                        }
                      }
                    },
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _showMarkKhataDialog(Map<String, dynamic> order) async {
    final nameCtrl = TextEditingController(
      text: order['customerName']?.toString() ?? '',
    );
    final phoneCtrl = TextEditingController(
      text: order['customerPhone']?.toString() ?? '',
    );
    final noteCtrl = TextEditingController();
    String? err;
    bool saving = false;

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: Text('Mark as Khata (Udhar) • #${order['orderNumber'] ?? ''}'),
          content: SizedBox(
            width: 380,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'Bill Amount: ₹${order['totalAmount'] ?? '0.00'} will be added to the customer’s Udhar / Khata ledger.',
                    style: Theme.of(ctx).textTheme.bodyMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: const Color(0xFFB45309),
                    ),
                  ),
                  const SizedBox(height: 12),
                  AppTextField(
                    controller: nameCtrl,
                    label: 'Customer Name *',
                    prefixIcon: Icons.person_outline,
                  ),
                  const SizedBox(height: 10),
                  AppTextField(
                    controller: phoneCtrl,
                    label: '10-Digit Mobile Number *',
                    prefixIcon: Icons.phone_outlined,
                    keyboardType: TextInputType.phone,
                    inputFormatters: AppInputValidators.phoneFormatters,
                    maxLength: 10,
                  ),
                  const SizedBox(height: 10),
                  AppTextField(
                    controller: noteCtrl,
                    label: 'Note (optional)',
                    hintText: 'e.g. Monthly account / Pay Friday',
                  ),
                  if (err != null) ...[
                    const SizedBox(height: 8),
                    Text(
                      err!,
                      style: TextStyle(color: Theme.of(ctx).colorScheme.error),
                    ),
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
            FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: const Color(0xFFB45309),
              ),
              icon: const Icon(Icons.menu_book_rounded, size: 18),
              label: Text(saving ? 'Saving...' : 'Confirm Khata (Udhar)'),
              onPressed: saving
                  ? null
                  : () async {
                      final name = nameCtrl.text.trim();
                      final phone = phoneCtrl.text.trim();
                      if (name.length < 2) {
                        setDialogState(
                          () => err = 'Enter customer name (at least 2 chars).',
                        );
                        return;
                      }
                      if (phone.length < 10) {
                        setDialogState(
                          () => err = 'Enter valid 10-digit customer phone.',
                        );
                        return;
                      }
                      setDialogState(() {
                        saving = true;
                        err = null;
                      });
                      try {
                        await _api.post<Map<String, dynamic>>(
                          '${ApiEndpoints.vendorOrders}/${order['id']}/khata',
                          data: {
                            'customerName': name,
                            'customerPhone': phone,
                            if (noteCtrl.text.trim().isNotEmpty)
                              'note': noteCtrl.text.trim(),
                          },
                        );
                        if (ctx.mounted) Navigator.of(ctx).pop();
                        await _loadOrders(initial: false);
                        if (mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(
                                'Order #${order['orderNumber']} recorded in $name’s Khata!',
                              ),
                            ),
                          );
                        }
                      } catch (e) {
                        if (ctx.mounted) {
                          setDialogState(() {
                            saving = false;
                            err = formatErrorMessage(e);
                          });
                        }
                      }
                    },
            ),
          ],
        ),
      ),
    );
    nameCtrl.dispose();
    phoneCtrl.dispose();
    noteCtrl.dispose();
  }

  Future<void> _showAdjustOrderItemDialog(
    Map<String, dynamic> order,
    Map<String, dynamic> item,
    int totalItemsInOrder,
  ) async {
    final orderId = order['id']?.toString() ?? '';
    final itemId = item['id']?.toString() ?? '';
    if (orderId.isEmpty || itemId.isEmpty) return;

    final currentQty = (item['quantity'] as num?)?.toInt() ?? 1;
    final minQty = totalItemsInOrder <= 1 ? 1 : 0;
    final maxQty = currentQty - 1;

    if (maxQty < minQty) {
      await showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Cannot Remove Only Item'),
          content: Text(
            '${item['productName'] ?? 'This dish'} (Qty $currentQty) is the only item in Order #${order['orderNumber'] ?? ''}. Cancel or reject the order instead.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('OK'),
            ),
          ],
        ),
      );
      return;
    }

    int targetQty = maxQty;
    const presetReasons = [
      'Returned Unused / Unopened Bottle',
      'Wrong Order Punched',
      'Item Out of Stock',
      'Customer Cancelled Before Cooking',
    ];
    String selectedReason = presetReasons.first;
    final customReasonCtrl = TextEditingController();
    bool restoreStock = true;
    bool saving = false;
    String? err;

    final unitPrice = double.tryParse('${item['unitPrice'] ?? 0}') ?? 0.0;
    final dishName = item['productName']?.toString() ?? 'Dish';

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) {
          final removedQty = currentQty - targetQty;
          final deductedAmt = removedQty * unitPrice;
          return AlertDialog(
            title: Text('Return / Reduce Item • #${order['orderNumber'] ?? ''}'),
            content: SizedBox(
              width: 400,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      '$dishName (Current Qty: $currentQty × ₹${unitPrice.toStringAsFixed(2)})',
                      style: const TextStyle(fontWeight: FontWeight.w800),
                    ),
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF8FAFC),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: const Color(0xFFE2E8F0)),
                      ),
                      child: Row(
                        children: [
                          const Expanded(
                            child: Text(
                              'New Final Qty',
                              style: TextStyle(fontWeight: FontWeight.w700),
                            ),
                          ),
                          IconButton(
                            onPressed: (!saving && targetQty > minQty)
                                ? () => setDialogState(() => targetQty--)
                                : null,
                            icon: const Icon(Icons.remove_circle_outline),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 6,
                            ),
                            decoration: BoxDecoration(
                              color: targetQty == 0
                                  ? const Color(0xFFFEE2E2)
                                  : const Color(0xFFDBEAFE),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              '$targetQty',
                              style: TextStyle(
                                fontWeight: FontWeight.w900,
                                fontSize: 16,
                                color: targetQty == 0
                                    ? const Color(0xFFB91C1C)
                                    : const Color(0xFF1D4ED8),
                              ),
                            ),
                          ),
                          IconButton(
                            onPressed: (!saving && targetQty < maxQty)
                                ? () => setDialogState(() => targetQty++)
                                : null,
                            icon: const Icon(Icons.add_circle_outline),
                          ),
                        ],
                      ),
                    ),
                    if (totalItemsInOrder > 1 && targetQty > 0) ...[
                      const SizedBox(height: 6),
                      Align(
                        alignment: Alignment.centerRight,
                        child: TextButton.icon(
                          onPressed: saving
                              ? null
                              : () => setDialogState(() => targetQty = 0),
                          icon: const Icon(
                            Icons.delete_outline,
                            size: 16,
                            color: Color(0xFFB91C1C),
                          ),
                          label: const Text(
                            'Remove Dish Completely (Qty 0)',
                            style: TextStyle(color: Color(0xFFB91C1C)),
                          ),
                        ),
                      ),
                    ],
                    const SizedBox(height: 8),
                    Text(
                      'Returning $removedQty item(s) • Bill reduces by ₹${deductedAmt.toStringAsFixed(2)} (+ GST adj.)',
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF047857),
                      ),
                    ),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<String>(
                      initialValue: selectedReason,
                      isExpanded: true,
                      decoration: const InputDecoration(
                        labelText: 'Return / Adjustment Reason *',
                        border: OutlineInputBorder(),
                        isDense: true,
                      ),
                      items: [
                        ...presetReasons.map(
                          (r) => DropdownMenuItem<String>(
                            value: r,
                            child: Text(r, overflow: TextOverflow.ellipsis),
                          ),
                        ),
                        const DropdownMenuItem<String>(
                          value: 'Other',
                          child: Text('Other (Type reason)'),
                        ),
                      ],
                      onChanged: saving
                          ? null
                          : (v) {
                              if (v != null) {
                                setDialogState(() => selectedReason = v);
                              }
                            },
                    ),
                    if (selectedReason == 'Other') ...[
                      const SizedBox(height: 10),
                      AppTextField(
                        controller: customReasonCtrl,
                        label: 'Enter Reason *',
                        hintText: 'e.g. Guest changed drink choice',
                      ),
                    ],
                    const SizedBox(height: 6),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text(
                        'Restore returned qty to stock',
                        style: TextStyle(fontSize: 13.5),
                      ),
                      value: restoreStock,
                      onChanged: saving
                          ? null
                          : (v) => setDialogState(() => restoreStock = v),
                    ),
                    if (err != null) ...[
                      const SizedBox(height: 8),
                      Text(
                        err!,
                        style: TextStyle(color: Theme.of(ctx).colorScheme.error),
                      ),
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
              FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: targetQty == 0
                      ? const Color(0xFFB91C1C)
                      : AppColors.primary,
                ),
                icon: Icon(
                  targetQty == 0
                      ? Icons.delete_sweep_rounded
                      : Icons.check_circle_outline,
                  size: 18,
                ),
                label: Text(
                  saving
                      ? 'Updating...'
                      : targetQty == 0
                          ? 'Remove Item'
                          : 'Update Qty & Bill',
                ),
                onPressed: saving
                    ? null
                    : () async {
                        final reason = selectedReason == 'Other'
                            ? customReasonCtrl.text.trim()
                            : selectedReason;
                        if (reason.length < 2) {
                          setDialogState(
                            () => err = 'Please enter a valid return reason.',
                          );
                          return;
                        }
                        setDialogState(() {
                          saving = true;
                          err = null;
                        });
                        try {
                          await _api.patch<Map<String, dynamic>>(
                            '${ApiEndpoints.vendorOrders}/$orderId/items/$itemId',
                            data: {
                              'quantity': targetQty,
                              'reason': reason,
                              'restoreStock': restoreStock,
                            },
                          );
                          if (ctx.mounted) Navigator.of(ctx).pop();
                          await _loadOrders(initial: false);
                          if (mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(
                                  targetQty == 0
                                      ? '$dishName removed & bill updated!'
                                      : '$dishName updated to Qty $targetQty!',
                                ),
                              ),
                            );
                          }
                        } catch (e) {
                          if (ctx.mounted) {
                            setDialogState(() {
                              saving = false;
                              err = formatErrorMessage(e);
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
    customReasonCtrl.dispose();
  }

  Future<void> _sendBillToCustomerWhatsApp(Map<String, dynamic> order) async {
    var rawPhone = order['customerPhone']?.toString().trim() ?? '';
    if (rawPhone.isEmpty) {
      final phoneCtrl = TextEditingController();
      final entered = await showDialog<String>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Customer Mobile for WhatsApp Bill'),
          content: AppTextField(
            controller: phoneCtrl,
            label: '10-digit Mobile Number',
            keyboardType: TextInputType.phone,
            inputFormatters: AppInputValidators.phoneFormatters,
            maxLength: 10,
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(ctx).pop(phoneCtrl.text.trim()),
              child: const Text('Send Bill'),
            ),
          ],
        ),
      );
      phoneCtrl.dispose();
      if (entered == null || entered.isEmpty || !mounted) return;
      rawPhone = entered;
    }

    final cleanDigits = rawPhone.replaceAll(RegExp(r'\D'), '');
    if (cleanDigits.length < 10) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Valid 10-digit customer mobile is required.'),
        ),
      );
      return;
    }
    final phoneWithCountry =
        cleanDigits.length == 10 ? '91$cleanDigits' : cleanDigits;
    final orderNo = order['orderNumber']?.toString() ?? '-';
    final tableNum =
        (order['table'] as Map<String, dynamic>?)?['tableNumber']?.toString() ??
        '-';
    final status = order['status']?.toString() ?? 'PENDING';
    final customerName = order['customerName']?.toString() ?? 'Guest';
    final items = (order['items'] as List<dynamic>? ?? [])
        .whereType<Map<String, dynamic>>()
        .toList();
    final lines = <String>[
      '*Bill Summary — Order #$orderNo*',
      'Customer: $customerName | Table: $tableNum',
      'Status: $status',
      '--------------------------------',
      for (final item in items)
        '• ${item['quantity'] ?? 1} × ${item['productName'] ?? 'Dish'} — ₹${item['lineTotal'] ?? '0.00'}',
      '--------------------------------',
      if (double.tryParse('${order['discountAmount'] ?? 0}') != null &&
          double.parse('${order['discountAmount']}') > 0)
        'Discount: -₹${order['discountAmount']}',
      if (double.tryParse('${order['taxAmount'] ?? 0}') != null &&
          double.parse('${order['taxAmount']}') > 0)
        'GST: ₹${order['taxAmount']}',
      if (double.tryParse('${order['platformFeeAmount'] ?? 0}') != null &&
          double.parse('${order['platformFeeAmount']}') > 0)
        'Platform Fee: ₹${order['platformFeeAmount']}',
      if (double.tryParse('${order['tipAmount'] ?? 0}') != null &&
          double.parse('${order['tipAmount']}') > 0)
        'Tip: ₹${order['tipAmount']}',
      '*Grand Total: ₹${order['totalAmount'] ?? '0.00'}*',
      '',
      'Thank you for dining with us!',
    ];
    final billText = lines.join('\n');
    final waUrl =
        'https://wa.me/$phoneWithCountry?text=${Uri.encodeComponent(billText)}';
    await launchExternalContact(
      context,
      uriString: waUrl,
      displayValue: billText,
    );
  }

  Future<void> _sendOrderToKitchenWhatsApp(Map<String, dynamic> order) async {
    List<KitchenStaffMember> staff = [];
    try {
      final res = await _api.get<Map<String, dynamic>>(
        ApiEndpoints.vendorKitchenStaff,
      );
      final rawList = res.data?['data'] as List<dynamic>? ?? const [];
      staff = rawList
          .map((e) => KitchenStaffMember.fromJson(e as Map<String, dynamic>))
          .where((m) => m.isActive)
          .toList();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to load kitchen staff: ${formatErrorMessage(e)}'),
          ),
        );
      }
      return;
    }

    if (!mounted) return;
    if (staff.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Add at least one Kitchen Staff member (Name + Mobile) first.'),
        ),
      );
      await _openKitchenStaffDialog();
      return;
    }

    final kotText = _formatWhatsAppKot(order);
    KitchenStaffMember? target = staff.length == 1 ? staff.first : null;

    target ??= await showDialog<KitchenStaffMember>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Send KOT on WhatsApp to'),
          content: SizedBox(
            width: 360,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: staff
                  .map(
                    (m) => ListTile(
                      leading: const CircleAvatar(
                        child: Icon(Icons.restaurant_rounded),
                      ),
                      title: Text(m.name),
                      subtitle: Text('${m.roleLabel} • ${m.phone}'),
                      trailing: const Icon(Icons.send_rounded),
                      onTap: () => Navigator.of(ctx).pop(m),
                    ),
                  )
                  .toList(),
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

    if (target == null || !mounted) return;
    final cleanPhone = target.phone.replaceAll(RegExp(r'\D'), '');
    final phoneWithCountry =
        cleanPhone.length == 10 ? '91$cleanPhone' : cleanPhone;
    final waUrl =
        'https://wa.me/$phoneWithCountry?text=${Uri.encodeComponent(kotText)}';
    await launchExternalContact(
      context,
      uriString: waUrl,
      displayValue: kotText,
    );
  }

  Future<void> _showPrinterSetupDialog() async {
    final ipCtrl = TextEditingController();
    final portCtrl = TextEditingController(text: '9100');
    final upiCtrl = TextEditingController();
    final payeeCtrl = TextEditingController();
    var autoPrint = true;
    try {
      final profileRes = await _api.get<Map<String, dynamic>>(
        ApiEndpoints.vendorProfile,
      );
      final hotel = profileRes.data?['data'] as Map<String, dynamic>? ?? {};
      ipCtrl.text = (hotel['kitchenPrinterIp'] as String?) ?? '';
      portCtrl.text = (hotel['kitchenPrinterPort'] ?? 9100).toString();
      upiCtrl.text = (hotel['upiId'] as String?) ?? '';
      payeeCtrl.text = (hotel['upiPayeeName'] as String?) ?? '';
      autoPrint = hotel['autoPrintKot'] == true;
    } catch (_) {}

    if (!mounted) return;
    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: const Text('Kitchen Printer & 0% Fee UPI Setup'),
          content: SizedBox(
            width: 400,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  AppTextField(
                    controller: ipCtrl,
                    label: 'Printer IP Address (e.g. 192.168.1.200)',
                  ),
                  const SizedBox(height: 12),
                  AppTextField(
                    controller: portCtrl,
                    label: 'ESC/POS Port (default 9100)',
                    keyboardType: TextInputType.number,
                  ),
                  const SizedBox(height: 12),
                  AppTextField(
                    controller: upiCtrl,
                    label: 'Merchant UPI ID (0% Fee, e.g. hotel@okicici)',
                  ),
                  const SizedBox(height: 12),
                  AppTextField(
                    controller: payeeCtrl,
                    label: 'UPI Payee / Hotel Name',
                  ),
                  const SizedBox(height: 8),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Auto-Print Every Table Order'),
                    value: autoPrint,
                    onChanged: (v) => setDialogState(() => autoPrint = v),
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('Cancel'),
            ),
            AppButton(
              label: 'Save Settings',
              fullWidth: false,
              onPressed: () async {
                final messenger = ScaffoldMessenger.of(context);
                Navigator.of(ctx).pop();
                await _api.put<Map<String, dynamic>>(
                  ApiEndpoints.vendorProfile,
                  data: {
                    'kitchenPrinterIp': ipCtrl.text.trim().isEmpty
                        ? null
                        : ipCtrl.text.trim(),
                    'kitchenPrinterPort':
                        int.tryParse(portCtrl.text.trim()) ?? 9100,
                    'autoPrintKot': autoPrint,
                    'upiId': upiCtrl.text.trim().isEmpty
                        ? null
                        : upiCtrl.text.trim(),
                    'upiPayeeName': payeeCtrl.text.trim().isEmpty
                        ? null
                        : payeeCtrl.text.trim(),
                  },
                );
                messenger.showSnackBar(
                  const SnackBar(
                    content: Text('Printer & UPI settings saved!'),
                  ),
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  String? _nextActionStatus(String current) {
    return switch (current) {
      'PENDING' => 'ACCEPTED',
      'ACCEPTED' => 'PREPARING',
      'PREPARING' => 'READY',
      'READY' => 'SERVED',
      'SERVED' => 'PAYMENT_PENDING',
      _ => null,
    };
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AppCard(
            child: Wrap(
              spacing: AppSpacing.md,
              runSpacing: AppSpacing.xs,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                FilterChip(
                  avatar: const Icon(Icons.record_voice_over_outlined, size: 18),
                  label: Text(context.tr('ai_voice_alert')),
                  selected: _aiVoiceEnabled,
                  onSelected: (v) {
                    setState(() => _aiVoiceEnabled = v);
                    VoiceAlertService.voiceEnabled = v;
                  },
                ),
                FilterChip(
                  avatar: const Icon(Icons.print_outlined, size: 18),
                  label: Text(context.tr('auto_print_kot')),
                  selected: _autoPrintKot,
                  onSelected: (v) => setState(() => _autoPrintKot = v),
                ),
                TextButton.icon(
                  onPressed: () => VoiceAlertService.announceNewOrder(
                    'You have a new Starter order for Table 5: 2 Paneer Tikka.',
                  ),
                  icon: const Icon(Icons.volume_up_outlined),
                  label: Text(context.tr('test_ai_voice')),
                ),
                if (_isWaiter)
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        _waiterOnline
                            ? Icons.wifi_tethering_rounded
                            : Icons.portable_wifi_off_rounded,
                        size: 18,
                        color: _waiterOnline
                            ? AppColors.success
                            : AppColors.warning,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        _waiterOnline ? 'Online (On Duty)' : 'Offline',
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          color: _waiterOnline
                              ? AppColors.success
                              : const Color(0xFFB45309),
                        ),
                      ),
                      const SizedBox(width: 4),
                      Switch.adaptive(
                        value: _waiterOnline,
                        onChanged: _togglingWaiterOnline
                            ? null
                            : _toggleWaiterOnline,
                      ),
                    ],
                  ),
                if (_isVendor || _isWaiter)
                  FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: const Color(0xFF059669),
                      foregroundColor: Colors.white,
                    ),
                    onPressed: _showQuickOrderDialog,
                    icon: const Icon(Icons.bolt_rounded, size: 18),
                    label: const Text('Quick Order'),
                  ),
                if (_isVendor) ...[
                  TextButton.icon(
                    onPressed: () {
                      Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => Scaffold(
                            appBar: AppBar(title: const Text('Khata / Udhar Ledger')),
                            body: const VendorKhataPage(),
                          ),
                        ),
                      );
                    },
                    icon: const Icon(Icons.menu_book_outlined),
                    label: const Text('Khata Ledger'),
                  ),
                  TextButton.icon(
                    onPressed: _showPrinterSetupDialog,
                    icon: const Icon(Icons.settings_ethernet_outlined),
                    label: Text(context.tr('printer_setup')),
                  ),
                  TextButton.icon(
                    onPressed: _openKitchenStaffDialog,
                    icon: const Icon(Icons.kitchen_outlined),
                    label: const Text('Kitchen Staff'),
                  ),
                  TextButton.icon(
                    onPressed: () async {
                      await Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => Scaffold(
                            appBar: AppBar(title: const Text('Waiters Team')),
                            body: const VendorWaitersPage(),
                          ),
                        ),
                      );
                      await _loadWaiters();
                    },
                    icon: const Icon(Icons.badge_outlined),
                    label: const Text('Waiters Team'),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          Wrap(
            spacing: AppSpacing.xs,
            runSpacing: AppSpacing.xs,
            children: [
              for (final df in [
                ('all', 'All Dates'),
                ('today', 'Today'),
                ('yesterday', 'Yesterday'),
                ('tomorrow', 'Tomorrow'),
              ])
                ChoiceChip(
                  label: Text(df.$2),
                  selected: _dateFilter == df.$1,
                  onSelected: (_) {
                    setState(() => _dateFilter = df.$1);
                    _loadOrders(initial: true);
                  },
                ),
              ActionChip(
                avatar: const Icon(Icons.calendar_today, size: 16),
                label: Text(
                  _dateFilter == 'custom' && _customDate != null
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
                    _dateFilter = 'custom';
                    _customDate = picked;
                  });
                  await _loadOrders(initial: true);
                },
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.xs),
          Wrap(
            spacing: AppSpacing.xs,
            children: [
              for (final st in [
                null,
                'PENDING',
                'PREPARING',
                'READY',
                'SERVED',
                'PAID',
              ])
                ChoiceChip(
                  label: Text(st ?? 'All Orders'),
                  selected: _statusFilter == st,
                  onSelected: (_) {
                    setState(() => _statusFilter = st);
                    _loadOrders(initial: true);
                  },
                ),
              if (_isWaiter)
                Chip(
                  avatar: const Icon(
                    Icons.person_pin_circle_outlined,
                    size: 16,
                    color: AppColors.primary,
                  ),
                  label: const Text(
                    'My Assigned Orders Only',
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          Expanded(
            child: _isLoading
                ? const AppLoadingIndicator(message: 'Loading kitchen orders...')
                : _error != null
                ? AppEmptyState(
                    icon: Icons.error_outline,
                    title: 'Failed to load orders',
                    message: _error!,
                    actionLabel: 'Retry',
                    onAction: () => _loadOrders(initial: true),
                  )
                : _orders.isEmpty
                ? const AppEmptyState(
                    icon: Icons.kitchen_outlined,
                    title: 'No orders yet',
                    message:
                        'Incoming Starter & Lunch orders will trigger AI voice & KOT print here.',
                  )
                : RefreshIndicator(
                    onRefresh: () => _loadOrders(initial: true),
                    child: _buildSectionedOrdersList(),
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildSectionedOrdersList() {
    final visibleOrders = _isWaiter && widget.currentUserId != null
        ? _orders.where((o) {
            final w = o['waiter'] as Map<String, dynamic>?;
            return w?['userId']?.toString() == widget.currentUserId;
          }).toList()
        : _orders;

    if (visibleOrders.isEmpty) {
      return const AppEmptyState(
        icon: Icons.assignment_ind_outlined,
        title: 'No matching orders',
        message: 'No orders currently match this filter.',
      );
    }

    if (_statusFilter != null) {
      return ListView.separated(
        itemCount: visibleOrders.length,
        separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.sm),
        itemBuilder: (context, index) => _buildOrderCard(visibleOrders[index]),
      );
    }

    final kitchenQueue = visibleOrders.where((o) {
      final s = (o['status']?.toString() ?? 'PENDING').toUpperCase();
      return s == 'PENDING' || s == 'ACCEPTED' || s == 'PREPARING';
    }).toList();
    final readyServed = visibleOrders.where((o) {
      final s = (o['status']?.toString() ?? '').toUpperCase();
      return s == 'READY' || s == 'SERVED' || s == 'PAYMENT_PENDING';
    }).toList();
    final completedPaid = visibleOrders.where((o) {
      final s = (o['status']?.toString() ?? '').toUpperCase();
      return s == 'PAID' || s == 'CANCELLED' || s == 'REJECTED';
    }).toList();

    return ListView(
      children: [
        if (kitchenQueue.isNotEmpty) ...[
          _OrderSectionHeader(
            title: 'Kitchen Queue (New & Preparing)',
            count: kitchenQueue.length,
            icon: Icons.soup_kitchen_rounded,
            color: const Color(0xFF2563EB),
          ),
          ...kitchenQueue.map(
            (o) => Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.sm),
              child: _buildOrderCard(o),
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
        ],
        if (readyServed.isNotEmpty) ...[
          _OrderSectionHeader(
            title: 'Ready & Served (Awaiting Payment)',
            count: readyServed.length,
            icon: Icons.room_service_rounded,
            color: const Color(0xFFD97706),
          ),
          ...readyServed.map(
            (o) => Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.sm),
              child: _buildOrderCard(o),
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
        ],
        if (completedPaid.isNotEmpty) ...[
          _OrderSectionHeader(
            title: 'Completed & Paid',
            count: completedPaid.length,
            icon: Icons.verified_rounded,
            color: const Color(0xFF16A34A),
          ),
          ...completedPaid.map(
            (o) => Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.sm),
              child: _buildOrderCard(o),
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildOrderCard(Map<String, dynamic> o) {
    final status = (o['status'] as String?) ?? 'PENDING';
    final isPaid = status == 'PAID';
    final isTakeaway = o['isTakeaway'] == true;
    final paymentSplit = o['paymentSplit'] as Map<String, dynamic>?;
    final table = o['table'] as Map<String, dynamic>?;
    final waiterMap = o['waiter'] as Map<String, dynamic>?;
    final assignedWaiterUserId = waiterMap?['userId']?.toString();
    final assignedWaiterName = waiterMap?['name']?.toString();
    final isAssignedToMe =
        widget.currentUserId != null &&
        assignedWaiterUserId == widget.currentUserId;
    final nextStatus = _nextActionStatus(status);
    final bool canAdvanceStatus = switch (nextStatus) {
      null => false,
      'ACCEPTED' => _isKitchen || _isVendor,
      'PREPARING' || 'READY' =>
        _isKitchen || (_isVendor && !_hasKitchenLogin),
      'SERVED' =>
        (_isWaiter && isAssignedToMe) ||
        (_isVendor && assignedWaiterUserId == null),
      'PAYMENT_PENDING' =>
        _isVendor ||
        (_isWaiter && (assignedWaiterUserId == null || isAssignedToMe)),
      _ => false,
    };
    final bool canSettlePayment =
        !isPaid &&
        (_isVendor ||
            (_isWaiter && (assignedWaiterUserId == null || isAssignedToMe))) &&
        (status == 'SERVED' ||
            status == 'READY' ||
            status == 'PAYMENT_PENDING' ||
            status == 'ACCEPTED' ||
            status == 'PREPARING');
    String? roleLockHint;
    if (!canAdvanceStatus &&
        nextStatus != null &&
        !isPaid &&
        status != 'CANCELLED' &&
        status != 'REJECTED') {
      if (nextStatus == 'ACCEPTED' ||
          nextStatus == 'PREPARING' ||
          nextStatus == 'READY') {
        roleLockHint = 'Only Kitchen Staff marks Preparing / Ready';
      } else if (nextStatus == 'SERVED') {
        roleLockHint = assignedWaiterName != null
            ? 'Only assigned waiter ($assignedWaiterName) can mark Served'
            : 'Assign a waiter so they can mark Served';
      }
    }
    final items = (o['items'] as List<dynamic>? ?? [])
        .whereType<Map<String, dynamic>>()
        .toList();
    final isCancelledOrder = status == 'CANCELLED' || status == 'REJECTED';
    final isActiveOrder = !isPaid && !isCancelledOrder;

    final Color cardBorderColor = isPaid
        ? const Color(0xFF059669)
        : isActiveOrder
        ? const Color(0xFF2563EB)
        : const Color(0xFFDC2626);

    final List<Color> stripGradient = isPaid
        ? const [Color(0xFF065F46), Color(0xFF059669), Color(0xFF10B981)]
        : isActiveOrder
        ? const [Color(0xFF1D4ED8), Color(0xFF2563EB), Color(0xFF3B82F6)]
        : const [Color(0xFF991B1B), Color(0xFFDC2626), Color(0xFFEF4444)];

    final List<Color> cardGradientColors = isPaid
        ? const [Color(0xFFFFFFFF), Color(0xFFD1FAE5)]
        : isActiveOrder
        ? const [Color(0xFFFFFFFF), Color(0xFFDBEAFE)]
        : const [Color(0xFFFFFFFF), Color(0xFFFEE2E2)];

    return AppCard(
      padding: EdgeInsets.zero,
      borderColor: cardBorderColor,
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: cardGradientColors,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            decoration: BoxDecoration(
              gradient: LinearGradient(colors: stripGradient),
            ),
            child: Row(
              children: [
                Icon(
                  isPaid
                      ? Icons.verified_rounded
                      : isActiveOrder
                      ? Icons.local_fire_department_rounded
                      : Icons.cancel_outlined,
                  size: 16,
                  color: Colors.white,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    isPaid
                        ? 'PAYMENT COMPLETED • PAID'
                        : isActiveOrder
                        ? 'ACTIVE ORDER • $status'
                        : 'ORDER $status',
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w800,
                      fontSize: 12,
                      letterSpacing: 0.4,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.2),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    isPaid ? 'PAID' : status,
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w800,
                      fontSize: 11,
                    ),
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(AppSpacing.md),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        '${isTakeaway ? 'Takeaway / Parcel' : 'Table ${table?['tableNumber'] ?? '-'}'} • #${o['orderNumber'] ?? o['id']}',
                        style: Theme.of(context).textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    if (isAssignedToMe) ...[
                      const AppStatusBadge(
                        label: 'YOUR TABLE',
                        tone: AppStatusTone.success,
                      ),
                      const SizedBox(width: AppSpacing.xs),
                    ],
                    if (isTakeaway) ...[
                      const AppStatusBadge(
                        label: 'TAKEAWAY',
                        tone: AppStatusTone.info,
                      ),
                      const SizedBox(width: AppSpacing.xs),
                    ],
                    if (o['isCredit'] == true ||
                        o['paymentMethod'] == 'KHATA') ...[
                      const AppStatusBadge(
                        label: 'KHATA (UDHAR)',
                        tone: AppStatusTone.warning,
                      ),
                      const SizedBox(width: AppSpacing.xs),
                    ],
                    AppStatusBadge(
                      label: isPaid ? 'PAID' : 'UNPAID',
                      tone: isPaid ? AppStatusTone.error : AppStatusTone.success,
                    ),
                  ],
                ),
            const SizedBox(height: 6),
            Row(
              children: [
                if (extractOrderTimestamp(o) != null) ...[
                  OrderDateTimeBadge(
                    timestamp: extractOrderTimestamp(o),
                    compact: true,
                  ),
                  const SizedBox(width: 8),
                ],
                Expanded(
                  child: Text(
                    _isWaiter
                        ? '${o['customerName'] ?? 'Guest'}'
                              '${o['customerPhone'] != null ? ' • ${o['customerPhone']}' : ''}'
                        : 'Total: ₹${o['totalAmount'] ?? '0.00'}'
                              '${o['customerName'] != null ? ' • ${o['customerName']} (${o['customerPhone'] ?? ''})' : ''}',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ),
              ],
            ),
            if (_buildPrepTimerBadge(o) != null) ...[
              const SizedBox(height: 6),
              _buildPrepTimerBadge(o)!,
            ],
            if (o['waiter'] is Map<String, dynamic>) ...[
              const SizedBox(height: 8),
              _buildAssignedWaiterRow(o['waiter'] as Map<String, dynamic>),
            ],
            if (!_isWaiter && paymentSplit != null) ...[
              const SizedBox(height: 6),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  color: const Color(0xFFECFDF5),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: const Color(0xFFA7F3D0)),
                ),
                child: Text(
                  'Split Pay: Cash ₹${paymentSplit['cashAmount'] ?? 0} • UPI ₹${paymentSplit['upiAmount'] ?? 0}'
                  '${((paymentSplit['splitCount'] as num?)?.toInt() ?? 1) > 1 ? ' (÷ ${paymentSplit['splitCount']} guests = ₹${paymentSplit['perPersonAmount'] ?? 0} each)' : ''}',
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF047857),
                  ),
                ),
              ),
            ],
            if (items.isNotEmpty) ...[
              const SizedBox(height: 8),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: const Color(0xFFF8FAFC),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: const Color(0xFFE2E8F0)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: items.map((item) {
                    final rawName =
                        item['productName']?.toString() ?? 'Dish';
                    final match =
                        RegExp(r'^(.*)\s\(([^)]+)\)$').firstMatch(rawName);
                    final dishName = match != null ? match.group(1)! : rawName;
                    final dishLocal =
                        item['productNameLocal']?.toString().trim();
                    final cookingNote =
                        item['specialInstructions']?.toString().trim();
                    final selectedVar =
                        item['selectedVariant'] as Map<String, dynamic>?;
                    final portionLabel =
                        selectedVar?['name']?.toString() ?? match?.group(2);
                    final qty = item['quantity'] ?? 1;
                    final lineTotal = item['lineTotal'] ?? '';
                    return Padding(
                      padding: const EdgeInsets.symmetric(vertical: 2),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Wrap(
                                  crossAxisAlignment: WrapCrossAlignment.center,
                                  spacing: 6,
                                  children: [
                                    Text(
                                      '$qty × $dishName',
                                      style: Theme.of(context)
                                          .textTheme
                                          .bodySmall
                                          ?.copyWith(fontWeight: FontWeight.w700),
                                    ),
                                    if (dishLocal != null &&
                                        dishLocal.isNotEmpty)
                                      Text(
                                        '($dishLocal)',
                                        style: Theme.of(context)
                                            .textTheme
                                            .bodySmall
                                            ?.copyWith(
                                              color: AppColors.textSecondary,
                                              fontWeight: FontWeight.w600,
                                            ),
                                      ),
                                    if (portionLabel != null &&
                                        portionLabel.isNotEmpty)
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 6,
                                          vertical: 1.5,
                                        ),
                                        decoration: BoxDecoration(
                                          color: portionLabel
                                                  .toLowerCase()
                                                  .contains('half')
                                              ? const Color(0xFFFFEDD5)
                                              : const Color(0xFFDBEAFE),
                                          borderRadius: BorderRadius.circular(6),
                                        ),
                                        child: Text(
                                          portionLabel.toUpperCase(),
                                          style: TextStyle(
                                            fontSize: 10,
                                            fontWeight: FontWeight.w800,
                                            color: portionLabel
                                                    .toLowerCase()
                                                    .contains('half')
                                                ? const Color(0xFFC2410C)
                                                : const Color(0xFF1D4ED8),
                                          ),
                                        ),
                                      ),
                                  ],
                                ),
                                if (cookingNote != null &&
                                    cookingNote.isNotEmpty) ...[
                                  const SizedBox(height: 2),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 6,
                                      vertical: 2,
                                    ),
                                    decoration: BoxDecoration(
                                      color: const Color(0xFFFFFBEB),
                                      borderRadius: BorderRadius.circular(5),
                                      border: Border.all(
                                        color: const Color(0xFFFCD34D),
                                      ),
                                    ),
                                    child: Text(
                                      'Note: $cookingNote',
                                      style: const TextStyle(
                                        fontSize: 10.5,
                                        fontWeight: FontWeight.w700,
                                        color: Color(0xFF92400E),
                                      ),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                          if (!_isWaiter && lineTotal.toString().isNotEmpty)
                            Text(
                              '₹$lineTotal',
                              style: Theme.of(context)
                                  .textTheme
                                  .bodySmall
                                  ?.copyWith(fontWeight: FontWeight.w700),
                            ),
                          if (_isVendor &&
                              !isPaid &&
                              status != 'CANCELLED' &&
                              status != 'REJECTED') ...[
                            const SizedBox(width: 6),
                            Tooltip(
                              message: 'Return / Reduce Qty',
                              child: InkWell(
                                borderRadius: BorderRadius.circular(8),
                                onTap: () => _showAdjustOrderItemDialog(
                                  o,
                                  item,
                                  items.length,
                                ),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 6,
                                    vertical: 3,
                                  ),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFFFEE2E2),
                                    borderRadius: BorderRadius.circular(6),
                                    border: Border.all(
                                      color: const Color(0xFFFCA5A5),
                                    ),
                                  ),
                                  child: const Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(
                                        Icons.remove_circle_outline_rounded,
                                        size: 13,
                                        color: Color(0xFFB91C1C),
                                      ),
                                      SizedBox(width: 2),
                                      Text(
                                        'Return',
                                        style: TextStyle(
                                          fontSize: 10,
                                          fontWeight: FontWeight.w800,
                                          color: Color(0xFFB91C1C),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    );
                  }).toList(),
                ),
              ),
            ],
            const SizedBox(height: AppSpacing.sm),
            Wrap(
              spacing: AppSpacing.xs,
              runSpacing: AppSpacing.xs,
              children: [
                if (_isVendor &&
                    status != 'CANCELLED' &&
                    status != 'REJECTED')
                  AppButton(
                    label: o['waiter'] != null
                        ? 'Change Waiter'
                        : 'Assign Waiter',
                    svgAsset: AppSvgAssets.navProfile,
                    variant: AppButtonVariant.secondary,
                    fullWidth: false,
                    onPressed: () => _assignWaiterToOrder(o),
                  ),
                if (_isVendor &&
                    !isPaid &&
                    !isTakeaway &&
                    status != 'CANCELLED' &&
                    status != 'REJECTED')
                  AppButton(
                    label: 'Transfer Table',
                    svgAsset: AppSvgAssets.transfer,
                    variant: AppButtonVariant.secondary,
                    fullWidth: false,
                    onPressed: () => _transferTableDialog(o),
                  ),
                AppButton(
                  label: 'Print KOT',
                  svgAsset: AppSvgAssets.print,
                  variant: AppButtonVariant.secondary,
                  fullWidth: false,
                  onPressed: () => _printKot(o['id'].toString()),
                ),
                AppButton(
                  label: 'Direct Thermal Print',
                  svgAsset: AppSvgAssets.print,
                  variant: AppButtonVariant.secondary,
                  fullWidth: false,
                  onPressed: () => _sendToThermalPrinter(o['id'].toString()),
                ),
                AppButton(
                  label: 'WhatsApp Kitchen',
                  svgAsset: AppSvgAssets.whatsapp,
                  variant: AppButtonVariant.secondary,
                  fullWidth: false,
                  onPressed: () => _sendOrderToKitchenWhatsApp(o),
                ),
                if (status == 'PENDING' ||
                    status == 'ACCEPTED' ||
                    status == 'PREPARING')
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.primaryContainer,
                      borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
                      border: Border.all(color: const Color(0xFFBFDBFE)),
                    ),
                    child: Wrap(
                      spacing: 6,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        const Icon(
                          Icons.timer_outlined,
                          size: 16,
                          color: AppColors.primary,
                        ),
                        Text(
                          'ETA: ${(o['estimatedPrepMinutes'] as num?)?.toInt() ?? 10}'
                          '${((o['extraPrepMinutes'] as num?)?.toInt() ?? 0) > 0 ? '+${o['extraPrepMinutes']}' : ''}m',
                          style: const TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 12,
                            color: AppColors.primary,
                          ),
                        ),
                        for (final mins in [5, 10, 15])
                          InkWell(
                            onTap: () => _addExtraPrepTime(o, mins),
                            borderRadius: BorderRadius.circular(6),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 7,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color: AppColors.surface,
                                borderRadius: BorderRadius.circular(6),
                                border: Border.all(color: AppColors.border),
                              ),
                              child: Text(
                                '+${mins}m',
                                style: const TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.textPrimary,
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                if (_isVendor) ...[
                  AppButton(
                    label: 'View Bill',
                    svgAsset: AppSvgAssets.view,
                    variant: AppButtonVariant.secondary,
                    fullWidth: false,
                    onPressed: () => RoyalBillService.showBillDialog(
                      context,
                      hotel: _hotelProfile ??
                          const BillHotelProfile(name: 'Hotel'),
                      order: BillOrderData.fromVendorOrderJson(o),
                    ),
                  ),
                  AppButton(
                    label: 'Download Bill',
                    svgAsset: AppSvgAssets.download,
                    variant: AppButtonVariant.secondary,
                    fullWidth: false,
                    onPressed: () => RoyalBillService.downloadBill(
                      context,
                      hotel: _hotelProfile ??
                          const BillHotelProfile(name: 'Hotel'),
                      order: BillOrderData.fromVendorOrderJson(o),
                    ),
                  ),
                  AppButton(
                    label: 'WhatsApp Bill',
                    svgAsset: AppSvgAssets.whatsapp,
                    variant: AppButtonVariant.secondary,
                    fullWidth: false,
                    onPressed: () => _sendBillToCustomerWhatsApp(o),
                  ),
                ],
                if (_isVendor &&
                    !isPaid &&
                    status != 'CANCELLED' &&
                    status != 'REJECTED') ...[
                  AppButton(
                    label: 'Add Item to Bill',
                    svgAsset: AppSvgAssets.add,
                    variant: AppButtonVariant.secondary,
                    fullWidth: false,
                    onPressed: () => _showAddItemToOrderDialog(o),
                  ),
                  AppButton(
                    label: 'Merge Bill',
                    svgAsset: AppSvgAssets.transfer,
                    variant: AppButtonVariant.secondary,
                    fullWidth: false,
                    onPressed: () => _showMergeBillDialog(o),
                  ),
                ],
                if (nextStatus != null && canAdvanceStatus)
                  AppButton(
                    label: 'Mark $nextStatus',
                    fullWidth: false,
                    onPressed: () => _updateStatus(
                      o['id'].toString(),
                      nextStatus,
                      order: o,
                    ),
                  ),
                if (roleLockHint != null)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFEF3C7),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: const Color(0xFFF59E0B).withValues(alpha: 0.4),
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.lock_outline_rounded,
                          size: 15,
                          color: Color(0xFFB45309),
                        ),
                        const SizedBox(width: 6),
                        Text(
                          roleLockHint,
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: Color(0xFF92400E),
                          ),
                        ),
                      ],
                    ),
                  ),
                if (canSettlePayment && !_isWaiter) ...[
                  AppButton(
                    label: 'Split Bill & Pay',
                    svgAsset: AppSvgAssets.split,
                    variant: AppButtonVariant.secondary,
                    fullWidth: false,
                    onPressed: () => _splitAndPayDialog(o),
                  ),
                  AppButton(
                    label: 'Mark Khata (Udhar)',
                    icon: Icons.menu_book_rounded,
                    variant: AppButtonVariant.secondary,
                    fullWidth: false,
                    onPressed: () => _showMarkKhataDialog(o),
                  ),
                  AppButton(
                    label: 'Mark Paid (UPI/Cash)',
                    svgAsset: AppSvgAssets.navPayments,
                    fullWidth: false,
                    onPressed: () => _updateStatus(
                      o['id'].toString(),
                      'PAID',
                      order: o,
                    ),
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
        ],
      ),
    );
  }

  Widget? _buildPrepTimerBadge(Map<String, dynamic> o) {
    final status = (o['status']?.toString() ?? '').toUpperCase();
    if (status != 'PENDING' &&
        status != 'ACCEPTED' &&
        status != 'PREPARING') {
      return null;
    }
    final tsRaw = extractOrderTimestamp(o);
    if (tsRaw == null || tsRaw.isEmpty) return null;
    final created = DateTime.tryParse(tsRaw)?.toLocal();
    if (created == null) return null;

    final items = (o['items'] as List<dynamic>? ?? [])
        .whereType<Map<String, dynamic>>();
    int targetMins = 15;
    for (final it in items) {
      final prod = it['product'] as Map<String, dynamic>?;
      final pMins = (prod?['preparationTimeMins'] as num?)?.toInt();
      if (pMins != null && pMins > targetMins) {
        targetMins = pMins;
      }
    }

    final elapsedMins = DateTime.now().difference(created).inMinutes.clamp(0, 999);
    final isDelayed = elapsedMins > targetMins;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: isDelayed ? const Color(0xFFFEE2E2) : const Color(0xFFEFF6FF),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: isDelayed ? const Color(0xFFEF4444) : const Color(0xFF93C5FD),
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            isDelayed ? Icons.warning_amber_rounded : Icons.timer_outlined,
            size: 15,
            color: isDelayed ? const Color(0xFFB91C1C) : const Color(0xFF1D4ED8),
          ),
          const SizedBox(width: 6),
          Text(
            isDelayed
                ? 'DELAYED: ${elapsedMins}m elapsed (Target ${targetMins}m) — Alert Kitchen!'
                : 'Kitchen Timer: ${elapsedMins}m / ${targetMins}m',
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w800,
              color:
                  isDelayed ? const Color(0xFFB91C1C) : const Color(0xFF1E3A8A),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAssignedWaiterRow(Map<String, dynamic> w) {
    final waiter = WaiterMember.fromJson(w);
    final photo = waiter.resolvedPhotoUrl;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFFEFF6FF), Color(0xFFDBEAFE)],
        ),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppColors.primary.withValues(alpha: 0.25)),
      ),
      child: Row(
        children: [
          CircleAvatar(
            radius: 14,
            backgroundColor: AppColors.primary,
            backgroundImage: photo.isNotEmpty ? NetworkImage(photo) : null,
            child: photo.isEmpty
                ? Text(
                    waiter.name.isNotEmpty ? waiter.name[0].toUpperCase() : 'W',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                    ),
                  )
                : null,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              'Waiter: ${waiter.name} • ${waiter.phone}',
              style: const TextStyle(
                fontWeight: FontWeight.w700,
                fontSize: 12.5,
                color: Color(0xFF1E3A8A),
              ),
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }
}

class _WaiterPickCancelled {
  const _WaiterPickCancelled._();
  static const instance = _WaiterPickCancelled._();
}

class _OrderSectionHeader extends StatelessWidget {
  const _OrderSectionHeader({
    required this.title,
    required this.count,
    required this.icon,
    required this.color,
  });

  final String title;
  final int count;
  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8, top: 4),
      child: Row(
        children: [
          Icon(icon, size: 18, color: color),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              title,
              style: Theme.of(context).textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w800,
                color: color,
              ),
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(
              '$count',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: color,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
