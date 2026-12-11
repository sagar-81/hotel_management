import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:hotel_management/app/di/injection_container.dart';
import 'package:hotel_management/app/router/app_routes.dart';
import 'package:hotel_management/features/authentication/presentation/bloc/auth_bloc.dart';
import 'package:hotel_management/features/authentication/presentation/bloc/auth_state.dart';
import 'package:hotel_management/core/localization/app_localizations.dart';
import 'package:hotel_management/core/network/api_client.dart';
import 'package:hotel_management/core/network/api_endpoints.dart';
import 'package:hotel_management/core/services/realtime_socket_service.dart';
import 'package:hotel_management/core/theme/app_colors.dart';
import 'package:hotel_management/core/theme/app_spacing.dart';
import 'package:hotel_management/core/utils/input_validators.dart';
import 'package:hotel_management/core/widgets/app_brand_icon.dart';
import 'package:hotel_management/core/widgets/app_button.dart';
import 'package:hotel_management/core/widgets/order_date_time_badge.dart';
import 'package:hotel_management/core/widgets/app_card.dart';
import 'package:hotel_management/core/widgets/app_loading_indicator.dart';
import 'package:hotel_management/core/widgets/app_state_view.dart';
import 'package:hotel_management/core/widgets/app_status_badge.dart';
import 'package:hotel_management/core/widgets/app_text_field.dart';
import 'package:hotel_management/core/widgets/language_switcher.dart';
import 'package:hotel_management/features/customer/hotel_menu/presentation/widgets/order_progress_card.dart';
import 'package:hotel_management/features/customer/hotel_menu/presentation/widgets/product_detail_sheet.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Scanned Hotel Menu, Starter/Lunch Ordering, Mobile Payment & Hotel History.
/// Works directly on QR scan without requiring login first.
class HotelMenuPage extends StatefulWidget {
  const HotelMenuPage({
    required this.onNavigate,
    super.key,
    this.qrData,
    this.isGuestMode = false,
  });

  final QrDeepLinkData? qrData;
  final ValueChanged<String> onNavigate;
  final bool isGuestMode;

  @override
  State<HotelMenuPage> createState() => _HotelMenuPageState();
}

class _HotelMenuPageState extends State<HotelMenuPage> {
  static const _historyKey = 'hotelflow_recent_hotel_history';
  final ApiClient _api = sl<ApiClient>();

  bool _isLoading = true;
  String? _error;

  Map<String, dynamic> _hotel = {};
  Map<String, dynamic>? _table;
  List<Map<String, dynamic>> _categories = [];
  List<Map<String, dynamic>> _products = [];
  List<Map<String, dynamic>> _faqs = [];
  String _selectedCategoryId = 'ALL';

  // Cart: productId -> { product, qty }
  final Map<String, Map<String, dynamic>> _cart = {};
  final _nameCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final _notesCtrl = TextEditingController();
  final _couponCtrl = TextEditingController();

  String? _appliedCouponCode;
  double _couponDiscount = 0.0;
  bool _applyingCoupon = false;
  String? _couponError;

  Map<String, dynamic>? _activeOrder;
  List<Map<String, dynamic>> _hotelHistory = [];
  StreamSubscription<Map<String, dynamic>>? _stockSub;
  StreamSubscription<Map<String, dynamic>>? _orderStatusSub;

  @override
  void initState() {
    super.initState();
    _stockSub = RealtimeSocketService.stockUpdates.listen(_onStockUpdated);
    _orderStatusSub = RealtimeSocketService.orderStatusUpdated.listen(
      _onOrderStatusUpdated,
    );
    _prefillCustomerDetails();
    _loadMenu();
  }

  @override
  void didUpdateWidget(covariant HotelMenuPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.qrData?.hotelId != widget.qrData?.hotelId ||
        oldWidget.qrData?.tableId != widget.qrData?.tableId ||
        oldWidget.qrData?.publicToken != widget.qrData?.publicToken) {
      setState(() {
        _isLoading = true;
        _error = null;
        _cart.clear();
        _activeOrder = null;
        _selectedCategoryId = 'ALL';
        _appliedCouponCode = null;
        _couponDiscount = 0.0;
      });
      _loadMenu();
    }
  }

  Future<void> _prefillCustomerDetails() async {
    try {
      final authState = context.read<AuthBloc>().state;
      if (authState is AuthAuthenticated) {
        if (_nameCtrl.text.trim().isEmpty &&
            authState.user.fullName.trim().isNotEmpty) {
          _nameCtrl.text = authState.user.fullName.trim();
        }
        final digits = (authState.user.phone ?? '').replaceAll(
          RegExp(r'\D'),
          '',
        );
        if (_phoneCtrl.text.trim().isEmpty && digits.isNotEmpty) {
          _phoneCtrl.text = digits.length > 10
              ? digits.substring(digits.length - 10)
              : digits;
        }
      }
    } catch (_) {}

    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    if (_nameCtrl.text.trim().isEmpty) {
      _nameCtrl.text = prefs.getString('hotelflow_guest_name') ?? '';
    }
    if (_phoneCtrl.text.trim().isEmpty) {
      _phoneCtrl.text = prefs.getString('hotelflow_guest_phone') ?? '';
    }
  }

  @override
  void dispose() {
    _stockSub?.cancel();
    _orderStatusSub?.cancel();
    _nameCtrl.dispose();
    _phoneCtrl.dispose();
    _notesCtrl.dispose();
    _couponCtrl.dispose();
    super.dispose();
  }

  Future<void> _applyCoupon() async {
    final code = _couponCtrl.text.trim().toUpperCase();
    final hotelId = _hotel['id']?.toString();
    if (code.isEmpty || hotelId == null || hotelId.isEmpty) return;

    setState(() {
      _applyingCoupon = true;
      _couponError = null;
    });
    try {
      final res = await _api.post<Map<String, dynamic>>(
        '/public/hotels/$hotelId/coupons/validate',
        data: {'code': code, 'subtotalAmount': _cartTotal},
      );
      final data = res.data?['data'] as Map<String, dynamic>? ?? {};
      if (!mounted) return;
      setState(() {
        _appliedCouponCode = data['code']?.toString() ?? code;
        _couponDiscount =
            double.tryParse(data['discountAmount']?.toString() ?? '0') ?? 0.0;
        _applyingCoupon = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _applyingCoupon = false;
        _appliedCouponCode = null;
        _couponDiscount = 0.0;
        _couponError = e
            .toString()
            .replaceFirst(RegExp(r'^.*message:\s*'), '')
            .replaceAll(')', '');
      });
    }
  }

  void _removeCoupon() {
    setState(() {
      _appliedCouponCode = null;
      _couponDiscount = 0.0;
      _couponError = null;
      _couponCtrl.clear();
    });
  }

  void _onOrderStatusUpdated(Map<String, dynamic> event) {
    final orderId = event['orderId']?.toString();
    final newStatus = event['status']?.toString().toUpperCase();
    if (orderId == null || newStatus == null || !mounted) return;

    var matchedActive = false;
    setState(() {
      if (_activeOrder != null && _activeOrder!['id']?.toString() == orderId) {
        matchedActive = true;
        _activeOrder = {
          ..._activeOrder!,
          'status': newStatus,
          if (event['updatedAt'] != null) 'updatedAt': event['updatedAt'],
        };
      }
      _hotelHistory = _hotelHistory.map((h) {
        if (h['orderId']?.toString() == orderId) {
          return {...h, 'status': newStatus};
        }
        return h;
      }).toList();
    });

    _updateHistoryStatus(orderId, newStatus);

    if (matchedActive) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Order #${_activeOrder?['orderNumber'] ?? ''} is now $newStatus',
          ),
          backgroundColor:
              newStatus == 'PAID' ||
                  newStatus == 'READY' ||
                  newStatus == 'SERVED'
              ? AppColors.success
              : AppColors.primary,
          duration: const Duration(seconds: 3),
        ),
      );
    }
  }

  Future<void> _updateHistoryStatus(String orderId, String newStatus) async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_historyKey);
    if (raw == null || raw.isEmpty) return;
    try {
      final list = (jsonDecode(raw) as List<dynamic>)
          .cast<Map<String, dynamic>>();
      var changed = false;
      final updated = list.map((e) {
        if (e['orderId']?.toString() == orderId) {
          changed = true;
          return {...e, 'status': newStatus};
        }
        return e;
      }).toList();
      if (changed) {
        await prefs.setString(_historyKey, jsonEncode(updated));
      }
    } catch (_) {}
  }

  void _onStockUpdated(Map<String, dynamic> event) {
    final pid = event['productId']?.toString();
    if (pid == null || !mounted) return;
    final idx = _products.indexWhere((p) => p['id']?.toString() == pid);
    if (idx < 0) return;

    setState(() {
      final updated = Map<String, dynamic>.from(_products[idx]);
      updated['stockQuantity'] = event['stockQuantity'];
      updated['isOutOfStock'] = event['isOutOfStock'] == true;
      updated['isAvailable'] = event['isAvailable'] != false;
      _products[idx] = updated;

      final stock = (event['stockQuantity'] as num?)?.toInt();
      final unavailable =
          updated['isOutOfStock'] == true ||
          updated['isAvailable'] == false ||
          (stock != null && stock <= 0);
      if (unavailable && _cart.containsKey(pid)) {
        _cart.remove(pid);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('${updated['name']} just went out of stock!'),
            backgroundColor: AppColors.warning,
          ),
        );
      } else if (stock != null && _cart.containsKey(pid)) {
        final curQty = (_cart[pid]?['qty'] as int?) ?? 0;
        if (curQty > stock) {
          _cart[pid]!['qty'] = stock;
        }
      }
    });
  }

  Future<void> _loadMenu() async {
    final qr = widget.qrData;
    if (qr == null) {
      setState(() {
        _isLoading = false;
        _error = 'Scan a table QR code first to view that hotel\'s menu.';
      });
      return;
    }

    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      Map<String, dynamic> data;
      final token = qr.publicToken?.trim();
      if (token != null && token.isNotEmpty) {
        final res = await _api.get<Map<String, dynamic>>(
          '${ApiEndpoints.publicQr}/$token',
        );
        data = res.data?['data'] as Map<String, dynamic>? ?? {};
      } else if (qr.hotelId.length >= 16 && qr.tableId == 'qr') {
        final res = await _api.get<Map<String, dynamic>>(
          '${ApiEndpoints.publicQr}/${qr.hotelId}',
        );
        data = res.data?['data'] as Map<String, dynamic>? ?? {};
      } else {
        final res = await _api.get<Map<String, dynamic>>(
          '${ApiEndpoints.publicHotels}/${qr.hotelId}/menu',
        );
        data = res.data?['data'] as Map<String, dynamic>? ?? {};
      }

      final hotel = data['hotel'] as Map<String, dynamic>? ?? {};
      final table = data['table'] as Map<String, dynamic>?;
      final categories = (data['categories'] as List<dynamic>? ?? [])
          .cast<Map<String, dynamic>>();
      final products = (data['products'] as List<dynamic>? ?? [])
          .cast<Map<String, dynamic>>();
      final faqs = (data['faqs'] as List<dynamic>? ?? [])
          .cast<Map<String, dynamic>>();

      await _loadHotelHistory(hotel['slug']?.toString() ?? qr.hotelId);

      if (!mounted) return;
      setState(() {
        _hotel = hotel;
        _table = table;
        _categories = categories;
        _products = products;
        _faqs = faqs;
        _isLoading = false;
      });
      final hotelId = hotel['id']?.toString();
      if (hotelId != null && hotelId.isNotEmpty) {
        await RealtimeSocketService.connect(hotelId: hotelId);
      }
      for (final h in _hotelHistory) {
        final oid = h['orderId']?.toString();
        final st = h['status']?.toString().toUpperCase();
        if (oid != null &&
            oid.isNotEmpty &&
            st != 'PAID' &&
            st != 'CANCELLED') {
          await RealtimeSocketService.joinOrder(oid);
        }
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString();
        _isLoading = false;
      });
    }
  }

  Future<void> _loadHotelHistory(String hotelSlug) async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_historyKey);
    if (raw == null || raw.isEmpty) return;
    try {
      final list = (jsonDecode(raw) as List<dynamic>)
          .cast<Map<String, dynamic>>();
      _hotelHistory = list.where((h) => h['hotelSlug'] == hotelSlug).toList();
    } catch (_) {}
  }

  Future<void> _saveToHistory(Map<String, dynamic> order) async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_historyKey);
    List<Map<String, dynamic>> list = [];
    if (raw != null && raw.isNotEmpty) {
      try {
        list = (jsonDecode(raw) as List<dynamic>).cast<Map<String, dynamic>>();
      } catch (_) {}
    }

    final slug = _hotel['slug']?.toString() ?? widget.qrData?.hotelId ?? '';
    final entry = {
      'orderId': order['id'],
      'orderNumber': order['orderNumber'],
      'hotelSlug': slug,
      'hotelName': _hotel['name'] ?? 'Hotel',
      'currency': _hotel['currency'] ?? 'INR',
      'tableLabel': _table?['tableNumber'] != null
          ? 'Table ${_table!['tableNumber']}'
          : 'Table ${widget.qrData?.tableId ?? ''}',
      'totalAmount': order['totalAmount'] ?? '0.00',
      'status': order['status'] ?? 'PENDING',
      'createdAt':
          extractOrderTimestamp(order) ??
          DateTime.now().toUtc().toIso8601String(),
      'qrRoute': widget.qrData != null
          ? '/qr/${widget.qrData!.hotelId}/${widget.qrData!.tableId}'
          : '',
    };

    list.removeWhere((e) => e['orderId'] == entry['orderId']);
    list.insert(0, entry);
    if (list.length > 25) list = list.take(25).toList();
    await prefs.setString(_historyKey, jsonEncode(list));
    await _loadHotelHistory(slug);
  }

  int get _cartCount =>
      _cart.values.fold(0, (sum, e) => sum + ((e['qty'] as int?) ?? 0));

  double get _cartTotal => _cart.values.fold(0.0, (sum, e) {
    final p = e['product'] as Map<String, dynamic>;
    final price = double.tryParse(p['price']?.toString() ?? '0') ?? 0;
    final qty = (e['qty'] as int?) ?? 0;
    return sum + (price * qty);
  });

  void _openProductDetail(Map<String, dynamic> product) {
    final id = product['id'].toString();
    final currentQty = (_cart[id]?['qty'] as int?) ?? 0;
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => ProductDetailSheet(
        product: product,
        currency: (_hotel['currency'] as String?) ?? 'INR',
        initialQty: currentQty,
        onAddToCart: (qty, variant) {
          setState(() {
            _cart[id] = {'product': product, 'qty': qty, 'variant': ?variant};
          });
        },
      ),
    );
  }

  void _addToCart(Map<String, dynamic> product) {
    final id = product['id'].toString();
    setState(() {
      final existing = _cart[id];
      if (existing != null) {
        existing['qty'] = ((existing['qty'] as int?) ?? 1) + 1;
      } else {
        _cart[id] = {'product': product, 'qty': 1};
      }
    });
  }

  void _removeFromCart(String id) {
    setState(() {
      final existing = _cart[id];
      if (existing == null) return;
      final qty = (existing['qty'] as int?) ?? 1;
      if (qty <= 1) {
        _cart.remove(id);
      } else {
        existing['qty'] = qty - 1;
      }
    });
  }

  Future<void> _placeOrder() async {
    if (_cart.isEmpty) return;
    final name = _nameCtrl.text.trim();
    final phone = _phoneCtrl.text.trim();
    if (name.length < 2) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Please enter your Name.')));
      return;
    }
    if (!AppInputValidators.isValidPhone10(phone)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please enter a valid 10-digit Mobile Number.'),
        ),
      );
      return;
    }

    try {
      final payload = <String, dynamic>{
        if (_table?['publicToken'] != null)
          'qrToken': _table!['publicToken']
        else if (widget.qrData?.publicToken != null &&
            widget.qrData!.publicToken!.isNotEmpty)
          'qrToken': widget.qrData!.publicToken
        else if (widget.qrData != null && widget.qrData!.tableId == 'qr')
          'qrToken': widget.qrData!.hotelId
        else ...{
          'hotelSlug': _hotel['slug'] ?? widget.qrData?.hotelId,
          if (widget.qrData?.tableId != null) 'tableId': widget.qrData!.tableId,
        },
        'guestName': name,
        'guestPhone': phone,
        if (_appliedCouponCode != null && _appliedCouponCode!.isNotEmpty)
          'couponCode': _appliedCouponCode,
        if (_notesCtrl.text.trim().isNotEmpty) 'notes': _notesCtrl.text.trim(),
        'items': _cart.values
            .map(
              (e) => {
                'productId': (e['product'] as Map<String, dynamic>)['id'],
                'quantity': e['qty'],
              },
            )
            .toList(),
      };

      final res = await _api.post<Map<String, dynamic>>(
        ApiEndpoints.customerOrders,
        data: payload,
      );
      final data = res.data?['data'] as Map<String, dynamic>? ?? {};
      final order = data['order'] as Map<String, dynamic>? ?? data;

      await _saveToHistory(order);
      final newOrderId = order['id']?.toString();
      if (newOrderId != null && newOrderId.isNotEmpty) {
        await RealtimeSocketService.joinOrder(newOrderId);
      }
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('hotelflow_guest_name', name);
      await prefs.setString('hotelflow_guest_phone', phone);

      if (!mounted) return;
      setState(() {
        _activeOrder = order;
        _cart.clear();
        _appliedCouponCode = null;
        _couponDiscount = 0.0;
        _couponError = null;
        _couponCtrl.clear();
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Order #${order['orderNumber'] ?? ''} sent to kitchen!',
          ),
          backgroundColor: AppColors.success,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Order failed: $e'),
          backgroundColor: AppColors.error,
        ),
      );
    }
  }

  Future<void> _payOrderFromMobile(Map<String, dynamic> order) async {
    final paymentMode = (_hotel['paymentMode'] as String?) ?? 'DIRECT_UPI';
    final upiId = (_hotel['upiId'] as String?)?.trim() ?? '';
    if (paymentMode == 'DIRECT_UPI' && upiId.isNotEmpty) {
      final payee = Uri.encodeComponent(
        (_hotel['upiPayeeName'] as String?)?.trim().isNotEmpty == true
            ? _hotel['upiPayeeName'].toString()
            : (_hotel['name']?.toString() ?? 'HotelFlow'),
      );
      final amount = order['totalAmount']?.toString() ?? '0.00';
      final note = Uri.encodeComponent('Order ${order['orderNumber'] ?? ''}');
      final upiUrl = 'upi://pay?pa=$upiId&pn=$payee&am=$amount&cu=INR&tn=$note';

      await showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Pay via UPI (0% Fee)'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Pay directly to ${_hotel['name'] ?? 'Hotel'} with 0% gateway fee:',
              ),
              const SizedBox(height: 8),
              SelectableText('UPI ID: $upiId'),
              SelectableText('Amount: ₹$amount'),
              const SizedBox(height: 8),
              SelectableText(
                upiUrl,
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () async {
                await Clipboard.setData(ClipboardData(text: upiId));
                if (ctx.mounted) {
                  ScaffoldMessenger.of(ctx).showSnackBar(
                    const SnackBar(content: Text('UPI ID copied!')),
                  );
                }
              },
              child: const Text('Copy UPI ID'),
            ),
            AppButton(
              label: 'Copy UPI Pay Link',
              fullWidth: false,
              onPressed: () async {
                final navigator = Navigator.of(ctx);
                final messenger = ScaffoldMessenger.of(ctx);
                await Clipboard.setData(ClipboardData(text: upiUrl));
                if (!ctx.mounted) return;
                navigator.pop();
                messenger.showSnackBar(
                  const SnackBar(
                    content: Text(
                      'UPI link copied! Open GPay/PhonePe/Paytm to pay, then cashier marks Paid.',
                    ),
                  ),
                );
              },
            ),
          ],
        ),
      );
      return;
    }

    try {
      await _api.post<Map<String, dynamic>>(
        ApiEndpoints.customerPayments,
        data: {'orderId': order['id'], 'paymentMethod': 'ONLINE_RAZORPAY'},
      );
      final updated = Map<String, dynamic>.from(order)..['status'] = 'PAID';
      await _saveToHistory(updated);
      if (!mounted) return;
      setState(() => _activeOrder = updated);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Payment submitted! Admin & Vendor notified.'),
          backgroundColor: AppColors.success,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Payment error: $e'),
          backgroundColor: AppColors.error,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final content = _buildBody(context);
    if (Scaffold.maybeOf(context) != null) return content;

    return Scaffold(
      appBar: AppBar(
        leadingWidth: widget.isGuestMode ? 52 : null,
        leading: widget.isGuestMode
            ? const Padding(
                padding: EdgeInsets.only(left: AppSpacing.sm),
                child: Center(child: AppBrandIcon(size: 32)),
              )
            : IconButton(
                tooltip: 'Back to Scanner',
                icon: const Icon(Icons.arrow_back),
                onPressed: () => widget.onNavigate(AppRoutes.customerHome),
              ),
        title: Text(_hotel['name']?.toString() ?? 'Scanned Hotel Menu'),
        actions: [
          const Padding(
            padding: EdgeInsets.only(right: AppSpacing.xs),
            child: Center(child: LanguageSwitcher()),
          ),
          if (widget.isGuestMode)
            TextButton(
              onPressed: () => widget.onNavigate(AppRoutes.login),
              child: Text(context.tr('sign_in')),
            ),
        ],
      ),
      body: content,
    );
  }

  Widget _buildBody(BuildContext context) {
    if (_isLoading) {
      return const AppLoadingIndicator(
        message: 'Loading scanned hotel menu...',
      );
    }
    if (_error != null) {
      return AppEmptyState(
        icon: Icons.qr_code_scanner_outlined,
        title: 'Scan a Table QR Code',
        message: _error!,
        actionLabel: 'Back to Scanner',
        onAction: () => widget.onNavigate(
          widget.isGuestMode ? AppRoutes.login : AppRoutes.customerHome,
        ),
      );
    }

    final currency = (_hotel['currency'] as String?) ?? 'INR';
    final starters = _products
        .where((p) => p['mealCourse'] == 'STARTER')
        .toList();
    final mains = _products.where((p) => p['mealCourse'] != 'STARTER').toList();

    final visibleProducts = _selectedCategoryId == 'ALL'
        ? _products
        : _products
              .where((p) => p['categoryId']?.toString() == _selectedCategoryId)
              .toList();

    final bannerHeight = (MediaQuery.sizeOf(context).height * 0.25).clamp(
      190.0,
      250.0,
    );
    final logoUrl = _hotel['logoUrl']?.toString();
    final ownerName = _hotel['ownerName']?.toString();
    final contactPhone = (_hotel['contactPhone'] ?? _hotel['ownerMobile'])
        ?.toString();

    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            width: double.infinity,
            constraints: BoxConstraints(minHeight: bannerHeight),
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.lg,
              AppSpacing.lg,
              AppSpacing.lg,
              AppSpacing.lg,
            ),
            decoration: const BoxDecoration(
              gradient: AppColors.primaryGradient,
              borderRadius: BorderRadius.only(
                bottomLeft: Radius.circular(36),
                bottomRight: Radius.circular(36),
              ),
              boxShadow: [
                BoxShadow(
                  color: Color(0x382447FF),
                  blurRadius: 28,
                  offset: Offset(0, 12),
                ),
              ],
            ),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 1080),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 68,
                          height: 68,
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(20),
                            boxShadow: const [
                              BoxShadow(
                                color: Color(0x240F172A),
                                blurRadius: 12,
                                offset: Offset(0, 4),
                              ),
                            ],
                          ),
                          clipBehavior: Clip.antiAlias,
                          child: logoUrl != null && logoUrl.isNotEmpty
                              ? Image.network(
                                  logoUrl,
                                  fit: BoxFit.cover,
                                  errorBuilder: (_, _, _) => const Center(
                                    child: AppBrandIcon(size: 48),
                                  ),
                                )
                              : const Center(child: AppBrandIcon(size: 48)),
                        ),
                        const SizedBox(width: AppSpacing.md),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                _hotel['name']?.toString() ?? 'Hotel Menu',
                                style: Theme.of(context).textTheme.headlineSmall
                                    ?.copyWith(
                                      color: Colors.white,
                                      fontWeight: FontWeight.w700,
                                    ),
                              ),
                              if (ownerName != null && ownerName.isNotEmpty)
                                Padding(
                                  padding: const EdgeInsets.only(top: 3),
                                  child: Row(
                                    children: [
                                      Icon(
                                        Icons.person_outline,
                                        size: 15,
                                        color: Colors.white.withValues(
                                          alpha: 0.9,
                                        ),
                                      ),
                                      const SizedBox(width: 4),
                                      Flexible(
                                        child: Text(
                                          ownerName,
                                          style: Theme.of(context)
                                              .textTheme
                                              .bodyMedium
                                              ?.copyWith(
                                                color: Colors.white.withValues(
                                                  alpha: 0.92,
                                                ),
                                              ),
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              if (contactPhone != null &&
                                  contactPhone.isNotEmpty)
                                Padding(
                                  padding: const EdgeInsets.only(top: 2),
                                  child: Row(
                                    children: [
                                      Icon(
                                        Icons.call_outlined,
                                        size: 15,
                                        color: Colors.white.withValues(
                                          alpha: 0.9,
                                        ),
                                      ),
                                      const SizedBox(width: 4),
                                      Text(
                                        contactPhone,
                                        style: Theme.of(context)
                                            .textTheme
                                            .bodyMedium
                                            ?.copyWith(
                                              color: Colors.white.withValues(
                                                alpha: 0.92,
                                              ),
                                            ),
                                      ),
                                    ],
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.md),
                    Wrap(
                      spacing: AppSpacing.xs,
                      runSpacing: AppSpacing.xs,
                      children: [
                        _BannerPill(
                          icon: Icons.table_restaurant_outlined,
                          label:
                              'Table ${_table?['tableNumber'] ?? widget.qrData?.tableId ?? '-'}',
                        ),
                        _BannerPill(
                          icon: Icons.restaurant_menu,
                          label:
                              '${starters.length} ${context.tr('starter')} • ${mains.length} ${context.tr('lunch_main')}',
                        ),
                        _BannerPill(
                          icon: Icons.verified_outlined,
                          label: context.tr('no_login_needed'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
          Padding(
            padding: AppSpacing.pagePaddingMobile,
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 1080),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (_activeOrder != null) ...[
                      const SizedBox(height: AppSpacing.md),
                      OrderProgressCard(
                        order: _activeOrder!,
                        currency: currency,
                        onPayNow: () => _payOrderFromMobile(_activeOrder!),
                      ),
                    ],
                    const SizedBox(height: AppSpacing.md),
                    Wrap(
                      spacing: AppSpacing.xs,
                      children: [
                        ChoiceChip(
                          label: Text(
                            '${context.tr('all')} (${_products.length})',
                          ),
                          selected: _selectedCategoryId == 'ALL',
                          onSelected: (_) =>
                              setState(() => _selectedCategoryId = 'ALL'),
                        ),
                        for (final cat in _categories)
                          ChoiceChip(
                            label: Text(
                              '${cat['name'] ?? 'Category'} (${_products.where((p) => p['categoryId']?.toString() == cat['id'].toString()).length})',
                            ),
                            selected:
                                _selectedCategoryId == cat['id'].toString(),
                            onSelected: (_) => setState(
                              () => _selectedCategoryId = cat['id'].toString(),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.md),
                    if (visibleProducts.isEmpty)
                      const AppEmptyState(
                        icon: Icons.restaurant_menu_outlined,
                        title: 'No dishes in this category',
                        message:
                            'Select another category to view available dishes.',
                      )
                    else
                      LayoutBuilder(
                        builder: (context, constraints) {
                          final w = constraints.maxWidth;
                          final cols = w >= 860
                              ? 3
                              : w >= 420
                              ? 2
                              : 1;
                          return GridView.builder(
                            shrinkWrap: true,
                            physics: const NeverScrollableScrollPhysics(),
                            itemCount: visibleProducts.length,
                            gridDelegate:
                                SliverGridDelegateWithFixedCrossAxisCount(
                                  crossAxisCount: cols,
                                  crossAxisSpacing: AppSpacing.sm,
                                  mainAxisSpacing: AppSpacing.sm,
                                  mainAxisExtent: 274,
                                ),
                            itemBuilder: (context, index) {
                              final p = visibleProducts[index];
                              final id = p['id'].toString();
                              final qty = (_cart[id]?['qty'] as int?) ?? 0;
                              final isStarter = p['mealCourse'] == 'STARTER';
                              final isVeg =
                                  p['dietaryType'] == 'VEG' ||
                                  p['dietaryType'] == 'VEGAN';
                              final stock = (p['stockQuantity'] as num?)
                                  ?.toInt();
                              final isDisabled =
                                  p['isOutOfStock'] == true ||
                                  p['isAvailable'] == false ||
                                  (stock != null && stock <= 0);
                              final canAddMore = stock == null || qty < stock;
                              final rawImgs =
                                  (p['images'] as List<dynamic>? ?? [])
                                      .map((e) => e.toString())
                                      .where((e) => e.isNotEmpty)
                                      .toList();
                              final thumbUrl = rawImgs.isNotEmpty
                                  ? rawImgs.first
                                  : p['imageUrl']?.toString();

                              return AppCard(
                                padding: EdgeInsets.zero,
                                onTap: () => _openProductDetail(p),
                                child: Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    SizedBox(
                                      height: 122,
                                      child: Stack(
                                        fit: StackFit.expand,
                                        children: [
                                          if (thumbUrl != null &&
                                              thumbUrl.isNotEmpty)
                                            ClipRRect(
                                              borderRadius:
                                                  const BorderRadius.vertical(
                                                    top: Radius.circular(14),
                                                  ),
                                              child: Image.network(
                                                thumbUrl,
                                                fit: BoxFit.cover,
                                                errorBuilder: (_, _, _) => Container(
                                                  color: isVeg
                                                      ? AppColors
                                                            .successContainer
                                                      : AppColors
                                                            .errorContainer,
                                                  child: Icon(
                                                    isStarter
                                                        ? Icons.tapas_rounded
                                                        : Icons
                                                              .dinner_dining_rounded,
                                                    color: isVeg
                                                        ? AppColors.success
                                                        : AppColors.error,
                                                    size: 38,
                                                  ),
                                                ),
                                              ),
                                            )
                                          else
                                            Container(
                                              decoration: BoxDecoration(
                                                color: isVeg
                                                    ? AppColors.successContainer
                                                    : AppColors.errorContainer,
                                                borderRadius:
                                                    const BorderRadius.vertical(
                                                      top: Radius.circular(14),
                                                    ),
                                              ),
                                              child: Icon(
                                                isStarter
                                                    ? Icons.tapas_rounded
                                                    : Icons
                                                          .dinner_dining_rounded,
                                                color: isVeg
                                                    ? AppColors.success
                                                    : AppColors.error,
                                                size: 38,
                                              ),
                                            ),
                                          Positioned(
                                            top: 8,
                                            left: 8,
                                            child: AppStatusBadge(
                                              label:
                                                  p['dietaryType']
                                                      ?.toString() ??
                                                  'VEG',
                                              tone: isVeg
                                                  ? AppStatusTone.success
                                                  : AppStatusTone.error,
                                            ),
                                          ),
                                          if (rawImgs.length > 1)
                                            Positioned(
                                              right: 8,
                                              bottom: 8,
                                              child: Container(
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                      horizontal: 6,
                                                      vertical: 2,
                                                    ),
                                                decoration: BoxDecoration(
                                                  color: Colors.black87,
                                                  borderRadius:
                                                      BorderRadius.circular(8),
                                                ),
                                                child: Text(
                                                  '+${rawImgs.length - 1}',
                                                  style: const TextStyle(
                                                    color: Colors.white,
                                                    fontSize: 10,
                                                    fontWeight: FontWeight.w600,
                                                  ),
                                                ),
                                              ),
                                            ),
                                        ],
                                      ),
                                    ),
                                    Expanded(
                                      child: Padding(
                                        padding: const EdgeInsets.all(
                                          AppSpacing.sm,
                                        ),
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              p['name']?.toString() ?? 'Dish',
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: Theme.of(context)
                                                  .textTheme
                                                  .titleSmall
                                                  ?.copyWith(
                                                    fontWeight: FontWeight.w700,
                                                  ),
                                            ),
                                            if (p['description'] != null &&
                                                p['description']
                                                    .toString()
                                                    .trim()
                                                    .isNotEmpty) ...[
                                              const SizedBox(height: 2),
                                              Text(
                                                p['description'].toString(),
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: Theme.of(
                                                  context,
                                                ).textTheme.bodySmall,
                                              ),
                                            ],
                                            const Spacer(),
                                            Row(
                                              children: [
                                                Expanded(
                                                  child: Text(
                                                    '$currency ${p['price'] ?? '0.00'}',
                                                    style: Theme.of(context)
                                                        .textTheme
                                                        .titleSmall
                                                        ?.copyWith(
                                                          color: AppColors
                                                              .priceAccent,
                                                          fontWeight:
                                                              FontWeight.w800,
                                                        ),
                                                  ),
                                                ),
                                                if (isDisabled)
                                                  const AppStatusBadge(
                                                    label: 'Sold Out',
                                                    tone: AppStatusTone.error,
                                                  )
                                                else if (qty == 0)
                                                  FilledButton(
                                                    style: FilledButton.styleFrom(
                                                      padding:
                                                          const EdgeInsets.symmetric(
                                                            horizontal: 14,
                                                            vertical: 6,
                                                          ),
                                                      minimumSize: Size.zero,
                                                    ),
                                                    onPressed: () =>
                                                        _addToCart(p),
                                                    child: Text(
                                                      context.tr('add'),
                                                    ),
                                                  )
                                                else
                                                  Row(
                                                    mainAxisSize:
                                                        MainAxisSize.min,
                                                    children: [
                                                      IconButton(
                                                        icon: const Icon(
                                                          Icons
                                                              .remove_circle_outline,
                                                          size: 20,
                                                        ),
                                                        padding:
                                                            EdgeInsets.zero,
                                                        constraints:
                                                            const BoxConstraints(),
                                                        onPressed: () =>
                                                            _removeFromCart(id),
                                                      ),
                                                      Padding(
                                                        padding:
                                                            const EdgeInsets.symmetric(
                                                              horizontal: 6,
                                                            ),
                                                        child: Text(
                                                          '$qty',
                                                          style:
                                                              Theme.of(context)
                                                                  .textTheme
                                                                  .titleSmall,
                                                        ),
                                                      ),
                                                      IconButton(
                                                        icon: const Icon(
                                                          Icons
                                                              .add_circle_outline,
                                                          size: 20,
                                                        ),
                                                        padding:
                                                            EdgeInsets.zero,
                                                        constraints:
                                                            const BoxConstraints(),
                                                        onPressed: canAddMore
                                                            ? () =>
                                                                  _addToCart(p)
                                                            : null,
                                                      ),
                                                    ],
                                                  ),
                                              ],
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              );
                            },
                          );
                        },
                      ),
                    if (_cartCount > 0) ...[
                      const SizedBox(height: AppSpacing.md),
                      AppCard(
                        borderColor: AppColors.primary,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Text(
                              'Your Order ($_cartCount items • $currency ${_cartTotal.toStringAsFixed(2)})',
                              style: Theme.of(context).textTheme.titleMedium,
                            ),
                            const SizedBox(height: AppSpacing.sm),
                            AppTextField(
                              controller: _nameCtrl,
                              label: context.tr('your_name'),
                              prefixIcon: Icons.person_outline,
                            ),
                            const SizedBox(height: AppSpacing.sm),
                            AppTextField(
                              controller: _phoneCtrl,
                              label: context.tr('mobile_number'),
                              prefixIcon: Icons.phone_outlined,
                              keyboardType: TextInputType.phone,
                              inputFormatters:
                                  AppInputValidators.phoneFormatters,
                              maxLength: 10,
                            ),
                            const SizedBox(height: AppSpacing.sm),
                            AppTextField(
                              controller: _notesCtrl,
                              label: context.tr('kitchen_notes'),
                              prefixIcon: Icons.note_outlined,
                            ),
                            const SizedBox(height: AppSpacing.sm),
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                Expanded(
                                  child: AppTextField(
                                    controller: _couponCtrl,
                                    label: 'Coupon Code (optional)',
                                    prefixIcon: Icons.local_offer_outlined,
                                    enabled: _appliedCouponCode == null,
                                  ),
                                ),
                                const SizedBox(width: AppSpacing.xs),
                                if (_appliedCouponCode == null)
                                  AppButton(
                                    label: _applyingCoupon ? '...' : 'Apply',
                                    fullWidth: false,
                                    onPressed: _applyingCoupon
                                        ? null
                                        : _applyCoupon,
                                  )
                                else
                                  OutlinedButton(
                                    onPressed: _removeCoupon,
                                    child: const Text('Remove'),
                                  ),
                              ],
                            ),
                            if (_couponError != null) ...[
                              const SizedBox(height: 4),
                              Text(
                                _couponError!,
                                style: TextStyle(
                                  color: Theme.of(context).colorScheme.error,
                                  fontSize: 12,
                                ),
                              ),
                            ],
                            const SizedBox(height: AppSpacing.sm),
                            Builder(
                              builder: (context) {
                                final taxable = (_cartTotal - _couponDiscount)
                                    .clamp(0.0, double.infinity);
                                final gstEnabled = _hotel['gstEnabled'] == true;
                                final gstPct = gstEnabled
                                    ? (double.tryParse(
                                            _hotel['gstPercentage']
                                                    ?.toString() ??
                                                '0',
                                          ) ??
                                          0.0)
                                    : 0.0;
                                final gstAmt = (taxable * gstPct) / 100;
                                final platformFeeEnabled =
                                    _hotel['platformFeeEnabled'] == true;
                                final platformFee = platformFeeEnabled
                                    ? (double.tryParse(
                                            _hotel['platformFeeAmount']
                                                    ?.toString() ??
                                                '0',
                                          ) ??
                                          0.0)
                                    : 0.0;
                                final grandTotal =
                                    taxable + gstAmt + platformFee;
                                return Container(
                                  padding: const EdgeInsets.all(AppSpacing.sm),
                                  decoration: BoxDecoration(
                                    color: Colors.grey.shade50,
                                    borderRadius: BorderRadius.circular(12),
                                    border: Border.all(
                                      color: Colors.grey.shade200,
                                    ),
                                  ),
                                  child: Column(
                                    children: [
                                      _CheckoutBillRow(
                                        'Item Subtotal',
                                        '₹${_cartTotal.toStringAsFixed(2)}',
                                      ),
                                      if (_couponDiscount > 0)
                                        _CheckoutBillRow(
                                          'Coupon ($_appliedCouponCode)',
                                          '- ₹${_couponDiscount.toStringAsFixed(2)}',
                                          color: AppColors.success,
                                        ),
                                      if (gstEnabled && gstAmt > 0) ...[
                                        _CheckoutBillRow(
                                          'CGST (${(gstPct / 2).toStringAsFixed(1)}%)',
                                          '₹${(gstAmt / 2).toStringAsFixed(2)}',
                                        ),
                                        _CheckoutBillRow(
                                          'SGST (${(gstPct / 2).toStringAsFixed(1)}%)',
                                          '₹${(gstAmt / 2).toStringAsFixed(2)}',
                                        ),
                                      ],
                                      if (platformFeeEnabled && platformFee > 0)
                                        _CheckoutBillRow(
                                          'Platform Fee',
                                          '₹${platformFee.toStringAsFixed(2)}',
                                        ),
                                      const Divider(height: 12),
                                      _CheckoutBillRow(
                                        'Grand Total',
                                        '₹${grandTotal.toStringAsFixed(2)}',
                                        bold: true,
                                      ),
                                    ],
                                  ),
                                );
                              },
                            ),
                            const SizedBox(height: AppSpacing.md),
                            AppButton(
                              label: context.tr('place_order'),
                              icon: Icons.check_circle_outline,
                              onPressed: _placeOrder,
                            ),
                          ],
                        ),
                      ),
                    ],
                    if (_hotelHistory.isNotEmpty) ...[
                      const SizedBox(height: AppSpacing.lg),
                      Text(
                        'Past Orders at This Hotel',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      ..._hotelHistory.map((h) {
                        final paid =
                            (h['status']?.toString().toUpperCase() ?? '') ==
                                'PAID' ||
                            (h['paymentStatus']?.toString().toUpperCase() ??
                                    '') ==
                                'PAID';
                        return Padding(
                          padding: const EdgeInsets.only(bottom: AppSpacing.xs),
                          child: AppCard(
                            child: ListTile(
                              title: Text(
                                '#${h['orderNumber']} • ${h['tableLabel']}',
                              ),
                              subtitle: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text('$currency ${h['totalAmount']}'),
                                  if (extractOrderTimestamp(h) != null) ...[
                                    const SizedBox(height: 4),
                                    OrderDateTimeBadge(
                                      timestamp: extractOrderTimestamp(h),
                                      compact: true,
                                    ),
                                  ],
                                ],
                              ),
                              trailing: paid
                                  ? const AppStatusBadge(
                                      label: 'PAID',
                                      tone: AppStatusTone.success,
                                    )
                                  : AppButton(
                                      label: 'Pay Now',
                                      fullWidth: false,
                                      onPressed: () => _payOrderFromMobile({
                                        'id': h['orderId'],
                                        'orderNumber': h['orderNumber'],
                                        'totalAmount': h['totalAmount'],
                                      }),
                                    ),
                            ),
                          ),
                        );
                      }),
                    ],
                    if (_faqs.isNotEmpty ||
                        (_hotel['termsAndConditions']
                                ?.toString()
                                .trim()
                                .isNotEmpty ==
                            true) ||
                        (_hotel['privacyPolicy']
                                ?.toString()
                                .trim()
                                .isNotEmpty ==
                            true)) ...[
                      const SizedBox(height: AppSpacing.lg),
                      Text(
                        '${_hotel['name'] ?? 'Hotel'} • FAQs, Terms & Privacy',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      if (_faqs.isNotEmpty)
                        AppCard(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Frequently Asked Questions',
                                style: Theme.of(context).textTheme.titleSmall
                                    ?.copyWith(fontWeight: FontWeight.w700),
                              ),
                              const SizedBox(height: 6),
                              ..._faqs.map(
                                (f) => ExpansionTile(
                                  tilePadding: EdgeInsets.zero,
                                  title: Text(
                                    f['question']?.toString() ?? '',
                                    style: Theme.of(context)
                                        .textTheme
                                        .bodyMedium
                                        ?.copyWith(fontWeight: FontWeight.w600),
                                  ),
                                  children: [
                                    Padding(
                                      padding: const EdgeInsets.only(
                                        bottom: 10,
                                      ),
                                      child: Align(
                                        alignment: Alignment.centerLeft,
                                        child: Text(
                                          f['answer']?.toString() ?? '',
                                          style: Theme.of(
                                            context,
                                          ).textTheme.bodySmall,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      if (_hotel['termsAndConditions']
                              ?.toString()
                              .trim()
                              .isNotEmpty ==
                          true) ...[
                        const SizedBox(height: AppSpacing.xs),
                        AppCard(
                          child: ExpansionTile(
                            tilePadding: EdgeInsets.zero,
                            leading: const Icon(
                              Icons.description_outlined,
                              color: AppColors.primary,
                            ),
                            title: const Text(
                              'Terms & Conditions',
                              style: TextStyle(fontWeight: FontWeight.w700),
                            ),
                            children: [
                              Padding(
                                padding: const EdgeInsets.only(bottom: 8),
                                child: Align(
                                  alignment: Alignment.centerLeft,
                                  child: Text(
                                    _hotel['termsAndConditions'].toString(),
                                    style: Theme.of(
                                      context,
                                    ).textTheme.bodySmall,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                      if (_hotel['privacyPolicy']
                              ?.toString()
                              .trim()
                              .isNotEmpty ==
                          true) ...[
                        const SizedBox(height: AppSpacing.xs),
                        AppCard(
                          child: ExpansionTile(
                            tilePadding: EdgeInsets.zero,
                            leading: const Icon(
                              Icons.privacy_tip_outlined,
                              color: AppColors.primary,
                            ),
                            title: const Text(
                              'Privacy Policy',
                              style: TextStyle(fontWeight: FontWeight.w700),
                            ),
                            children: [
                              Padding(
                                padding: const EdgeInsets.only(bottom: 8),
                                child: Align(
                                  alignment: Alignment.centerLeft,
                                  child: Text(
                                    _hotel['privacyPolicy'].toString(),
                                    style: Theme.of(
                                      context,
                                    ).textTheme.bodySmall,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ],
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _BannerPill extends StatelessWidget {
  const _BannerPill({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.18),
        borderRadius: BorderRadius.circular(AppSpacing.radiusFull),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: Colors.white),
          const SizedBox(width: 5),
          Text(
            label,
            style: Theme.of(
              context,
            ).textTheme.labelMedium?.copyWith(color: Colors.white),
          ),
        ],
      ),
    );
  }
}

class _CheckoutBillRow extends StatelessWidget {
  const _CheckoutBillRow(
    this.label,
    this.value, {
    this.bold = false,
    this.color,
  });

  final String label;
  final String value;
  final bool bold;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final style = bold
        ? Theme.of(context).textTheme.titleSmall?.copyWith(
            fontWeight: FontWeight.w800,
            color: color ?? AppColors.primary,
          )
        : Theme.of(context).textTheme.bodySmall?.copyWith(
            color: color ?? AppColors.textSecondary,
            fontWeight: color != null ? FontWeight.w600 : null,
          );
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: style),
          Text(value, style: style),
        ],
      ),
    );
  }
}
