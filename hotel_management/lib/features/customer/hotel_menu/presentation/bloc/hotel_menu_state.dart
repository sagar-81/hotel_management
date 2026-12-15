import 'package:equatable/equatable.dart';
import 'package:hotel_management/features/customer/hotel_menu/data/models/hotel_menu_models.dart';

enum HotelMenuSection { menu, currentOrder, pastOrders }

class HotelMenuState extends Equatable {
  const HotelMenuState({
    this.isLoading = true,
    this.error,
    this.hotel,
    this.table,
    this.categories = const [],
    this.products = const [],
    this.faqs = const [],
    this.selectedCategoryId = 'ALL',
    this.activeSection = HotelMenuSection.menu,
    this.cart = const {},
    this.appliedCoupon,
    this.applyingCoupon = false,
    this.couponError,
    this.tipAmount = 0.0,
    this.addingToActiveOrder = false,
    this.submittingOrder = false,
    this.activeOrder,
    this.hotelHistory = const [],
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
  final List<HotelFaqItem> faqs;
  final String selectedCategoryId;
  final HotelMenuSection activeSection;
  final Map<String, CartLineItem> cart;
  final CouponValidationResult? appliedCoupon;
  final bool applyingCoupon;
  final String? couponError;
  final double tipAmount;
  final bool addingToActiveOrder;
  final bool submittingOrder;
  final CustomerOrder? activeOrder;
  final List<HotelHistoryEntry> hotelHistory;
  final String? snackMessage;
  final bool snackIsError;
  final int snackId;

  int get cartCount => cart.values.fold(0, (sum, e) => sum + e.qty);
  double get cartTotal => cart.values.fold(0.0, (sum, e) => sum + e.lineTotal);
  double get couponDiscount => appliedCoupon?.discountAmount ?? 0.0;

  List<MenuProduct> get visibleProducts => selectedCategoryId == 'ALL'
      ? products
      : products.where((p) => p.categoryId == selectedCategoryId).toList();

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
    bool? addingToActiveOrder,
    bool? submittingOrder,
    CustomerOrder? activeOrder,
    bool clearActiveOrder = false,
    List<HotelHistoryEntry>? hotelHistory,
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
      faqs: faqs ?? this.faqs,
      selectedCategoryId: selectedCategoryId ?? this.selectedCategoryId,
      activeSection: activeSection ?? this.activeSection,
      cart: cart ?? this.cart,
      appliedCoupon: clearCoupon ? null : (appliedCoupon ?? this.appliedCoupon),
      applyingCoupon: applyingCoupon ?? this.applyingCoupon,
      couponError: clearCouponError ? null : (couponError ?? this.couponError),
      tipAmount: tipAmount ?? this.tipAmount,
      addingToActiveOrder: addingToActiveOrder ?? this.addingToActiveOrder,
      submittingOrder: submittingOrder ?? this.submittingOrder,
      activeOrder: clearActiveOrder ? null : (activeOrder ?? this.activeOrder),
      hotelHistory: hotelHistory ?? this.hotelHistory,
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
    faqs,
    selectedCategoryId,
    activeSection,
    cart,
    appliedCoupon,
    applyingCoupon,
    couponError,
    tipAmount,
    addingToActiveOrder,
    submittingOrder,
    activeOrder,
    hotelHistory,
    snackId,
  ];
}
