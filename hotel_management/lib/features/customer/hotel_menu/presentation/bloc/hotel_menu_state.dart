import 'package:equatable/equatable.dart';
import 'package:hotel_management/features/customer/hotel_menu/data/models/hotel_menu_models.dart';

enum HotelMenuSection { menu, currentOrder, pastOrders }

enum MenuSortOption {
  recommended('Default', ''),
  topRated('Top Rated ★', 'rating_desc'),
  priceLowToHigh('Price: Low → High', 'price_asc'),
  priceHighToLow('Price: High → Low', 'price_desc');

  const MenuSortOption(this.label, this.apiValue);
  final String label;
  final String apiValue;
}

class HotelMenuState extends Equatable {
  const HotelMenuState({
    this.isLoading = true,
    this.error,
    this.hotel,
    this.table,
    this.categories = const [],
    this.products = const [],
    this.searchResults,
    this.isSearching = false,
    this.isLoadingMore = false,
    this.baseCurrentPage = 1,
    this.baseTotalProducts = 0,
    this.baseHasMore = false,
    this.searchCurrentPage = 1,
    this.searchTotalProducts = 0,
    this.searchHasMore = false,
    this.searchQuery = '',
    this.dietaryFilter = 'ALL',
    this.sortOption = MenuSortOption.recommended,
    this.faqs = const [],
    this.selectedCategoryId = 'ALL',
    this.activeSection = HotelMenuSection.menu,
    this.cart = const {},
    this.appliedCoupon,
    this.applyingCoupon = false,
    this.couponError,
    this.tipAmount = 0.0,
    this.isTakeaway = false,
    this.addingToActiveOrder = false,
    this.submittingOrder = false,
    this.activeOrder,
    this.hotelHistory = const [],
    this.groupCartEnabled = false,
    this.upsellProducts = const [],
    this.snackMessage,
    this.snackIsError = false,
    this.snackId = 0,
  });

  final bool isLoading;
  final String? error;
  final PublicHotelInfo? hotel;
  final PublicTableInfo? table;
  final List<MenuCategory> categories;
  final List<MenuProduct> products;
  final List<MenuProduct>? searchResults;
  final bool isSearching;
  final bool isLoadingMore;
  final int baseCurrentPage;
  final int baseTotalProducts;
  final bool baseHasMore;
  final int searchCurrentPage;
  final int searchTotalProducts;
  final bool searchHasMore;
  final String searchQuery;
  final String dietaryFilter;
  final MenuSortOption sortOption;
  final List<HotelFaqItem> faqs;
  final String selectedCategoryId;
  final HotelMenuSection activeSection;
  final Map<String, CartLineItem> cart;
  final CouponValidationResult? appliedCoupon;
  final bool applyingCoupon;
  final String? couponError;
  final double tipAmount;
  final bool isTakeaway;
  final bool addingToActiveOrder;
  final bool submittingOrder;
  final CustomerOrder? activeOrder;
  final List<HotelHistoryEntry> hotelHistory;
  final bool groupCartEnabled;
  final List<MenuProduct> upsellProducts;
  final String? snackMessage;
  final bool snackIsError;
  final int snackId;

  int get cartCount => cart.values.fold(0, (sum, e) => sum + e.qty);
  double get cartTotal => cart.values.fold(0.0, (sum, e) => sum + e.lineTotal);
  double get couponDiscount => appliedCoupon?.discountAmount ?? 0.0;
  bool get hasMoreVisibleProducts =>
      searchResults != null ? searchHasMore : baseHasMore;
  int get activeFilterCount {
    var count = 0;
    if (selectedCategoryId != 'ALL') count++;
    if (dietaryFilter != 'ALL') count++;
    if (sortOption != MenuSortOption.recommended) count++;
    return count;
  }

  double _effectiveMinPrice(MenuProduct p) {
    if (p.variants.isEmpty) return p.price;
    final prices = p.variants
        .map((v) => (p.price + v.priceDelta).clamp(0.0, 99999999.0))
        .toList()
      ..sort();
    return prices.first;
  }

  List<MenuProduct> get visibleProducts {
    final source = searchResults ?? products;
    final q = searchQuery.trim().toLowerCase();
    final filtered = source.where((p) {
      if (selectedCategoryId != 'ALL' && p.categoryId != selectedCategoryId) {
        return false;
      }
      if (dietaryFilter == 'VEG' && !p.isVeg) return false;
      if (dietaryFilter == 'NON_VEG' && p.isVeg) return false;
      if (q.isNotEmpty) {
        final nameMatch = p.name.toLowerCase().contains(q);
        final localMatch = (p.nameLocal ?? '').toLowerCase().contains(q);
        final descMatch = (p.description ?? '').toLowerCase().contains(q);
        final rawIngs =
            (p.raw['ingredients'] as List<dynamic>? ?? const [])
                .map((e) => e.toString().toLowerCase())
                .join(' ');
        if (!nameMatch && !localMatch && !descMatch && !rawIngs.contains(q)) {
          return false;
        }
      }
      return true;
    }).toList();

    switch (sortOption) {
      case MenuSortOption.recommended:
        break;
      case MenuSortOption.priceLowToHigh:
        filtered.sort(
          (a, b) => _effectiveMinPrice(a).compareTo(_effectiveMinPrice(b)),
        );
      case MenuSortOption.priceHighToLow:
        filtered.sort(
          (a, b) => _effectiveMinPrice(b).compareTo(_effectiveMinPrice(a)),
        );
      case MenuSortOption.topRated:
        filtered.sort((a, b) {
          final byAvg = b.averageRating.compareTo(a.averageRating);
          if (byAvg != 0) return byAvg;
          return b.ratingCount.compareTo(a.ratingCount);
        });
    }
    return filtered;
  }

  int productQtyInCart(String productId) => cart.values.fold(
    0,
    (sum, e) => e.product.id == productId ? sum + e.qty : sum,
  );

  HotelMenuState copyWith({
    bool? isLoading,
    String? error,
    bool clearError = false,
    PublicHotelInfo? hotel,
    PublicTableInfo? table,
    bool clearTable = false,
    List<MenuCategory>? categories,
    List<MenuProduct>? products,
    List<MenuProduct>? searchResults,
    bool clearSearchResults = false,
    bool? isSearching,
    bool? isLoadingMore,
    int? baseCurrentPage,
    int? baseTotalProducts,
    bool? baseHasMore,
    int? searchCurrentPage,
    int? searchTotalProducts,
    bool? searchHasMore,
    String? searchQuery,
    String? dietaryFilter,
    MenuSortOption? sortOption,
    List<HotelFaqItem>? faqs,
    String? selectedCategoryId,
    HotelMenuSection? activeSection,
    Map<String, CartLineItem>? cart,
    CouponValidationResult? appliedCoupon,
    bool clearCoupon = false,
    bool? applyingCoupon,
    String? couponError,
    bool clearCouponError = false,
    double? tipAmount,
    bool? isTakeaway,
    bool? addingToActiveOrder,
    bool? submittingOrder,
    CustomerOrder? activeOrder,
    bool clearActiveOrder = false,
    List<HotelHistoryEntry>? hotelHistory,
    bool? groupCartEnabled,
    List<MenuProduct>? upsellProducts,
    String? snackMessage,
    bool? snackIsError,
    int? snackId,
  }) {
    return HotelMenuState(
      isLoading: isLoading ?? this.isLoading,
      error: clearError ? null : (error ?? this.error),
      hotel: hotel ?? this.hotel,
      table: clearTable ? null : (table ?? this.table),
      categories: categories ?? this.categories,
      products: products ?? this.products,
      searchResults:
          clearSearchResults ? null : (searchResults ?? this.searchResults),
      isSearching: isSearching ?? this.isSearching,
      isLoadingMore: isLoadingMore ?? this.isLoadingMore,
      baseCurrentPage: baseCurrentPage ?? this.baseCurrentPage,
      baseTotalProducts: baseTotalProducts ?? this.baseTotalProducts,
      baseHasMore: baseHasMore ?? this.baseHasMore,
      searchCurrentPage: searchCurrentPage ?? this.searchCurrentPage,
      searchTotalProducts: searchTotalProducts ?? this.searchTotalProducts,
      searchHasMore: searchHasMore ?? this.searchHasMore,
      searchQuery: searchQuery ?? this.searchQuery,
      dietaryFilter: dietaryFilter ?? this.dietaryFilter,
      sortOption: sortOption ?? this.sortOption,
      faqs: faqs ?? this.faqs,
      selectedCategoryId: selectedCategoryId ?? this.selectedCategoryId,
      activeSection: activeSection ?? this.activeSection,
      cart: cart ?? this.cart,
      appliedCoupon: clearCoupon ? null : (appliedCoupon ?? this.appliedCoupon),
      applyingCoupon: applyingCoupon ?? this.applyingCoupon,
      couponError: clearCouponError ? null : (couponError ?? this.couponError),
      tipAmount: tipAmount ?? this.tipAmount,
      isTakeaway: isTakeaway ?? this.isTakeaway,
      addingToActiveOrder: addingToActiveOrder ?? this.addingToActiveOrder,
      submittingOrder: submittingOrder ?? this.submittingOrder,
      activeOrder: clearActiveOrder ? null : (activeOrder ?? this.activeOrder),
      hotelHistory: hotelHistory ?? this.hotelHistory,
      groupCartEnabled: groupCartEnabled ?? this.groupCartEnabled,
      upsellProducts: upsellProducts ?? this.upsellProducts,
      snackMessage: snackMessage,
      snackIsError: snackIsError ?? false,
      snackId: snackId ?? this.snackId,
    );
  }

  @override
  List<Object?> get props => [
    isLoading,
    error,
    hotel,
    table,
    categories,
    products,
    searchResults,
    isSearching,
    isLoadingMore,
    baseCurrentPage,
    baseTotalProducts,
    baseHasMore,
    searchCurrentPage,
    searchTotalProducts,
    searchHasMore,
    searchQuery,
    dietaryFilter,
    sortOption,
    faqs,
    selectedCategoryId,
    activeSection,
    cart,
    appliedCoupon,
    applyingCoupon,
    couponError,
    tipAmount,
    isTakeaway,
    addingToActiveOrder,
    submittingOrder,
    activeOrder,
    hotelHistory,
    groupCartEnabled,
    upsellProducts,
    snackId,
  ];
}
