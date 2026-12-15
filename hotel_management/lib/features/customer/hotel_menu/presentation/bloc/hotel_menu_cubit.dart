import 'dart:async';
import 'dart:convert';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:hotel_management/app/router/app_routes.dart';
import 'package:hotel_management/core/network/api_client.dart';
import 'package:hotel_management/core/network/api_endpoints.dart';
import 'package:hotel_management/core/services/realtime_socket_service.dart';
import 'package:hotel_management/features/customer/hotel_menu/data/models/hotel_menu_models.dart';
import 'package:hotel_management/features/customer/hotel_menu/presentation/bloc/hotel_menu_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

class HotelMenuCubit extends Cubit<HotelMenuState> {
  HotelMenuCubit({required ApiClient api})
    : _api = api,
      super(const HotelMenuState()) {
    _stockSub = RealtimeSocketService.stockUpdates.listen(_onStockUpdated);
    _orderStatusSub = RealtimeSocketService.orderStatusUpdated.listen(
      _onOrderStatusUpdated,
    );
    _orderUpdatedSub = RealtimeSocketService.orderUpdated.listen(
      _onOrderUpdated,
    );
  }

  static const _historyKey = 'hotelflow_recent_hotel_history';
  final ApiClient _api;
  QrDeepLinkData? _currentQr;

  StreamSubscription<Map<String, dynamic>>? _stockSub;
  StreamSubscription<Map<String, dynamic>>? _orderStatusSub;
  StreamSubscription<Map<String, dynamic>>? _orderUpdatedSub;

  @override
  Future<void> close() async {
    await _stockSub?.cancel();
    await _orderStatusSub?.cancel();
    await _orderUpdatedSub?.cancel();
    return super.close();
  }

  void _notify(String message, {bool isError = false}) {
    emit(
      state.copyWith(
        snackMessage: message,
        snackIsError: isError,
        snackId: state.snackId + 1,
      ),
    );
  }

  Future<(String name, String phone)> loadSavedGuestInfo() async {
    final prefs = await SharedPreferences.getInstance();
    return (
      prefs.getString('hotelflow_guest_name') ?? '',
      prefs.getString('hotelflow_guest_phone') ?? '',
    );
  }

  Future<void> loadMenu(QrDeepLinkData? qr) async {
    _currentQr = qr;
    if (qr == null) {
      emit(
        state.copyWith(
          isLoading: false,
          error: 'Scan a hotel table QR code to view its menu.',
        ),
      );
      return;
    }

    emit(
      state.copyWith(
        isLoading: true,
        clearError: true,
        cart: const {},
        clearActiveOrder: true,
        selectedCategoryId: 'ALL',
        activeSection: HotelMenuSection.menu,
        clearCoupon: true,
        clearCouponError: true,
        tipAmount: 0.0,
        addingToActiveOrder: false,
      ),
    );

    try {
      Map<String, dynamic> data;
      if (qr.publicToken != null && qr.publicToken!.isNotEmpty) {
        final res = await _api.get<Map<String, dynamic>>(
          '${ApiEndpoints.publicQr}/${qr.publicToken}',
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

      final hotel = PublicHotelInfo.fromJson(
        data['hotel'] as Map<String, dynamic>? ?? {},
      );
      final tableJson = data['table'] as Map<String, dynamic>?;
      final table = tableJson != null
          ? PublicTableInfo.fromJson(tableJson)
          : null;
      final categories = (data['categories'] as List<dynamic>? ?? [])
          .map((e) => MenuCategory.fromJson(e as Map<String, dynamic>))
          .toList();
      final products = (data['products'] as List<dynamic>? ?? [])
          .map((e) => MenuProduct.fromJson(e as Map<String, dynamic>))
          .toList();
      final faqs = (data['faqs'] as List<dynamic>? ?? [])
          .map((e) => HotelFaqItem.fromJson(e as Map<String, dynamic>))
          .toList();

      final slug = hotel.slug.isNotEmpty ? hotel.slug : qr.hotelId;
      final history = await _readHotelHistory(slug);

      emit(
        state.copyWith(
          isLoading: false,
          hotel: hotel,
          table: table,
          clearTable: table == null,
          categories: categories,
          products: products,
          faqs: faqs,
          hotelHistory: history,
        ),
      );

      if (hotel.id.isNotEmpty) {
        await RealtimeSocketService.connect(hotelId: hotel.id);
      }
      for (final h in history) {
        if (h.orderId.isNotEmpty && !h.isPaid && h.status != 'CANCELLED') {
          await RealtimeSocketService.joinOrder(h.orderId);
        }
      }
    } catch (e) {
      emit(state.copyWith(isLoading: false, error: e.toString()));
    }
  }

  void selectCategory(String categoryId) {
    emit(state.copyWith(selectedCategoryId: categoryId));
  }

  void selectSection(HotelMenuSection section) {
    emit(state.copyWith(activeSection: section));
  }

  void startAddingToActiveOrder() {
    emit(
      state.copyWith(
        addingToActiveOrder: true,
        activeSection: HotelMenuSection.menu,
      ),
    );
  }

  void cancelAddingToActiveOrder() {
    emit(
      state.copyWith(
        addingToActiveOrder: false,
        activeSection: HotelMenuSection.currentOrder,
      ),
    );
  }

  void setTipAmount(double amount) {
    emit(state.copyWith(tipAmount: amount));
  }

  String _cartKey(String productId, [String? variantName]) =>
      variantName != null && variantName.isNotEmpty
          ? '$productId::$variantName'
          : productId;

  void addToCart(MenuProduct product, {int qty = 1, ProductVariant? variant}) {
    final key = _cartKey(product.id, variant?.name);
    final next = Map<String, CartLineItem>.from(state.cart);
    final existing = next[key];
    if (existing != null && variant == null) {
      next[key] = existing.copyWith(qty: existing.qty + qty);
    } else {
      next[key] = CartLineItem(product: product, qty: qty, variant: variant);
    }
    emit(state.copyWith(cart: next));
  }

  void decrementProductInCart(String productId) {
    final next = Map<String, CartLineItem>.from(state.cart);
    final matchingKey = next.keys.lastWhere(
      (k) => k == productId || k.startsWith('$productId::'),
      orElse: () => '',
    );
    if (matchingKey.isEmpty) return;
    final existing = next[matchingKey]!;
    if (existing.qty <= 1) {
      next.remove(matchingKey);
    } else {
      next[matchingKey] = existing.copyWith(qty: existing.qty - 1);
    }
    emit(state.copyWith(cart: next));
  }

  Future<void> applyCoupon(String rawCode) async {
    final code = rawCode.trim().toUpperCase();
    final hotelId = state.hotel?.id;
    if (code.isEmpty || hotelId == null || hotelId.isEmpty) return;

    emit(state.copyWith(applyingCoupon: true, clearCouponError: true));
    try {
      final res = await _api.post<Map<String, dynamic>>(
        '/public/hotels/$hotelId/coupons/validate',
        data: {'code': code, 'subtotalAmount': state.cartTotal},
      );
      final data = res.data?['data'] as Map<String, dynamic>? ?? {};
      emit(
        state.copyWith(
          applyingCoupon: false,
          appliedCoupon: CouponValidationResult.fromJson(
            data,
            fallbackCode: code,
          ),
        ),
      );
    } catch (e) {
      emit(
        state.copyWith(
          applyingCoupon: false,
          clearCoupon: true,
          couponError: e
              .toString()
              .replaceFirst(RegExp(r'^.*message:\s*'), '')
              .replaceAll(')', ''),
        ),
      );
    }
  }

  void removeCoupon() {
    emit(state.copyWith(clearCoupon: true, clearCouponError: true));
  }

  Future<bool> submitOrder({
    required String guestName,
    required String guestPhone,
    required String notes,
  }) async {
    if (state.cart.isEmpty || state.submittingOrder) return false;

    final itemsPayload =
        state.cart.values.map((e) => e.toOrderItemPayload()).toList();
    final active = state.activeOrder;
    final canAppend =
        state.addingToActiveOrder &&
        active != null &&
        active.id.isNotEmpty &&
        !active.isPaid &&
        !active.isCancelled;

    emit(state.copyWith(submittingOrder: true));
    if (canAppend) {
      try {
        final res = await _api.post<Map<String, dynamic>>(
          '${ApiEndpoints.customerOrders}/${active.id}/items',
          data: {
            'items': itemsPayload,
            if (state.tipAmount > 0) 'tipAmount': state.tipAmount,
          },
        );
        final updated = CustomerOrder.fromJson(
          res.data?['data'] as Map<String, dynamic>? ?? {},
        );
        final history = await _saveOrderToHistory(updated);
        emit(
          state.copyWith(
            submittingOrder: false,
            activeOrder: updated,
            hotelHistory: history,
            cart: const {},
            addingToActiveOrder: false,
            activeSection: HotelMenuSection.currentOrder,
          ),
        );
        _notify('Items added to Order #${updated.orderNumber}!');
        return true;
      } catch (e) {
        emit(state.copyWith(submittingOrder: false));
        _notify('Could not add items: $e', isError: true);
        return false;
      }
    }

    try {
      final hotel = state.hotel;
      final table = state.table;
      final qr = _currentQr;
      final payload = <String, dynamic>{
        if (table?.publicToken != null && table!.publicToken!.isNotEmpty)
          'qrToken': table.publicToken
        else if (qr?.publicToken != null && qr!.publicToken!.isNotEmpty)
          'qrToken': qr.publicToken
        else if (qr != null && qr.tableId == 'qr')
          'qrToken': qr.hotelId
        else ...{
          'hotelSlug': hotel?.slug ?? qr?.hotelId,
          if (qr?.tableId != null) 'tableId': qr!.tableId,
        },
        'guestName': guestName,
        'guestPhone': guestPhone,
        if (state.appliedCoupon != null) 'couponCode': state.appliedCoupon!.code,
        if (state.tipAmount > 0) 'tipAmount': state.tipAmount,
        if (notes.trim().isNotEmpty) 'notes': notes.trim(),
        'items': itemsPayload,
      };

      final res = await _api.post<Map<String, dynamic>>(
        ApiEndpoints.customerOrders,
        data: payload,
      );
      final data = res.data?['data'] as Map<String, dynamic>? ?? {};
      final orderJson = data['order'] as Map<String, dynamic>? ?? data;
      final order = CustomerOrder.fromJson(orderJson);

      final history = await _saveOrderToHistory(order);
      if (order.id.isNotEmpty) {
        await RealtimeSocketService.joinOrder(order.id);
      }
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('hotelflow_guest_name', guestName);
      await prefs.setString('hotelflow_guest_phone', guestPhone);

      emit(
        state.copyWith(
          submittingOrder: false,
          activeOrder: order,
          hotelHistory: history,
          activeSection: HotelMenuSection.currentOrder,
          addingToActiveOrder: false,
          tipAmount: 0.0,
          cart: const {},
          clearCoupon: true,
          clearCouponError: true,
        ),
      );
      _notify('Order #${order.orderNumber} sent to kitchen!');
      return true;
    } catch (e) {
      emit(state.copyWith(submittingOrder: false));
      _notify('Order failed: $e', isError: true);
      return false;
    }
  }

  Future<void> updateActiveOrderTip(double tip) async {
    final active = state.activeOrder;
    if (active == null || active.id.isEmpty) return;
    try {
      final res = await _api.patch<Map<String, dynamic>>(
        '${ApiEndpoints.customerOrders}/${active.id}/tip',
        data: {'tipAmount': tip},
      );
      final updated = CustomerOrder.fromJson(
        res.data?['data'] as Map<String, dynamic>? ?? {},
      );
      final history = await _saveOrderToHistory(updated);
      emit(state.copyWith(activeOrder: updated, hotelHistory: history));
    } catch (e) {
      _notify('Could not update tip: $e', isError: true);
    }
  }

  Future<void> payOrderViaRazorpay(String orderId, String orderNumber) async {
    try {
      final initRes = await _api.post<Map<String, dynamic>>(
        ApiEndpoints.customerPayments,
        data: {
          'orderId': orderId,
          'provider': 'RAZORPAY',
          'paymentMethod': 'UPI',
          'idempotencyKey':
              'pay_${orderId}_${DateTime.now().millisecondsSinceEpoch}',
        },
      );
      final payData = initRes.data?['data'] as Map<String, dynamic>? ?? {};
      final tx = payData['transaction'] as Map<String, dynamic>? ?? {};
      final gwOrder = payData['gatewayOrder'] as Map<String, dynamic>? ?? {};

      await _api.post<Map<String, dynamic>>(
        ApiEndpoints.customerPaymentVerify,
        data: {
          'transactionId': tx['id'],
          'gatewayOrderId': gwOrder['id'] ?? 'order_sim',
          'gatewayPaymentId':
              'pay_mobile_${DateTime.now().millisecondsSinceEpoch}',
          'signature': 'simulated_mobile_signature',
        },
      );
      _notify('Payment successful for Order #$orderNumber!');
      if (_currentQr != null) await loadMenu(_currentQr);
    } catch (e) {
      _notify('Payment failed: $e', isError: true);
    }
  }

  void _onStockUpdated(Map<String, dynamic> event) {
    final pid = event['productId']?.toString();
    if (pid == null) return;
    final idx = state.products.indexWhere((p) => p.id == pid);
    if (idx < 0) return;

    final updatedProduct = state.products[idx].copyWithStock(
      stockQuantity: (event['stockQuantity'] as num?)?.toInt(),
      isOutOfStock: event['isOutOfStock'] == true,
      isAvailable: event['isAvailable'] != false,
    );
    final nextProducts = List<MenuProduct>.from(state.products)
      ..[idx] = updatedProduct;

    final nextCart = Map<String, CartLineItem>.from(state.cart);
    if (updatedProduct.isDisabled) {
      final hadItem = nextCart.values.any((e) => e.product.id == pid);
      nextCart.removeWhere((_, v) => v.product.id == pid);
      emit(state.copyWith(products: nextProducts, cart: nextCart));
      if (hadItem) {
        _notify('${updatedProduct.name} just went out of stock!', isError: true);
      }
      return;
    }

    emit(state.copyWith(products: nextProducts, cart: nextCart));
  }

  void _onOrderStatusUpdated(Map<String, dynamic> event) {
    final orderId = event['orderId']?.toString();
    final newStatus = event['status']?.toString().toUpperCase();
    if (orderId == null || newStatus == null) return;

    final active = state.activeOrder;
    final matchedActive = active != null && active.id == orderId;
    final nextActive = matchedActive
        ? active.copyWith(
            status: newStatus,
            updatedAt: event['updatedAt']?.toString(),
          )
        : active;

    final nextHistory = state.hotelHistory
        .map((h) => h.orderId == orderId ? h.copyWith(status: newStatus) : h)
        .toList();

    emit(state.copyWith(activeOrder: nextActive, hotelHistory: nextHistory));
    _updateStoredHistoryStatus(orderId, newStatus);

    if (matchedActive) {
      _notify('Order #${active.orderNumber} is now $newStatus');
    }
  }

  void _onOrderUpdated(Map<String, dynamic> event) {
    final orderId = event['orderId']?.toString();
    final rawOrder = event['order'] as Map<String, dynamic>?;
    if (orderId == null || rawOrder == null) return;
    final active = state.activeOrder;
    if (active != null && active.id == orderId) {
      final updated = CustomerOrder.fromJson(rawOrder);
      emit(state.copyWith(activeOrder: updated));
      _saveOrderToHistory(updated);
    }
  }

  Future<List<HotelHistoryEntry>> _readHotelHistory(String hotelSlug) async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_historyKey);
    if (raw == null || raw.isEmpty) return const [];
    try {
      final list = (jsonDecode(raw) as List<dynamic>)
          .map((e) => HotelHistoryEntry.fromJson(e as Map<String, dynamic>))
          .where((h) => h.hotelSlug == hotelSlug)
          .toList();
      return list;
    } catch (_) {
      return const [];
    }
  }

  Future<List<HotelHistoryEntry>> _saveOrderToHistory(
    CustomerOrder order,
  ) async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_historyKey);
    List<HotelHistoryEntry> all = [];
    if (raw != null && raw.isNotEmpty) {
      try {
        all = (jsonDecode(raw) as List<dynamic>)
            .map((e) => HotelHistoryEntry.fromJson(e as Map<String, dynamic>))
            .toList();
      } catch (_) {}
    }

    final hotel = state.hotel;
    final slug = hotel?.slug ?? _currentQr?.hotelId ?? '';
    final tableNum = state.table?.tableNumber ?? _currentQr?.tableId ?? '';
    final entry = HotelHistoryEntry(
      orderId: order.id,
      orderNumber: order.orderNumber,
      hotelSlug: slug,
      hotelName: hotel?.name ?? 'Hotel',
      currency: hotel?.currency ?? 'INR',
      tableLabel: tableNum.isNotEmpty ? 'Table $tableNum' : 'Table',
      totalAmount: order.totalAmount,
      status: order.status,
      paymentStatus: order.paymentStatus,
      createdAt: order.createdAt ?? DateTime.now().toUtc().toIso8601String(),
      qrRoute: _currentQr != null
          ? '/qr/${_currentQr!.hotelId}/${_currentQr!.tableId}'
          : '',
    );

    all.removeWhere((e) => e.orderId == entry.orderId);
    all.insert(0, entry);
    if (all.length > 25) all = all.take(25).toList();
    await prefs.setString(
      _historyKey,
      jsonEncode(all.map((e) => e.toJson()).toList()),
    );
    return all.where((h) => h.hotelSlug == slug).toList();
  }

  Future<void> _updateStoredHistoryStatus(
    String orderId,
    String newStatus,
  ) async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_historyKey);
    if (raw == null || raw.isEmpty) return;
    try {
      final list = (jsonDecode(raw) as List<dynamic>)
          .map((e) => HotelHistoryEntry.fromJson(e as Map<String, dynamic>))
          .toList();
      var changed = false;
      final updated = list.map((e) {
        if (e.orderId == orderId) {
          changed = true;
          return e.copyWith(status: newStatus);
        }
        return e;
      }).toList();
      if (changed) {
        await prefs.setString(
          _historyKey,
          jsonEncode(updated.map((e) => e.toJson()).toList()),
        );
      }
    } catch (_) {}
  }
}
