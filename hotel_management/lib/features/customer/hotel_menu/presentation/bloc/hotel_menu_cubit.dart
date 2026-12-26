import 'dart:async';
import 'dart:convert';
import 'package:dio/dio.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:hotel_management/app/router/app_routes.dart';
import 'package:hotel_management/core/errors/exceptions.dart';
import 'package:hotel_management/core/network/api_client.dart';
import 'package:hotel_management/core/network/api_endpoints.dart';
import 'package:hotel_management/core/services/location_service.dart';
import 'package:hotel_management/core/services/realtime_socket_service.dart';
import 'package:hotel_management/core/utils/web_history_guard.dart';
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
  static const int _pageSize = 12;
  final ApiClient _api;
  QrDeepLinkData? _currentQr;
  Timer? _searchDebounce;
  CancelToken? _searchCancelToken;

  StreamSubscription<Map<String, dynamic>>? _stockSub;
  StreamSubscription<Map<String, dynamic>>? _orderStatusSub;
  StreamSubscription<Map<String, dynamic>>? _orderUpdatedSub;
  StreamSubscription<Map<String, dynamic>>? _tableCartSub;
  bool _applyingRemoteGroupCart = false;

  @override
  Future<void> close() async {
    _searchDebounce?.cancel();
    _searchCancelToken?.cancel('cubit closed');
    await _stockSub?.cancel();
    await _orderStatusSub?.cancel();
    await _orderUpdatedSub?.cancel();
    await _tableCartSub?.cancel();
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
      final initialQuery = <String, dynamic>{
        '_t': DateTime.now().millisecondsSinceEpoch,
        'page': 1,
        'limit': _pageSize,
      };
      if (qr.publicToken != null && qr.publicToken!.isNotEmpty) {
        final res = await _api.get<Map<String, dynamic>>(
          '${ApiEndpoints.publicQr}/${qr.publicToken}',
          queryParameters: initialQuery,
        );
        data = res.data?['data'] as Map<String, dynamic>? ?? {};
      } else if (qr.hotelId.length >= 16 && qr.tableId == 'qr') {
        final res = await _api.get<Map<String, dynamic>>(
          '${ApiEndpoints.publicQr}/${qr.hotelId}',
          queryParameters: initialQuery,
        );
        data = res.data?['data'] as Map<String, dynamic>? ?? {};
      } else {
        final res = await _api.get<Map<String, dynamic>>(
          '${ApiEndpoints.publicHotels}/${qr.hotelId}/menu',
          queryParameters: initialQuery,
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
      final pag =
          data['productsPagination'] as Map<String, dynamic>? ?? const {};
      final totalProducts = (pag['total'] as num?)?.toInt() ?? products.length;
      final hasMore = pag['hasMore'] == true;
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
          baseCurrentPage: 1,
          baseTotalProducts: totalProducts,
          baseHasMore: hasMore,
          clearSearchResults: true,
          faqs: faqs,
          hotelHistory: history,
        ),
      );

      if (qr.publicToken != null && qr.publicToken!.isNotEmpty) {
        WebHistoryGuard.saveDiningSession('/qr/${qr.publicToken}');
      } else if (qr.hotelId.isNotEmpty && qr.tableId.isNotEmpty) {
        WebHistoryGuard.saveDiningSession('/qr/${qr.hotelId}/${qr.tableId}');
      }
      WebHistoryGuard.maskQrUrlFromHistory();

      if (hotel.id.isNotEmpty) {
        await RealtimeSocketService.connect(hotelId: hotel.id);
        await _restoreCart(hotel.id);
      }
      await _restoreActiveOrderIfAny(slug);
      for (final h in history) {
        if (h.orderId.isNotEmpty && !h.isPaid && h.status != 'CANCELLED') {
          await RealtimeSocketService.joinOrder(h.orderId);
        }
      }
    } catch (e) {
      emit(state.copyWith(isLoading: false, error: formatErrorMessage(e)));
    }
  }

  void selectCategory(String categoryId) {
    emit(state.copyWith(selectedCategoryId: categoryId));
    _triggerDebouncedSearch();
  }

  void setDietaryFilter(String dietary) {
    emit(state.copyWith(dietaryFilter: dietary));
    _triggerDebouncedSearch();
  }

  void setSortOption(MenuSortOption option) {
    emit(state.copyWith(sortOption: option));
    _triggerDebouncedSearch();
  }

  void onSearchChanged(String query) {
    emit(
      state.copyWith(
        searchQuery: query,
        selectedCategoryId: query.trim().isNotEmpty
            ? 'ALL'
            : state.selectedCategoryId,
      ),
    );
    _triggerDebouncedSearch();
  }

  void clearSearchAndFilters() {
    _searchDebounce?.cancel();
    _searchCancelToken?.cancel('cleared');
    emit(
      state.copyWith(
        searchQuery: '',
        dietaryFilter: 'ALL',
        sortOption: MenuSortOption.recommended,
        selectedCategoryId: 'ALL',
        isSearching: false,
        clearSearchResults: true,
      ),
    );
  }

  void toggleVegOnly() {
    final nextDietary = state.dietaryFilter == 'VEG' ? 'ALL' : 'VEG';
    applyFilters(
      categoryId: state.selectedCategoryId,
      dietary: nextDietary,
      sortOption: state.sortOption,
    );
  }

  Future<bool> callWaiter({required String reason, String? note}) async {
    final token = _currentQr?.publicToken ?? state.table?.publicToken ?? '';
    if (token.isEmpty) {
      _notify(
        'Table QR token missing — scan table QR to alert staff.',
        isError: true,
      );
      return false;
    }
    try {
      await _api.post<Map<String, dynamic>>(
        '/public/qr/$token/call-waiter',
        data: {
          'reason': reason,
          if (note != null && note.trim().isNotEmpty) 'note': note.trim(),
        },
      );
      _notify(
        'Staff notified for Table ${state.table?.tableNumber ?? ''}! Waiter will be with you shortly.',
      );
      return true;
    } catch (e) {
      _notify(
        'Could not reach counter: ${formatErrorMessage(e)}',
        isError: true,
      );
      return false;
    }
  }

  Future<String?> fetchUpiQrSvg(String upiUrl) async {
    try {
      final res = await _api.get<Map<String, dynamic>>(
        '/public/upi-qr',
        queryParameters: {'data': upiUrl},
      );
      final svg = res.data?['data']?['svg']?.toString();
      return (svg != null && svg.isNotEmpty) ? svg : null;
    } catch (_) {
      return null;
    }
  }

  void applyFilters({
    required String categoryId,
    required String dietary,
    required MenuSortOption sortOption,
  }) {
    emit(
      state.copyWith(
        selectedCategoryId: categoryId,
        dietaryFilter: dietary,
        sortOption: sortOption,
      ),
    );
    _triggerDebouncedSearch(immediate: true);
  }

  void _triggerDebouncedSearch({bool immediate = false}) {
    _searchDebounce?.cancel();
    _searchCancelToken?.cancel('superseded');

    final hotelId = state.hotel?.id;
    if (hotelId == null || hotelId.isEmpty) return;

    final hasRemoteFilter =
        state.searchQuery.trim().isNotEmpty ||
        state.dietaryFilter != 'ALL' ||
        state.selectedCategoryId != 'ALL' ||
        state.sortOption != MenuSortOption.recommended;

    if (!hasRemoteFilter) {
      emit(state.copyWith(isSearching: false, clearSearchResults: true));
      return;
    }

    if (immediate) {
      _executeServerSearch(hotelId);
      return;
    }

    _searchDebounce = Timer(const Duration(milliseconds: 350), () {
      _executeServerSearch(hotelId);
    });
  }

  Future<void> _executeServerSearch(String hotelId) async {
    _searchCancelToken?.cancel('superseded');
    final cancelToken = CancelToken();
    _searchCancelToken = cancelToken;

    emit(state.copyWith(isSearching: true));
    try {
      final res = await _api.get<Map<String, dynamic>>(
        '${ApiEndpoints.publicHotels}/$hotelId/products',
        queryParameters: {
          'page': 1,
          'limit': _pageSize,
          if (state.searchQuery.trim().isNotEmpty)
            'q': state.searchQuery.trim(),
          if (state.selectedCategoryId != 'ALL')
            'categoryId': state.selectedCategoryId,
          if (state.dietaryFilter != 'ALL') 'dietary': state.dietaryFilter,
          if (state.sortOption.apiValue.isNotEmpty)
            'sort': state.sortOption.apiValue,
        },
        cancelToken: cancelToken,
      );
      if (cancelToken.isCancelled || isClosed) return;
      final data = res.data?['data'] as Map<String, dynamic>? ?? {};
      final rawList = data['products'] as List<dynamic>? ?? [];
      final items = rawList
          .map((e) => MenuProduct.fromJson(e as Map<String, dynamic>))
          .toList();
      final pag = data['pagination'] as Map<String, dynamic>? ?? const {};
      emit(
        state.copyWith(
          isSearching: false,
          searchResults: items,
          searchCurrentPage: 1,
          searchTotalProducts: (pag['total'] as num?)?.toInt() ?? items.length,
          searchHasMore: pag['hasMore'] == true,
        ),
      );
    } on RequestCancelledException {
      // Cancelled superseded search request: ignore silently.
    } catch (_) {
      if (!cancelToken.isCancelled && !isClosed) {
        emit(state.copyWith(isSearching: false));
      }
    }
  }

  Future<void> loadMoreProducts() async {
    final hotelId = state.hotel?.id;
    if (hotelId == null ||
        hotelId.isEmpty ||
        state.isLoadingMore ||
        state.isSearching ||
        !state.hasMoreVisibleProducts) {
      return;
    }

    final isSearchMode = state.searchResults != null;
    final nextPage =
        (isSearchMode ? state.searchCurrentPage : state.baseCurrentPage) + 1;

    emit(state.copyWith(isLoadingMore: true));
    try {
      final res = await _api.get<Map<String, dynamic>>(
        '${ApiEndpoints.publicHotels}/$hotelId/products',
        queryParameters: {
          'page': nextPage,
          'limit': _pageSize,
          if (isSearchMode && state.searchQuery.trim().isNotEmpty)
            'q': state.searchQuery.trim(),
          if (isSearchMode && state.selectedCategoryId != 'ALL')
            'categoryId': state.selectedCategoryId,
          if (isSearchMode && state.dietaryFilter != 'ALL')
            'dietary': state.dietaryFilter,
          if (isSearchMode && state.sortOption.apiValue.isNotEmpty)
            'sort': state.sortOption.apiValue,
        },
      );
      if (isClosed) return;
      final data = res.data?['data'] as Map<String, dynamic>? ?? {};
      final rawList = data['products'] as List<dynamic>? ?? [];
      final incoming = rawList
          .map((e) => MenuProduct.fromJson(e as Map<String, dynamic>))
          .toList();
      final pag = data['pagination'] as Map<String, dynamic>? ?? const {};
      final hasMore = pag['hasMore'] == true;
      final total = (pag['total'] as num?)?.toInt();

      if (isSearchMode) {
        final merged = List<MenuProduct>.from(state.searchResults!);
        final existingIds = merged.map((e) => e.id).toSet();
        for (final p in incoming) {
          if (existingIds.add(p.id)) merged.add(p);
        }
        emit(
          state.copyWith(
            isLoadingMore: false,
            searchResults: merged,
            searchCurrentPage: nextPage,
            searchTotalProducts: total ?? merged.length,
            searchHasMore: hasMore,
          ),
        );
      } else {
        final merged = List<MenuProduct>.from(state.products);
        final existingIds = merged.map((e) => e.id).toSet();
        for (final p in incoming) {
          if (existingIds.add(p.id)) merged.add(p);
        }
        emit(
          state.copyWith(
            isLoadingMore: false,
            products: merged,
            baseCurrentPage: nextPage,
            baseTotalProducts: total ?? merged.length,
            baseHasMore: hasMore,
          ),
        );
      }
    } catch (_) {
      if (!isClosed) emit(state.copyWith(isLoadingMore: false));
    }
  }

  Future<CustomerOrder?> fetchOrderDetail(
    String orderId, {
    required String orderNumber,
  }) async {
    try {
      final res = await _api.get<Map<String, dynamic>>(
        '${ApiEndpoints.customerOrders}/$orderId',
        queryParameters: {'orderNumber': orderNumber},
      );
      final data = res.data?['data'] as Map<String, dynamic>? ?? {};
      return CustomerOrder.fromJson(data);
    } catch (e) {
      _notify(
        'Could not load order details: ${formatErrorMessage(e)}',
        isError: true,
      );
      return null;
    }
  }

  Future<CustomerOrder?> rateProductInOrder({
    required CustomerOrder order,
    required String productId,
    required int rating,
    String? review,
  }) async {
    try {
      final res = await _api.post<Map<String, dynamic>>(
        '${ApiEndpoints.customerOrders}/${order.id}/rate',
        data: {
          'productId': productId,
          'rating': rating,
          'orderNumber': order.orderNumber,
          if (review != null && review.trim().isNotEmpty)
            'review': review.trim(),
        },
      );
      final data = res.data?['data'] as Map<String, dynamic>? ?? {};
      final stats = data['productStats'] as Map<String, dynamic>?;
      if (stats != null) {
        final nextAvg =
            double.tryParse(stats['averageRating']?.toString() ?? '0') ?? 0.0;
        final nextCount = (stats['ratingCount'] as num?)?.toInt() ?? 0;

        MenuProduct updateListItem(MenuProduct item) => item.id == productId
            ? item.copyWithRating(
                averageRating: nextAvg,
                ratingCount: nextCount,
              )
            : item;

        emit(
          state.copyWith(
            products: state.products.map(updateListItem).toList(),
            searchResults: state.searchResults?.map(updateListItem).toList(),
          ),
        );
      }

      final nextRatings = Map<String, int>.from(order.productRatings)
        ..[productId] = rating;
      final updatedOrder = order.copyWith(productRatings: nextRatings);
      if (state.activeOrder?.id == order.id) {
        emit(state.copyWith(activeOrder: updatedOrder));
      }
      _notify('Thanks for rating $rating ★!');
      return updatedOrder;
    } catch (e) {
      _notify(formatErrorMessage(e), isError: true);
      return null;
    }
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

  void setTakeaway(bool value) {
    emit(state.copyWith(isTakeaway: value));
  }

  String _cartKey(
    String productId, [
    String? variantName,
    List<String> addonNames = const [],
    String? cookingNote,
  ]) {
    final sortedAddons = List<String>.from(addonNames)..sort();
    final variantPart = variantName != null && variantName.isNotEmpty
        ? '::$variantName'
        : '';
    final addonPart = sortedAddons.isNotEmpty
        ? '::addons:${sortedAddons.join('+')}'
        : '';
    final noteClean = cookingNote?.trim() ?? '';
    final notePart = noteClean.isNotEmpty ? '::note:$noteClean' : '';
    return '$productId$variantPart$addonPart$notePart';
  }

  void addToCart(
    MenuProduct product, {
    int qty = 1,
    ProductVariant? variant,
    List<ProductAddon> addons = const [],
    String? cookingNote,
  }) {
    final cleanNote = cookingNote?.trim();
    final noteVal = (cleanNote != null && cleanNote.isNotEmpty)
        ? cleanNote
        : null;
    final key = _cartKey(
      product.id,
      variant?.name,
      addons.map((a) => a.name).toList(),
      noteVal,
    );
    final next = Map<String, CartLineItem>.from(state.cart);
    final existing = next[key];
    if (existing != null) {
      next[key] = existing.copyWith(qty: existing.qty + qty);
    } else {
      next[key] = CartLineItem(
        product: product,
        qty: qty,
        variant: variant,
        addons: addons,
        cookingNote: noteVal,
      );
    }
    emit(state.copyWith(cart: next));
  }

  void updateCartItemNote(String oldKey, String? cookingNote) {
    final existing = state.cart[oldKey];
    if (existing == null) return;
    final clean = cookingNote?.trim();
    final noteVal = (clean != null && clean.isNotEmpty) ? clean : null;
    final newKey = _cartKey(
      existing.product.id,
      existing.variant?.name,
      existing.addons.map((a) => a.name).toList(),
      noteVal,
    );
    final next = Map<String, CartLineItem>.from(state.cart);
    next.remove(oldKey);
    final targetExisting = next[newKey];
    if (targetExisting != null) {
      next[newKey] = targetExisting.copyWith(
        qty: targetExisting.qty + existing.qty,
      );
    } else {
      next[newKey] = existing.copyWith(
        cookingNote: noteVal,
        clearNote: noteVal == null,
      );
    }
    emit(state.copyWith(cart: next));
    _syncGroupCartOutbound(next);
  }

  void incrementProductInCart(MenuProduct product, {ProductVariant? variant}) {
    final next = Map<String, CartLineItem>.from(state.cart);
    if (variant != null) {
      final key = _cartKey(product.id, variant.name);
      final existing = next[key];
      next[key] = existing != null
          ? existing.copyWith(qty: existing.qty + 1)
          : CartLineItem(product: product, qty: 1, variant: variant);
      emit(state.copyWith(cart: next));
      _syncGroupCartOutbound(next);
      return;
    }

    final matchingKey = next.keys.lastWhere(
      (k) => k == product.id || k.startsWith('${product.id}::'),
      orElse: () => '',
    );
    if (matchingKey.isNotEmpty) {
      final existing = next[matchingKey]!;
      next[matchingKey] = existing.copyWith(qty: existing.qty + 1);
      emit(state.copyWith(cart: next));
      _syncGroupCartOutbound(next);
      return;
    }
    final defaultVariant = product.variants.isNotEmpty
        ? product.variants.first
        : null;
    final key = _cartKey(product.id, defaultVariant?.name);
    next[key] = CartLineItem(product: product, qty: 1, variant: defaultVariant);
    emit(state.copyWith(cart: next));
    _syncGroupCartOutbound(next);
    unawaited(fetchUpsellSuggestions(next));
  }

  void incrementCartItemByKey(String key) {
    final existing = state.cart[key];
    if (existing == null) return;
    final next = Map<String, CartLineItem>.from(state.cart);
    next[key] = existing.copyWith(qty: existing.qty + 1);
    emit(state.copyWith(cart: next));
    _syncGroupCartOutbound(next);
  }

  void decrementCartItemByKey(String key) {
    final existing = state.cart[key];
    if (existing == null) return;
    final next = Map<String, CartLineItem>.from(state.cart);
    if (existing.qty <= 1) {
      next.remove(key);
    } else {
      next[key] = existing.copyWith(qty: existing.qty - 1);
    }
    emit(state.copyWith(cart: next));
    _syncGroupCartOutbound(next);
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
    _syncGroupCartOutbound(next);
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
          couponError: formatErrorMessage(e),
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

    final itemsPayload = state.cart.values
        .map((e) => e.toOrderItemPayload())
        .toList();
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
        _notify('Could not add items: ${formatErrorMessage(e)}', isError: true);
        return false;
      }
    }

    try {
      final hotel = state.hotel;
      final table = state.table;
      final qr = _currentQr;

      double? customerLat;
      double? customerLng;
      if (hotel?.requireCustomerLocation == true &&
          hotel?.hasHotelLocation == true) {
        final pos = await LocationService.getCurrentPosition();
        customerLat = pos.latitude;
        customerLng = pos.longitude;
      }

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
        'customerName': guestName,
        'customerPhone': guestPhone,
        'isTakeaway': state.isTakeaway,
        if (customerLat != null && customerLng != null) ...{
          'customerLat': customerLat,
          'customerLng': customerLng,
        },
        if (state.appliedCoupon != null)
          'couponCode': state.appliedCoupon!.code,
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
      final slug = hotel?.slug ?? qr?.hotelId ?? '';
      await _saveActiveOrderRef(slug, order);

      emit(
        state.copyWith(
          submittingOrder: false,
          activeOrder: order,
          hotelHistory: history,
          activeSection: HotelMenuSection.currentOrder,
          addingToActiveOrder: false,
          isTakeaway: false,
          tipAmount: 0.0,
          cart: const {},
          clearCoupon: true,
          clearCouponError: true,
        ),
      );
      _saveCart(const {});
      _notify('Order #${order.orderNumber} sent to kitchen!');
      return true;
    } catch (e) {
      emit(state.copyWith(submittingOrder: false));
      _notify('Order failed: ${formatErrorMessage(e)}', isError: true);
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
      _notify('Could not update tip: ${formatErrorMessage(e)}', isError: true);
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
      final paidOrder = await fetchOrderDetail(
        orderId,
        orderNumber: orderNumber,
      );
      if (paidOrder != null && !isClosed) {
        final history = await _saveOrderToHistory(paidOrder);
        if (state.activeOrder?.id == orderId) {
          emit(state.copyWith(activeOrder: paidOrder, hotelHistory: history));
        } else {
          emit(state.copyWith(hotelHistory: history));
        }
      }
      if (_currentQr != null) await loadMenu(_currentQr);
    } catch (e) {
      _notify('Payment failed: ${formatErrorMessage(e)}', isError: true);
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
        _notify(
          '${updatedProduct.name} just went out of stock!',
          isError: true,
        );
      }
      return;
    }

    emit(state.copyWith(products: nextProducts, cart: nextCart));
  }

  void _onOrderStatusUpdated(Map<String, dynamic> event) {
    final orderId = event['orderId']?.toString();
    final newStatus = event['status']?.toString().toUpperCase();
    if (orderId == null || newStatus == null) return;

    final rawWaiter = event['waiter'] as Map<String, dynamic>?;
    final assignedWaiter = rawWaiter != null
        ? AssignedWaiter.fromJson(rawWaiter)
        : null;

    final active = state.activeOrder;
    final matchedActive = active != null && active.id == orderId;
    final nextActive = matchedActive
        ? active.copyWith(
            status: newStatus,
            updatedAt: event['updatedAt']?.toString(),
            waiter: assignedWaiter,
          )
        : active;

    final nextHistory = state.hotelHistory
        .map((h) => h.orderId == orderId ? h.copyWith(status: newStatus) : h)
        .toList();

    emit(state.copyWith(activeOrder: nextActive, hotelHistory: nextHistory));
    _updateStoredHistoryStatus(orderId, newStatus);
    if (nextActive != null && (nextActive.isPaid || nextActive.isCancelled)) {
      final slug = state.hotel?.slug ?? _currentQr?.hotelId ?? '';
      _saveActiveOrderRef(slug, null);
    }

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
      if (updated.isPaid || updated.isCancelled) {
        final slug = state.hotel?.slug ?? _currentQr?.hotelId ?? '';
        _saveActiveOrderRef(slug, null);
      }
    }
  }

  Future<void> _saveActiveOrderRef(
    String hotelSlug,
    CustomerOrder? order,
  ) async {
    if (hotelSlug.isEmpty) return;
    final prefs = await SharedPreferences.getInstance();
    final key = 'hotelflow_active_order_$hotelSlug';
    if (order == null || order.isPaid || order.isCancelled) {
      await prefs.remove(key);
      return;
    }
    await prefs.setString(key, jsonEncode(order.toJson()));
  }

  Future<void> _restoreActiveOrderIfAny(String hotelSlug) async {
    if (hotelSlug.isEmpty || state.activeOrder != null) return;
    final prefs = await SharedPreferences.getInstance();
    final key = 'hotelflow_active_order_$hotelSlug';
    final raw = prefs.getString(key);
    if (raw == null || raw.isEmpty) return;
    try {
      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      final id = decoded['id']?.toString() ?? '';
      final orderNo = decoded['orderNumber']?.toString() ?? '';
      if (id.isEmpty || orderNo.isEmpty) return;

      // Show cached order immediately so refresh never blanks the order screen
      if (decoded['status'] != null && !isClosed) {
        final cached = CustomerOrder.fromJson(decoded);
        if (!cached.isPaid && !cached.isCancelled) {
          emit(
            state.copyWith(
              activeOrder: cached,
              activeSection: HotelMenuSection.currentOrder,
            ),
          );
        }
      }

      final res = await _api.get<Map<String, dynamic>>(
        '${ApiEndpoints.customerOrders}/$id',
        queryParameters: {'orderNumber': orderNo},
      );
      final rawData = res.data?['data'] as Map<String, dynamic>?;
      final orderMap = rawData?['order'] as Map<String, dynamic>? ?? rawData;
      if (orderMap == null || isClosed) return;
      final restored = CustomerOrder.fromJson(orderMap);
      if (restored.isPaid || restored.isCancelled) {
        await prefs.remove(key);
        if (!isClosed) {
          emit(state.copyWith(clearActiveOrder: true));
        }
        return;
      }
      await prefs.setString(key, jsonEncode(restored.toJson()));
      await RealtimeSocketService.joinOrder(restored.id);
      if (!isClosed) {
        emit(
          state.copyWith(
            activeOrder: restored,
            activeSection: HotelMenuSection.currentOrder,
          ),
        );
      }
    } on DioException catch (e) {
      if (e.response?.statusCode == 404) {
        await prefs.remove(key);
      }
    } catch (_) {
      // Keep cached active order on transient errors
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

  Future<void> fetchAllProductsForMenuCard() async {
    final hotelId = state.hotel?.id;
    if (hotelId == null || hotelId.isEmpty) return;
    if (!state.baseHasMore) return;

    var nextPage = state.baseCurrentPage + 1;
    var hasMore = state.baseHasMore;
    final merged = List<MenuProduct>.from(state.products);
    final existingIds = merged.map((e) => e.id).toSet();

    try {
      while (hasMore && nextPage <= 15 && !isClosed) {
        final res = await _api.get<Map<String, dynamic>>(
          '${ApiEndpoints.publicHotels}/$hotelId/products',
          queryParameters: {'page': nextPage, 'limit': _pageSize},
        );
        final data = res.data?['data'] as Map<String, dynamic>? ?? {};
        final rawList = data['products'] as List<dynamic>? ?? [];
        for (final raw in rawList.whereType<Map<String, dynamic>>()) {
          final item = MenuProduct.fromJson(raw);
          if (existingIds.add(item.id)) merged.add(item);
        }
        final pag = data['pagination'] as Map<String, dynamic>? ?? const {};
        hasMore = pag['hasMore'] == true;
        nextPage++;
      }
      if (!isClosed) {
        emit(
          state.copyWith(
            products: merged,
            baseCurrentPage: nextPage - 1,
            baseTotalProducts: merged.length,
            baseHasMore: false,
          ),
        );
      }
    } catch (_) {}
  }

  List<MenuProduct> _computeSmartLocalUpsells(
    Map<String, CartLineItem> activeCart,
    List<MenuProduct> existingUpsells,
  ) {
    final inCartIds = activeCart.values.map((e) => e.product.id).toSet();
    final cartNames = activeCart.values
        .map((e) => e.product.name.toLowerCase())
        .join(' ');

    final hasGravyOrMain = RegExp(
      r'paneer|masala|curry|kadai|korma|dal|sabji|bhaji|chicken|mutton|gravy|palak|kofta',
    ).hasMatch(cartNames);
    final hasBiryaniOrThali = RegExp(
      r'biryani|pulao|pulav|thali|rice|khichdi',
    ).hasMatch(cartNames);
    final hasBreadInCart = RegExp(
      r'roti|naan|nan|chapati|paratha|kulcha|bhakri|fulka|phulka',
    ).hasMatch(cartNames);

    int scoreCandidate(MenuProduct p) {
      final n = p.name.toLowerCase();
      var score = 1;
      final isBread = RegExp(
        r'roti|naan|nan|chapati|paratha|kulcha|bhakri|fulka|phulka',
      ).hasMatch(n);
      final isDrink = RegExp(
        r'chaas|buttermilk|lassi|coke|pepsi|sprite|fanta|thums|soda|juice|lemon|water|chai|tea|coffee|drink',
      ).hasMatch(n);
      final isSide = RegExp(
        r'raita|papad|salad|curd|dahi|rice|jeera',
      ).hasMatch(n);
      final isSweet = RegExp(
        r'gulab|jamun|rasgulla|ice|kulfi|sweet|halwa|dessert',
      ).hasMatch(n);

      if (hasGravyOrMain && !hasBreadInCart && isBread) score += 50;
      if (hasGravyOrMain && isSide) score += 30;
      if (hasBiryaniOrThali && isSide) score += 45;
      if (isDrink) score += 25;
      if (isSweet) score += 20;
      if (isBread) score += 15;
      return score;
    }

    final merged = <String, MenuProduct>{
      for (final p in existingUpsells)
        if (!inCartIds.contains(p.id) && !p.isDisabled) p.id: p,
    };

    if (merged.length < 5) {
      final candidates = state.products
          .where((p) => !inCartIds.contains(p.id) && !p.isDisabled)
          .toList()
        ..sort((a, b) => scoreCandidate(b).compareTo(scoreCandidate(a)));

      for (final p in candidates) {
        if (merged.length >= 5) break;
        if (scoreCandidate(p) > 1 || merged.length < 3) {
          merged.putIfAbsent(p.id, () => p);
        }
      }
    }

    return merged.values.take(5).toList();
  }

  Future<void> fetchUpsellSuggestions([
    Map<String, CartLineItem>? cartMap,
  ]) async {
    final hotelId = state.hotel?.id;
    final activeCart = cartMap ?? state.cart;
    if (hotelId == null || hotelId.isEmpty || activeCart.isEmpty) {
      if (!isClosed && state.upsellProducts.isNotEmpty) {
        emit(state.copyWith(upsellProducts: const []));
      }
      return;
    }

    List<MenuProduct> backendItems = const [];
    try {
      final ids = activeCart.values.map((e) => e.product.id).toSet().join(',');
      final res = await _api.get<Map<String, dynamic>>(
        '${ApiEndpoints.publicHotels}/$hotelId/upsells',
        queryParameters: {'productIds': ids},
      );
      final raw = res.data?['data'] as List<dynamic>? ?? [];
      backendItems = raw
          .whereType<Map<String, dynamic>>()
          .map(MenuProduct.fromJson)
          .where((p) => !activeCart.values.any((c) => c.product.id == p.id))
          .toList();
    } catch (_) {}

    final combined = _computeSmartLocalUpsells(activeCart, backendItems);
    if (!isClosed) {
      emit(state.copyWith(upsellProducts: combined));
    }
  }

  Future<void> toggleGroupCart() async {
    final hotelId = state.hotel?.id;
    final tableId = state.table?.id;
    if (hotelId == null || tableId == null) return;
    final nextEnabled = !state.groupCartEnabled;
    emit(state.copyWith(groupCartEnabled: nextEnabled));

    if (!nextEnabled) {
      await _tableCartSub?.cancel();
      _tableCartSub = null;
      _notify('Group Table Cart turned off (using personal cart).');
      return;
    }

    await _tableCartSub?.cancel();
    _tableCartSub = RealtimeSocketService.tableCartUpdates.listen((event) {
      if (event['hotelId']?.toString() != hotelId ||
          event['tableId']?.toString() != tableId ||
          !state.groupCartEnabled) {
        return;
      }
      final rawItems = event['items'] as List<dynamic>? ?? [];
      if (rawItems.isEmpty && state.cart.isNotEmpty) {
        // Push our existing local cart up when joining an empty group cart
        _syncGroupCartOutbound(state.cart);
        return;
      }
      _applyingRemoteGroupCart = true;
      try {
        final next = <String, CartLineItem>{};
        for (final raw in rawItems.whereType<Map<String, dynamic>>()) {
          final pid = raw['productId']?.toString() ?? '';
          final match = state.products.where((p) => p.id == pid).firstOrNull;
          if (match == null) continue;
          final vName = raw['variantName']?.toString();
          final variant = vName == null
              ? null
              : match.variants.where((v) => v.name == vName).firstOrNull;
          final note = raw['cookingNote']?.toString();
          final key = _cartKey(match.id, variant?.name, const [], note);
          next[key] = CartLineItem(
            product: match,
            qty: (raw['qty'] as num?)?.toInt() ?? 1,
            variant: variant,
            cookingNote: note,
          );
        }
        emit(state.copyWith(cart: next));
      } finally {
        _applyingRemoteGroupCart = false;
      }
    });
    await RealtimeSocketService.joinTableCart(hotelId, tableId);
    _notify(
      'Group Table Cart LIVE! Friends at Table ${state.table!.tableNumber} can add dishes together.',
    );
  }

  Future<void> _saveCart(Map<String, CartLineItem> cart) async {
    final hotelId = state.hotel?.id ?? '';
    if (hotelId.isEmpty) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      final key = 'dineease_cart_$hotelId';
      if (cart.isEmpty) {
        await prefs.remove(key);
        return;
      }
      final encoded = jsonEncode(
        cart.map((k, item) {
          return MapEntry(k, {
            'product': item.product.raw,
            'qty': item.qty,
            if (item.variant != null) 'variantName': item.variant!.name,
            if (item.addons.isNotEmpty)
              'addonNames': item.addons.map((a) => a.name).toList(),
            if (item.cookingNote != null) 'cookingNote': item.cookingNote,
          });
        }),
      );
      await prefs.setString(key, encoded);
    } catch (_) {}
  }

  Future<void> _restoreCart(String hotelId) async {
    if (hotelId.isEmpty) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString('dineease_cart_$hotelId');
      if (raw == null || raw.isEmpty) return;
      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      final restored = <String, CartLineItem>{};
      for (final entry in decoded.entries) {
        final m = entry.value as Map<String, dynamic>;
        final productJson = m['product'] as Map<String, dynamic>?;
        if (productJson == null) continue;
        final product = MenuProduct.fromJson(productJson);
        final qty = (m['qty'] as num?)?.toInt() ?? 1;
        if (qty <= 0) continue;
        final variantName = m['variantName']?.toString();
        ProductVariant? variant;
        if (variantName != null && variantName.isNotEmpty) {
          variant = product.variants
              .where((v) => v.name == variantName)
              .firstOrNull;
        }
        final addonNames = (m['addonNames'] as List<dynamic>? ?? const [])
            .map((e) => e.toString())
            .toSet();
        final addons = product.addons
            .where((a) => addonNames.contains(a.name))
            .toList();
        restored[entry.key] = CartLineItem(
          product: product,
          qty: qty,
          variant: variant,
          addons: addons,
          cookingNote: m['cookingNote']?.toString(),
        );
      }
      if (restored.isNotEmpty) {
        emit(state.copyWith(cart: restored));
        unawaited(fetchUpsellSuggestions(restored));
      }
    } catch (_) {}
  }

  void _syncGroupCartOutbound(Map<String, CartLineItem> nextCart) {
    if (!_applyingRemoteGroupCart) {
      _saveCart(nextCart);
      unawaited(fetchUpsellSuggestions(nextCart));
    }
    if (!state.groupCartEnabled || _applyingRemoteGroupCart) return;
    final hotelId = state.hotel?.id;
    final tableId = state.table?.id;
    if (hotelId == null || tableId == null) return;
    final serialized = nextCart.values
        .map(
          (e) => {
            'productId': e.product.id,
            'qty': e.qty,
            if (e.variant != null) 'variantName': e.variant!.name,
            if (e.cookingNote != null && e.cookingNote!.isNotEmpty)
              'cookingNote': e.cookingNote,
          },
        )
        .toList();
    RealtimeSocketService.emitTableCartSet(
      hotelId: hotelId,
      tableId: tableId,
      items: serialized,
    );
  }
}
