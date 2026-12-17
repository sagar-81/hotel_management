import 'dart:async';
import 'package:flutter/material.dart';
import 'package:hotel_management/app/di/injection_container.dart';
import 'package:hotel_management/core/errors/exceptions.dart';
import 'package:hotel_management/core/localization/app_localizations.dart';
import 'package:hotel_management/core/network/api_client.dart';
import 'package:hotel_management/core/network/api_endpoints.dart';
import 'package:hotel_management/core/services/kot_print_service.dart';
import 'package:hotel_management/core/services/realtime_socket_service.dart';
import 'package:hotel_management/core/services/voice_alert_service.dart';
import 'package:hotel_management/core/theme/app_colors.dart';
import 'package:hotel_management/core/theme/app_spacing.dart';
import 'package:hotel_management/core/widgets/app_button.dart';
import 'package:hotel_management/core/widgets/app_card.dart';
import 'package:hotel_management/core/widgets/app_loading_indicator.dart';
import 'package:hotel_management/core/widgets/app_state_view.dart';
import 'package:hotel_management/core/widgets/app_status_badge.dart';
import 'package:hotel_management/core/widgets/app_svg_icon.dart';
import 'package:hotel_management/core/widgets/order_date_time_badge.dart';
import 'package:hotel_management/core/widgets/app_text_field.dart';
import 'package:hotel_management/core/utils/external_launcher.dart';
import 'package:hotel_management/core/utils/input_validators.dart';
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
  bool _hasKitchenLogin = false;
  bool _onlyMyAssigned = false;
  String? _statusFilter;
  String _dateFilter = 'all';
  DateTime? _customDate;

  bool _aiVoiceEnabled = true;
  bool _autoPrintKot = true;
  final Set<String> _announcedOrderIds = {};
  StreamSubscription<Map<String, dynamic>>? _orderSub;
  StreamSubscription<Map<String, dynamic>>? _orderStatusSub;
  StreamSubscription<Map<String, dynamic>>? _orderUpdatedSub;

  @override
  void initState() {
    super.initState();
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
    _loadOrders(initial: true);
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
    _orderSub?.cancel();
    _orderStatusSub?.cancel();
    _orderUpdatedSub?.cancel();
    super.dispose();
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
                final photo = w.resolvedPhotoUrl;
                return Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(14),
                    onTap: () => Navigator.of(ctx).pop(w.id),
                    child: Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: selected
                              ? [const Color(0xFFE0ECFF), const Color(0xFFDBEAFE)]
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
                                  w.phone,
                                  style: Theme.of(ctx).textTheme.bodySmall,
                                ),
                              ],
                            ),
                          ),
                          if (selected)
                            const Icon(
                              Icons.check_circle,
                              color: AppColors.primary,
                            ),
                        ],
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
        buf.writeln('• ${s['quantity']} × ${s['productName']}');
      }
    }
    if (mains.isNotEmpty) {
      buf.writeln('\n🍛 *MAIN COURSE:*');
      for (final m in mains) {
        buf.writeln('• ${m['quantity']} × ${m['productName']}');
      }
    }
    final notes = order['notes']?.toString().trim();
    if (notes != null && notes.isNotEmpty) {
      buf.writeln('\n📝 *Note:* $notes');
    }
    return buf.toString();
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
                if (_isVendor) ...[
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
              if (_isWaiter && widget.currentUserId != null)
                FilterChip(
                  avatar: const Icon(Icons.person_pin_circle_outlined, size: 16),
                  label: const Text('My Assigned Orders'),
                  selected: _onlyMyAssigned,
                  onSelected: (v) => setState(() => _onlyMyAssigned = v),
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
    final visibleOrders = _onlyMyAssigned && widget.currentUserId != null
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
    return AppCard(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.xs),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    '${isTakeaway ? 'Takeaway / Parcel' : 'Table ${table?['tableNumber'] ?? '-'}'} • #${o['orderNumber'] ?? o['id']}',
                    style: Theme.of(context).textTheme.titleSmall,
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
                AppStatusBadge(
                  label: isPaid ? 'PAID' : 'UNPAID',
                  tone: isPaid ? AppStatusTone.success : AppStatusTone.warning,
                ),
                const SizedBox(width: AppSpacing.xs),
                AppStatusBadge(
                  label: status,
                  tone: isPaid || status == 'SERVED'
                      ? AppStatusTone.success
                      : AppStatusTone.info,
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
                    'Total: ₹${o['totalAmount'] ?? '0.00'}'
                    '${o['customerName'] != null ? ' • ${o['customerName']} (${o['customerPhone'] ?? ''})' : ''}',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ),
              ],
            ),
            if (o['waiter'] is Map<String, dynamic>) ...[
              const SizedBox(height: 8),
              _buildAssignedWaiterRow(o['waiter'] as Map<String, dynamic>),
            ],
            if (paymentSplit != null) ...[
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
                            child: Wrap(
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
                          ),
                          if (lineTotal.toString().isNotEmpty)
                            Text(
                              '₹$lineTotal',
                              style: Theme.of(context)
                                  .textTheme
                                  .bodySmall
                                  ?.copyWith(fontWeight: FontWeight.w700),
                            ),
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
                if (!_isKitchen &&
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
                if (!_isKitchen &&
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
                if (!_isKitchen)
                  AppButton(
                    label: 'WhatsApp Bill',
                    svgAsset: AppSvgAssets.whatsapp,
                    variant: AppButtonVariant.secondary,
                    fullWidth: false,
                    onPressed: () => _sendBillToCustomerWhatsApp(o),
                  ),
                if (!_isKitchen &&
                    !isPaid &&
                    status != 'CANCELLED' &&
                    status != 'REJECTED')
                  AppButton(
                    label: 'Add Item to Bill',
                    svgAsset: AppSvgAssets.add,
                    variant: AppButtonVariant.secondary,
                    fullWidth: false,
                    onPressed: () => _showAddItemToOrderDialog(o),
                  ),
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
                if (canSettlePayment) ...[
                  AppButton(
                    label: 'Split Bill & Pay',
                    svgAsset: AppSvgAssets.split,
                    variant: AppButtonVariant.secondary,
                    fullWidth: false,
                    onPressed: () => _splitAndPayDialog(o),
                  ),
                  AppButton(
                    label: 'Mark Paid (UPI/Cash)',
                    svgAsset: AppSvgAssets.navPayments,
                    fullWidth: false,
                    onPressed: () => _updateStatus(o['id'].toString(), 'PAID'),
                  ),
                ],
              ],
            ),
          ],
        ),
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
