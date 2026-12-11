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
  String _selectedCategoryId = 'ALL';

  // Cart: productId -> { product, qty }
  final Map<String, Map<String, dynamic>> _cart = {};
  final _nameCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final _notesCtrl = TextEditingController();

  Map<String, dynamic>? _activeOrder;
  List<Map<String, dynamic>> _hotelHistory = [];
  StreamSubscription<Map<String, dynamic>>? _stockSub;

  @override
  void initState() {
    super.initState();
    _stockSub = RealtimeSocketService.stockUpdates.listen(_onStockUpdated);
    _prefillCustomerDetails();
    _loadMenu();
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
    _nameCtrl.dispose();
    _phoneCtrl.dispose();
    _notesCtrl.dispose();
    super.dispose();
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

      await _loadHotelHistory(hotel['slug']?.toString() ?? qr.hotelId);

      if (!mounted) return;
      setState(() {
        _hotel = hotel;
        _table = table;
        _categories = categories;
        _products = products;
        _isLoading = false;
      });
      final hotelId = hotel['id']?.toString();
      if (hotelId != null && hotelId.isNotEmpty) {
        RealtimeSocketService.connect(hotelId: hotelId);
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
            _cart[id] = {
              'product': product,
              'qty': qty,
              'variant': ?variant,
            };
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
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('hotelflow_guest_name', name);
      await prefs.setString('hotelflow_guest_phone', phone);

      if (!mounted) return;
      setState(() {
        _activeOrder = order;
        _cart.clear();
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
                      ...visibleProducts.map((p) {
                        final id = p['id'].toString();
                        final qty = (_cart[id]?['qty'] as int?) ?? 0;
                        final isStarter = p['mealCourse'] == 'STARTER';
                        final isVeg =
                            p['dietaryType'] == 'VEG' ||
                            p['dietaryType'] == 'VEGAN';
                        final stock = (p['stockQuantity'] as num?)?.toInt();
                        final isDisabled =
                            p['isOutOfStock'] == true ||
                            p['isAvailable'] == false ||
                            (stock != null && stock <= 0);
                        final canAddMore = stock == null || qty < stock;
                        final rawImgs = (p['images'] as List<dynamic>? ?? [])
                            .map((e) => e.toString())
                            .where((e) => e.isNotEmpty)
                            .toList();
                        final thumbUrl = rawImgs.isNotEmpty
                            ? rawImgs.first
                            : p['imageUrl']?.toString();
                        return Padding(
                          padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                          child: AppCard(
                            onTap: () => _openProductDetail(p),
                            padding: const EdgeInsets.symmetric(
                              horizontal: AppSpacing.md,
                              vertical: AppSpacing.sm,
                            ),
                            child: Row(
                              children: [
                                Stack(
                                  children: [
                                    Container(
                                      width: 68,
                                      height: 68,
                                      decoration: BoxDecoration(
                                        borderRadius: BorderRadius.circular(14),
                                        color: isVeg
                                            ? AppColors.successContainer
                                            : AppColors.errorContainer,
                                        boxShadow: const [
                                          BoxShadow(
                                            color: Color(0x140F172A),
                                            blurRadius: 8,
                                            offset: Offset(0, 3),
                                          ),
                                        ],
                                      ),
                                      clipBehavior: Clip.antiAlias,
                                      child: thumbUrl != null &&
                                              thumbUrl.isNotEmpty
                                          ? Image.network(
                                              thumbUrl,
                                              fit: BoxFit.cover,
                                              errorBuilder: (_, _, _) => Icon(
                                                isStarter
                                                    ? Icons.tapas_rounded
                                                    : Icons.dinner_dining_rounded,
                                                color: isVeg
                                                    ? AppColors.success
                                                    : AppColors.error,
                                                size: 28,
                                              ),
                                            )
                                          : Icon(
                                              isStarter
                                                  ? Icons.tapas_rounded
                                                  : Icons.dinner_dining_rounded,
                                              color: isVeg
                                                  ? AppColors.success
                                                  : AppColors.error,
                                              size: 28,
                                            ),
                                    ),
                                    if (rawImgs.length > 1)
                                      Positioned(
                                        right: 4,
                                        bottom: 4,
                                        child: Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 5,
                                            vertical: 1,
                                          ),
                                          decoration: BoxDecoration(
                                            color: Colors.black87,
                                            borderRadius:
                                                BorderRadius.circular(6),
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
                                const SizedBox(width: AppSpacing.md),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        children: [
                                          Expanded(
                                            child: Text(
                                              p['name']?.toString() ?? 'Dish',
                                              style: Theme.of(
                                                context,
                                              ).textTheme.titleMedium,
                                              overflow: TextOverflow.ellipsis,
                                            ),
                                          ),
                                          AppStatusBadge(
                                            label: isStarter
                                                ? context.tr('starter')
                                                : context.tr('lunch_main'),
                                            tone: isStarter
                                                ? AppStatusTone.warning
                                                : AppStatusTone.info,
                                          ),
                                        ],
                                      ),
                                      if (p['description'] != null) ...[
                                        const SizedBox(height: 2),
                                        Text(
                                          p['description'].toString(),
                                          style: Theme.of(
                                            context,
                                          ).textTheme.bodySmall,
                                          maxLines: 2,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ],
                                      const SizedBox(height: 6),
                                      Row(
                                        children: [
                                          Text(
                                            '$currency ${p['price'] ?? '0.00'}',
                                            style: Theme.of(context)
                                                .textTheme
                                                .titleSmall
                                                ?.copyWith(
                                                  color: AppColors.priceAccent,
                                                ),
                                          ),
                                          if (isDisabled) ...[
                                            const SizedBox(width: 8),
                                            const AppStatusBadge(
                                              label: 'Out of Stock',
                                              tone: AppStatusTone.error,
                                            ),
                                          ] else if (stock != null) ...[
                                            const SizedBox(width: 8),
                                            AppStatusBadge(
                                              label: '$stock left today',
                                              tone: stock <= 3
                                                  ? AppStatusTone.warning
                                                  : AppStatusTone.success,
                                            ),
                                          ],
                                        ],
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: AppSpacing.sm),
                                if (isDisabled)
                                  const AppButton(
                                    label: 'Sold Out',
                                    fullWidth: false,
                                    onPressed: null,
                                  )
                                else if (qty == 0)
                                  AppButton(
                                    label: context.tr('add'),
                                    fullWidth: false,
                                    onPressed: () => _addToCart(p),
                                  )
                                else
                                  Column(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      IconButton(
                                        icon: const Icon(Icons.add, size: 18),
                                        onPressed: canAddMore
                                            ? () => _addToCart(p)
                                            : null,
                                        visualDensity: VisualDensity.compact,
                                      ),
                                      Text(
                                        '$qty',
                                        style: Theme.of(
                                          context,
                                        ).textTheme.titleSmall,
                                      ),
                                      IconButton(
                                        icon: const Icon(
                                          Icons.remove,
                                          size: 18,
                                        ),
                                        onPressed: () => _removeFromCart(id),
                                        visualDensity: VisualDensity.compact,
                                      ),
                                    ],
                                  ),
                              ],
                            ),
                          ),
                        );
                      }),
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
                        final paid = h['status'] == 'PAID';
                        return Padding(
                          padding: const EdgeInsets.only(bottom: AppSpacing.xs),
                          child: AppCard(
                            child: ListTile(
                              title: Text(
                                '#${h['orderNumber']} • ${h['tableLabel']}',
                              ),
                              subtitle: Text('$currency ${h['totalAmount']}'),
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
