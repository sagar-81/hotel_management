import 'package:equatable/equatable.dart';
import 'package:hotel_management/core/utils/media_url.dart';

class HotelTimingStatus extends Equatable {
  const HotelTimingStatus({
    this.hasHours = false,
    this.isOpen = true,
    this.isClosingSoon = false,
    this.status = 'OPEN',
    this.minsToClose,
    this.openTimeLabel,
    this.closeTimeLabel,
    this.message,
  });

  final bool hasHours;
  final bool isOpen;
  final bool isClosingSoon;
  final String status;
  final int? minsToClose;
  final String? openTimeLabel;
  final String? closeTimeLabel;
  final String? message;

  factory HotelTimingStatus.fromJson(Map<String, dynamic> json) {
    return HotelTimingStatus(
      hasHours: json['hasHours'] == true,
      isOpen: json['isOpen'] != false,
      isClosingSoon: json['isClosingSoon'] == true,
      status: json['status']?.toString() ?? 'OPEN',
      minsToClose: (json['minsToClose'] as num?)?.toInt(),
      openTimeLabel: json['openTimeLabel']?.toString(),
      closeTimeLabel: json['closeTimeLabel']?.toString(),
      message: json['message']?.toString(),
    );
  }

  @override
  List<Object?> get props => [
    hasHours,
    isOpen,
    isClosingSoon,
    status,
    minsToClose,
    openTimeLabel,
    closeTimeLabel,
    message,
  ];
}

class PublicHotelInfo extends Equatable {
  const PublicHotelInfo({
    required this.id,
    required this.name,
    required this.slug,
    required this.currency,
    required this.taxRate,
    this.ownerName,
    this.ownerMobile,
    this.contactPhone,
    this.contactEmail,
    this.address,
    this.city,
    this.state,
    this.country,
    this.postalCode,
    this.category,
    this.logoUrl,
    this.coverImageUrl,
    this.images = const [],
    this.paymentMode = 'DIRECT_UPI',
    this.upiId,
    this.upiPayeeName,
    this.googleReviewUrl,
    this.gstEnabled = false,
    this.gstPercentage = 0.0,
    this.platformFeeEnabled = false,
    this.platformFeeAmount = 0.0,
    this.openTime,
    this.closeTime,
    this.closingAlertMinutes = 30,
    this.lastOrderCutoffMinutes = 0,
    this.requireCustomerLocation = false,
    this.orderRadiusMeters = 200,
    this.hasHotelLocation = false,
    this.timingState,
    this.termsAndConditions,
    this.privacyPolicy,
  });

  final String id;
  final String name;
  final String slug;
  final String currency;
  final double taxRate;
  final String? ownerName;
  final String? ownerMobile;
  final String? contactPhone;
  final String? contactEmail;
  final String? address;
  final String? city;
  final String? state;
  final String? country;
  final String? postalCode;
  final String? category;
  final String? logoUrl;
  final String? coverImageUrl;
  final List<String> images;
  final String paymentMode;
  final String? upiId;
  final String? upiPayeeName;
  final String? googleReviewUrl;
  final bool gstEnabled;
  final double gstPercentage;
  final bool platformFeeEnabled;
  final double platformFeeAmount;
  final String? openTime;
  final String? closeTime;
  final int closingAlertMinutes;
  final int lastOrderCutoffMinutes;
  final bool requireCustomerLocation;
  final int orderRadiusMeters;
  final bool hasHotelLocation;
  final HotelTimingStatus? timingState;
  final String? termsAndConditions;
  final String? privacyPolicy;

  static int? _parseHhMm(String? raw) {
    if (raw == null || raw.trim().isEmpty) return null;
    final m = RegExp(r'^([01]?\d|2[0-3]):([0-5]\d)$').firstMatch(raw.trim());
    if (m == null) return null;
    return int.parse(m.group(1)!) * 60 + int.parse(m.group(2)!);
  }

  static String _fmt12h(int totalMins) {
    final norm = ((totalMins % 1440) + 1440) % 1440;
    final h24 = norm ~/ 60;
    final mins = norm % 60;
    final period = h24 >= 12 ? 'PM' : 'AM';
    final h12 = h24 % 12 == 0 ? 12 : h24 % 12;
    return '$h12:${mins.toString().padLeft(2, '0')} $period';
  }

  /// Evaluates live open / closing-soon / closed status against current device clock,
  /// matching backend `evaluateHotelTimingStatus` rules.
  HotelTimingStatus evaluateLiveTiming([DateTime? nowOverride]) {
    final openMins = _parseHhMm(openTime);
    final closeMins = _parseHhMm(closeTime);
    if (openMins == null || closeMins == null || openMins == closeMins) {
      return timingState ?? const HotelTimingStatus();
    }

    final now = nowOverride ?? DateTime.now();
    final nowMins = now.hour * 60 + now.minute;
    final bool withinWindow;
    var minsToClose = 0;

    if (openMins < closeMins) {
      withinWindow = nowMins >= openMins && nowMins < closeMins;
      if (withinWindow) minsToClose = closeMins - nowMins;
    } else {
      withinWindow = nowMins >= openMins || nowMins < closeMins;
      if (withinWindow) {
        minsToClose =
            nowMins >= openMins ? (1440 - nowMins + closeMins) : (closeMins - nowMins);
      }
    }

    final openLabel = _fmt12h(openMins);
    final closeLabel = _fmt12h(closeMins);

    if (!withinWindow) {
      return HotelTimingStatus(
        hasHours: true,
        isOpen: false,
        status: 'CLOSED',
        minsToClose: 0,
        openTimeLabel: openLabel,
        closeTimeLabel: closeLabel,
        message: 'Hotel is currently closed. Open hours: $openLabel – $closeLabel.',
      );
    }

    if (lastOrderCutoffMinutes > 0 && minsToClose <= lastOrderCutoffMinutes) {
      final cutoffLabel = _fmt12h(closeMins - lastOrderCutoffMinutes);
      return HotelTimingStatus(
        hasHours: true,
        isOpen: false,
        status: 'CLOSED_CUTOFF',
        minsToClose: minsToClose,
        openTimeLabel: openLabel,
        closeTimeLabel: closeLabel,
        message:
            'Hotel is closed for new orders (last orders closed at $cutoffLabel, $lastOrderCutoffMinutes min before $closeLabel closing).',
      );
    }

    if (closingAlertMinutes > 0 && minsToClose <= closingAlertMinutes) {
      return HotelTimingStatus(
        hasHours: true,
        isOpen: true,
        isClosingSoon: true,
        status: 'CLOSING_SOON',
        minsToClose: minsToClose,
        openTimeLabel: openLabel,
        closeTimeLabel: closeLabel,
        message:
            'Hurry! Hotel closes soon at $closeLabel ($minsToClose min remaining).',
      );
    }

    return HotelTimingStatus(
      hasHours: true,
      isOpen: true,
      status: 'OPEN',
      minsToClose: minsToClose,
      openTimeLabel: openLabel,
      closeTimeLabel: closeLabel,
    );
  }

  String? get effectivePhone =>
      (contactPhone != null && contactPhone!.trim().isNotEmpty)
      ? contactPhone
      : ownerMobile;

  String get fullFormattedAddress {
    final parts = <String>[
      if (address != null && address!.trim().isNotEmpty) address!.trim(),
      if (city != null && city!.trim().isNotEmpty) city!.trim(),
      if (state != null && state!.trim().isNotEmpty) state!.trim(),
      if (postalCode != null && postalCode!.trim().isNotEmpty)
        postalCode!.trim(),
      if (country != null && country!.trim().isNotEmpty) country!.trim(),
    ];
    return parts.join(', ');
  }

  List<String> get galleryImages {
    final result = <String>[];
    if (coverImageUrl != null && coverImageUrl!.trim().isNotEmpty) {
      result.add(coverImageUrl!.trim());
    }
    for (final img in images) {
      if (img.trim().isNotEmpty && !result.contains(img.trim())) {
        result.add(img.trim());
      }
    }
    return result;
  }

  factory PublicHotelInfo.fromJson(Map<String, dynamic> json) {
    final rawImgs = resolveMediaUrlList(json['images']);
    final logo = resolveMediaUrl(json['logoUrl']?.toString());
    final cover = resolveMediaUrl(json['coverImageUrl']?.toString());
    return PublicHotelInfo(
      id: json['id']?.toString() ?? '',
      name: json['name']?.toString() ?? 'Hotel Menu',
      slug: json['slug']?.toString() ?? '',
      currency: json['currency']?.toString() ?? 'INR',
      taxRate: double.tryParse(json['taxRate']?.toString() ?? '0') ?? 0.0,
      ownerName: json['ownerName']?.toString(),
      ownerMobile: json['ownerMobile']?.toString(),
      contactPhone: json['contactPhone']?.toString(),
      contactEmail: json['contactEmail']?.toString(),
      address: json['address']?.toString(),
      city: json['city']?.toString(),
      state: json['state']?.toString(),
      country: json['country']?.toString(),
      postalCode: json['postalCode']?.toString(),
      category: json['category']?.toString(),
      logoUrl: logo.isNotEmpty ? logo : null,
      coverImageUrl: cover.isNotEmpty ? cover : null,
      images: rawImgs,
      paymentMode: json['paymentMode']?.toString() ?? 'DIRECT_UPI',
      upiId: json['upiId']?.toString(),
      upiPayeeName: json['upiPayeeName']?.toString(),
      googleReviewUrl: json['googleReviewUrl']?.toString(),
      gstEnabled: json['gstEnabled'] == true,
      gstPercentage:
          double.tryParse(json['gstPercentage']?.toString() ?? '0') ?? 0.0,
      platformFeeEnabled: json['platformFeeEnabled'] == true,
      platformFeeAmount:
          double.tryParse(json['platformFeeAmount']?.toString() ?? '0') ?? 0.0,
      openTime: json['openTime']?.toString(),
      closeTime: json['closeTime']?.toString(),
      closingAlertMinutes:
          (json['closingAlertMinutes'] as num?)?.toInt() ?? 30,
      lastOrderCutoffMinutes:
          (json['lastOrderCutoffMinutes'] as num?)?.toInt() ?? 0,
      requireCustomerLocation: json['requireCustomerLocation'] == true,
      orderRadiusMeters: (json['orderRadiusMeters'] as num?)?.toInt() ?? 200,
      hasHotelLocation: json['hasHotelLocation'] == true,
      timingState: json['timingState'] is Map<String, dynamic>
          ? HotelTimingStatus.fromJson(
              json['timingState'] as Map<String, dynamic>,
            )
          : null,
      termsAndConditions: json['termsAndConditions']?.toString(),
      privacyPolicy: json['privacyPolicy']?.toString(),
    );
  }

  @override
  List<Object?> get props => [
    id,
    name,
    slug,
    currency,
    logoUrl,
    coverImageUrl,
    images,
    address,
    city,
    state,
    openTime,
    closeTime,
    closingAlertMinutes,
    lastOrderCutoffMinutes,
    requireCustomerLocation,
    orderRadiusMeters,
    hasHotelLocation,
  ];
}

class PublicTableInfo extends Equatable {
  const PublicTableInfo({
    required this.id,
    required this.tableNumber,
    this.capacity,
    this.publicToken,
  });

  final String id;
  final String tableNumber;
  final int? capacity;
  final String? publicToken;

  factory PublicTableInfo.fromJson(Map<String, dynamic> json) {
    return PublicTableInfo(
      id: json['id']?.toString() ?? '',
      tableNumber: json['tableNumber']?.toString() ?? '-',
      capacity: (json['capacity'] as num?)?.toInt(),
      publicToken: json['publicToken']?.toString(),
    );
  }

  @override
  List<Object?> get props => [id, tableNumber, publicToken];
}

class MenuCategory extends Equatable {
  const MenuCategory({required this.id, required this.name});

  final String id;
  final String name;

  factory MenuCategory.fromJson(Map<String, dynamic> json) {
    return MenuCategory(
      id: json['id']?.toString() ?? '',
      name: json['name']?.toString() ?? 'Category',
    );
  }

  @override
  List<Object?> get props => [id, name];
}

class ProductVariant extends Equatable {
  const ProductVariant({
    required this.name,
    required this.priceDelta,
    this.isDefault = false,
  });

  final String name;
  final double priceDelta;
  final bool isDefault;

  factory ProductVariant.fromJson(Map<String, dynamic> json) {
    return ProductVariant(
      name: json['name']?.toString() ?? '',
      priceDelta: double.tryParse(json['priceDelta']?.toString() ?? '0') ?? 0.0,
      isDefault: json['isDefault'] == true,
    );
  }

  Map<String, dynamic> toJson() => {
    'name': name,
    'priceDelta': priceDelta.toStringAsFixed(2),
    'isDefault': isDefault,
  };

  @override
  List<Object?> get props => [name, priceDelta, isDefault];
}

class ProductAddon extends Equatable {
  const ProductAddon({
    required this.name,
    required this.price,
    this.isAvailable = true,
  });

  final String name;
  final double price;
  final bool isAvailable;

  factory ProductAddon.fromJson(Map<String, dynamic> json) {
    return ProductAddon(
      name: json['name']?.toString() ?? '',
      price: double.tryParse(json['price']?.toString() ?? '0') ?? 0.0,
      isAvailable: json['isAvailable'] != false,
    );
  }

  Map<String, dynamic> toJson() => {
    'name': name,
    'price': price.toStringAsFixed(2),
    'isAvailable': isAvailable,
  };

  @override
  List<Object?> get props => [name, price, isAvailable];
}

class MenuProduct extends Equatable {
  const MenuProduct({
    required this.id,
    required this.categoryId,
    required this.name,
    this.nameLocal,
    this.spiceLevel,
    required this.price,
    required this.dietaryType,
    required this.mealCourse,
    this.description,
    this.imageUrl,
    this.images = const [],
    this.isAvailable = true,
    this.isOutOfStock = false,
    this.stockQuantity,
    this.variants = const [],
    this.addons = const [],
    this.showRatings = true,
    this.averageRating = 0.0,
    this.ratingCount = 0,
    this.raw = const {},
  });

  final String id;
  final String categoryId;
  final String name;
  final String? nameLocal;
  final String? spiceLevel;
  final double price;
  final String dietaryType;
  final String mealCourse;
  final String? description;
  final String? imageUrl;
  final List<String> images;
  final bool isAvailable;
  final bool isOutOfStock;
  final int? stockQuantity;
  final List<ProductVariant> variants;
  final List<ProductAddon> addons;
  final bool showRatings;
  final double averageRating;
  final int ratingCount;
  final Map<String, dynamic> raw;

  bool get isStarter => mealCourse == 'STARTER';
  bool get isVeg => dietaryType == 'VEG' || dietaryType == 'VEGAN';
  bool get isDisabled =>
      isOutOfStock ||
      !isAvailable ||
      (stockQuantity != null && stockQuantity! <= 0);

  String? get thumbnailUrl {
    if (images.isNotEmpty) return images.first;
    if (imageUrl != null && imageUrl!.isNotEmpty) return imageUrl;
    return null;
  }

  MenuProduct copyWithStock({
    int? stockQuantity,
    bool? isOutOfStock,
    bool? isAvailable,
  }) {
    final nextRaw = Map<String, dynamic>.from(raw)
      ..['stockQuantity'] = stockQuantity
      ..['isOutOfStock'] = isOutOfStock ?? this.isOutOfStock
      ..['isAvailable'] = isAvailable ?? this.isAvailable;
    return MenuProduct(
      id: id,
      categoryId: categoryId,
      name: name,
      nameLocal: nameLocal,
      spiceLevel: spiceLevel,
      price: price,
      dietaryType: dietaryType,
      mealCourse: mealCourse,
      description: description,
      imageUrl: imageUrl,
      images: images,
      isAvailable: isAvailable ?? this.isAvailable,
      isOutOfStock: isOutOfStock ?? this.isOutOfStock,
      stockQuantity: stockQuantity,
      variants: variants,
      addons: addons,
      showRatings: showRatings,
      averageRating: averageRating,
      ratingCount: ratingCount,
      raw: nextRaw,
    );
  }

  MenuProduct copyWithRating({
    required double averageRating,
    required int ratingCount,
  }) {
    final nextRaw = Map<String, dynamic>.from(raw)
      ..['averageRating'] = averageRating.toStringAsFixed(2)
      ..['ratingCount'] = ratingCount;
    return MenuProduct(
      id: id,
      categoryId: categoryId,
      name: name,
      nameLocal: nameLocal,
      spiceLevel: spiceLevel,
      price: price,
      dietaryType: dietaryType,
      mealCourse: mealCourse,
      description: description,
      imageUrl: imageUrl,
      images: images,
      isAvailable: isAvailable,
      isOutOfStock: isOutOfStock,
      stockQuantity: stockQuantity,
      variants: variants,
      addons: addons,
      showRatings: showRatings,
      averageRating: averageRating,
      ratingCount: ratingCount,
      raw: nextRaw,
    );
  }

  factory MenuProduct.fromJson(Map<String, dynamic> json) {
    final rawImgs = resolveMediaUrlList(json['images']);
    final img = resolveMediaUrl(json['imageUrl']?.toString());
    final resolvedRaw = Map<String, dynamic>.from(json)
      ..['images'] = rawImgs
      ..['imageUrl'] = img.isNotEmpty ? img : null;
    final rawVariants = (json['variants'] as List<dynamic>? ?? const [])
        .map((e) => ProductVariant.fromJson(e as Map<String, dynamic>))
        .where((v) => v.name.isNotEmpty)
        .toList();
    final rawAddons = (json['addons'] as List<dynamic>? ?? const [])
        .whereType<Map<String, dynamic>>()
        .map(ProductAddon.fromJson)
        .where((a) => a.name.isNotEmpty && a.isAvailable)
        .toList();

    return MenuProduct(
      id: json['id']?.toString() ?? '',
      categoryId: json['categoryId']?.toString() ?? '',
      name: json['name']?.toString() ?? 'Dish',
      nameLocal: json['nameLocal']?.toString(),
      spiceLevel: json['spiceLevel']?.toString(),
      price: double.tryParse(json['price']?.toString() ?? '0') ?? 0.0,
      dietaryType: json['dietaryType']?.toString() ?? 'VEG',
      mealCourse: json['mealCourse']?.toString() ?? 'MAIN_COURSE',
      description: json['description']?.toString(),
      imageUrl: img.isNotEmpty ? img : null,
      images: rawImgs,
      isAvailable: json['isAvailable'] != false,
      isOutOfStock: json['isOutOfStock'] == true,
      stockQuantity: (json['stockQuantity'] as num?)?.toInt(),
      variants: rawVariants,
      addons: rawAddons,
      showRatings: json['showRatings'] != false,
      averageRating:
          double.tryParse(json['averageRating']?.toString() ?? '0') ?? 0.0,
      ratingCount: (json['ratingCount'] as num?)?.toInt() ?? 0,
      raw: resolvedRaw,
    );
  }

  @override
  List<Object?> get props => [
    id,
    name,
    nameLocal,
    spiceLevel,
    price,
    isAvailable,
    isOutOfStock,
    stockQuantity,
    averageRating,
    ratingCount,
    addons,
  ];
}

class HotelFaqItem extends Equatable {
  const HotelFaqItem({
    required this.id,
    required this.question,
    required this.answer,
  });

  final String id;
  final String question;
  final String answer;

  factory HotelFaqItem.fromJson(Map<String, dynamic> json) {
    return HotelFaqItem(
      id: json['id']?.toString() ?? '',
      question: json['question']?.toString() ?? '',
      answer: json['answer']?.toString() ?? '',
    );
  }

  @override
  List<Object?> get props => [id, question, answer];
}

class CartLineItem extends Equatable {
  const CartLineItem({
    required this.product,
    required this.qty,
    this.variant,
    this.addons = const [],
    this.cookingNote,
  });

  final MenuProduct product;
  final int qty;
  final ProductVariant? variant;
  final List<ProductAddon> addons;
  final String? cookingNote;

  double get addonsTotal => addons.fold(0.0, (sum, a) => sum + a.price);

  double get unitPrice =>
      (product.price + (variant?.priceDelta ?? 0.0) + addonsTotal)
          .clamp(0.0, 99999999.0);
  double get lineTotal => unitPrice * qty;

  CartLineItem copyWith({
    int? qty,
    String? cookingNote,
    bool clearNote = false,
  }) => CartLineItem(
    product: product,
    qty: qty ?? this.qty,
    variant: variant,
    addons: addons,
    cookingNote: clearNote ? null : (cookingNote ?? this.cookingNote),
  );

  Map<String, dynamic> toOrderItemPayload() => {
    'productId': product.id,
    'quantity': qty,
    if (variant != null && variant!.name.isNotEmpty)
      'variantName': variant!.name,
    if (addons.isNotEmpty)
      'addonNames': addons.map((a) => a.name).toList(),
    if (cookingNote != null && cookingNote!.trim().isNotEmpty)
      'cookingNote': cookingNote!.trim(),
  };

  @override
  List<Object?> get props => [product.id, qty, variant, addons, cookingNote];
}

class CouponValidationResult extends Equatable {
  const CouponValidationResult({
    required this.code,
    required this.discountAmount,
  });

  final String code;
  final double discountAmount;

  factory CouponValidationResult.fromJson(
    Map<String, dynamic> json, {
    String fallbackCode = '',
  }) {
    return CouponValidationResult(
      code: json['code']?.toString() ?? fallbackCode,
      discountAmount:
          double.tryParse(json['discountAmount']?.toString() ?? '0') ?? 0.0,
    );
  }

  @override
  List<Object?> get props => [code, discountAmount];
}

class CustomerOrderItem extends Equatable {
  const CustomerOrderItem({
    required this.id,
    required this.productId,
    required this.productName,
    required this.quantity,
    required this.unitPrice,
    required this.lineTotal,
    this.productNameLocal,
    this.specialInstructions,
  });

  final String id;
  final String productId;
  final String productName;
  final int quantity;
  final String unitPrice;
  final String lineTotal;
  final String? productNameLocal;
  final String? specialInstructions;

  factory CustomerOrderItem.fromJson(Map<String, dynamic> json) {
    final local = json['productNameLocal']?.toString().trim();
    final instr = json['specialInstructions']?.toString().trim();
    return CustomerOrderItem(
      id: json['id']?.toString() ?? '',
      productId: json['productId']?.toString() ?? '',
      productName:
          json['productName']?.toString() ?? json['name']?.toString() ?? 'Item',
      quantity: (json['quantity'] as num?)?.toInt() ?? 1,
      unitPrice: json['unitPrice']?.toString() ?? '0.00',
      lineTotal: json['lineTotal']?.toString() ?? '0.00',
      productNameLocal: (local != null && local.isNotEmpty) ? local : null,
      specialInstructions: (instr != null && instr.isNotEmpty) ? instr : null,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'productId': productId,
    'productName': productName,
    'quantity': quantity,
    'unitPrice': unitPrice,
    'lineTotal': lineTotal,
    if (productNameLocal != null) 'productNameLocal': productNameLocal,
    if (specialInstructions != null)
      'specialInstructions': specialInstructions,
  };

  @override
  List<Object?> get props => [
    id,
    productId,
    productName,
    quantity,
    lineTotal,
    productNameLocal,
    specialInstructions,
  ];
}

class AssignedWaiter extends Equatable {
  const AssignedWaiter({
    required this.id,
    required this.name,
    required this.phone,
    this.photoUrl,
  });

  final String id;
  final String name;
  final String phone;
  final String? photoUrl;

  factory AssignedWaiter.fromJson(Map<String, dynamic> json) {
    final rawPhoto = resolveMediaUrl(json['photoUrl']?.toString());
    return AssignedWaiter(
      id: json['id']?.toString() ?? '',
      name: json['name']?.toString() ?? 'Waiter',
      phone: json['phone']?.toString() ?? '',
      photoUrl: rawPhoto.isNotEmpty ? rawPhoto : null,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'phone': phone,
    'photoUrl': photoUrl,
  };

  @override
  List<Object?> get props => [id, name, phone, photoUrl];
}

class CustomerOrder extends Equatable {
  const CustomerOrder({
    required this.id,
    required this.orderNumber,
    required this.status,
    required this.paymentStatus,
    required this.subtotalAmount,
    required this.discountAmount,
    required this.taxAmount,
    required this.platformFeeAmount,
    required this.tipAmount,
    required this.totalAmount,
    this.isTakeaway = false,
    this.tableNumber,
    this.customerName,
    this.customerPhone,
    this.paymentSplit,
    this.couponCode,
    this.createdAt,
    this.updatedAt,
    this.estimatedPrepMinutes = 10,
    this.extraPrepMinutes = 0,
    this.estimatedReadyAt,
    this.items = const [],
    this.productRatings = const {},
    this.waiter,
  });

  final String id;
  final String orderNumber;
  final String status;
  final String paymentStatus;
  final String subtotalAmount;
  final String discountAmount;
  final String taxAmount;
  final String platformFeeAmount;
  final String tipAmount;
  final String totalAmount;
  final bool isTakeaway;
  final String? tableNumber;
  final String? customerName;
  final String? customerPhone;
  final Map<String, dynamic>? paymentSplit;
  final String? couponCode;
  final String? createdAt;
  final String? updatedAt;
  final int estimatedPrepMinutes;
  final int extraPrepMinutes;
  final DateTime? estimatedReadyAt;
  final List<CustomerOrderItem> items;
  final Map<String, int> productRatings;
  final AssignedWaiter? waiter;

  bool get isPaid =>
      status.toUpperCase() == 'PAID' || paymentStatus.toUpperCase() == 'PAID';
  bool get isCancelled =>
      status.toUpperCase() == 'CANCELLED' || status.toUpperCase() == 'REJECTED';
  bool get isCompletedOrServed {
    final s = status.toUpperCase();
    return isPaid || s == 'SERVED' || s == 'COMPLETED' || s == 'PAYMENT_PENDING';
  }

  bool get canRateItems {
    final s = status.toUpperCase();
    return s == 'SERVED' || s == 'PAYMENT_PENDING' || s == 'PAID';
  }

  CustomerOrder copyWith({
    String? status,
    String? paymentStatus,
    String? updatedAt,
    int? estimatedPrepMinutes,
    int? extraPrepMinutes,
    DateTime? estimatedReadyAt,
    Map<String, int>? productRatings,
    AssignedWaiter? waiter,
  }) {
    return CustomerOrder(
      id: id,
      orderNumber: orderNumber,
      status: status ?? this.status,
      paymentStatus: paymentStatus ?? this.paymentStatus,
      subtotalAmount: subtotalAmount,
      discountAmount: discountAmount,
      taxAmount: taxAmount,
      platformFeeAmount: platformFeeAmount,
      tipAmount: tipAmount,
      totalAmount: totalAmount,
      isTakeaway: isTakeaway,
      tableNumber: tableNumber,
      customerName: customerName,
      customerPhone: customerPhone,
      paymentSplit: paymentSplit,
      couponCode: couponCode,
      createdAt: createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      estimatedPrepMinutes: estimatedPrepMinutes ?? this.estimatedPrepMinutes,
      extraPrepMinutes: extraPrepMinutes ?? this.extraPrepMinutes,
      estimatedReadyAt: estimatedReadyAt ?? this.estimatedReadyAt,
      items: items,
      productRatings: productRatings ?? this.productRatings,
      waiter: waiter ?? this.waiter,
    );
  }

  factory CustomerOrder.fromJson(Map<String, dynamic> json) {
    final rawItems = (json['items'] as List<dynamic>? ?? const [])
        .map((e) => CustomerOrderItem.fromJson(e as Map<String, dynamic>))
        .toList();
    final rawRatings = json['productRatings'] as Map<String, dynamic>?;
    final ratings = <String, int>{};
    if (rawRatings != null) {
      for (final entry in rawRatings.entries) {
        final score = (entry.value as num?)?.toInt();
        if (score != null) ratings[entry.key] = score;
      }
    }
    final rawWaiter = json['waiter'] as Map<String, dynamic>?;
    final rawTable = json['table'] as Map<String, dynamic>?;
    final rawSplit = json['paymentSplit'] as Map<String, dynamic>?;
    return CustomerOrder(
      id: json['id']?.toString() ?? '',
      orderNumber: json['orderNumber']?.toString() ?? '',
      status: (json['status']?.toString() ?? 'PENDING').toUpperCase(),
      paymentStatus: (json['paymentStatus']?.toString() ?? '').toUpperCase(),
      subtotalAmount: json['subtotalAmount']?.toString() ?? '0.00',
      discountAmount: json['discountAmount']?.toString() ?? '0.00',
      taxAmount: json['taxAmount']?.toString() ?? '0.00',
      platformFeeAmount: json['platformFeeAmount']?.toString() ?? '0.00',
      tipAmount: json['tipAmount']?.toString() ?? '0.00',
      totalAmount: json['totalAmount']?.toString() ?? '0.00',
      isTakeaway: json['isTakeaway'] == true,
      tableNumber:
          rawTable?['tableNumber']?.toString() ??
          json['tableNumber']?.toString(),
      customerName: json['customerName']?.toString(),
      customerPhone: json['customerPhone']?.toString(),
      paymentSplit: rawSplit,
      couponCode: json['couponCode']?.toString(),
      createdAt: json['createdAt']?.toString() ?? json['placedAt']?.toString(),
      updatedAt: json['updatedAt']?.toString(),
      estimatedPrepMinutes:
          (json['estimatedPrepMinutes'] as num?)?.toInt() ?? 10,
      extraPrepMinutes: (json['extraPrepMinutes'] as num?)?.toInt() ?? 0,
      estimatedReadyAt: json['estimatedReadyAt'] != null
          ? DateTime.tryParse(json['estimatedReadyAt'].toString())
          : null,
      items: rawItems,
      productRatings: ratings,
      waiter: rawWaiter != null ? AssignedWaiter.fromJson(rawWaiter) : null,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'orderNumber': orderNumber,
    'status': status,
    'paymentStatus': paymentStatus,
    'subtotalAmount': subtotalAmount,
    'couponCode': couponCode,
    'discountAmount': discountAmount,
    'taxAmount': taxAmount,
    'platformFeeAmount': platformFeeAmount,
    'tipAmount': tipAmount,
    'totalAmount': totalAmount,
    'isTakeaway': isTakeaway,
    'tableNumber': tableNumber,
    'customerName': customerName,
    'customerPhone': customerPhone,
    'paymentSplit': paymentSplit,
    'createdAt': createdAt,
    'updatedAt': updatedAt,
    'estimatedPrepMinutes': estimatedPrepMinutes,
    'extraPrepMinutes': extraPrepMinutes,
    'estimatedReadyAt': estimatedReadyAt?.toIso8601String(),
    'items': items.map((e) => e.toJson()).toList(),
    'waiter': waiter?.toJson(),
  };

  @override
  List<Object?> get props => [
    id,
    orderNumber,
    status,
    paymentStatus,
    tipAmount,
    totalAmount,
    isTakeaway,
    tableNumber,
    customerName,
    customerPhone,
    paymentSplit,
    estimatedPrepMinutes,
    extraPrepMinutes,
    estimatedReadyAt,
    items,
    waiter,
  ];
}

class HotelHistoryEntry extends Equatable {
  const HotelHistoryEntry({
    required this.orderId,
    required this.orderNumber,
    required this.hotelSlug,
    required this.hotelName,
    required this.currency,
    required this.tableLabel,
    required this.totalAmount,
    required this.status,
    this.paymentStatus = '',
    this.createdAt,
    this.qrRoute = '',
  });

  final String orderId;
  final String orderNumber;
  final String hotelSlug;
  final String hotelName;
  final String currency;
  final String tableLabel;
  final String totalAmount;
  final String status;
  final String paymentStatus;
  final String? createdAt;
  final String qrRoute;

  bool get isPaid =>
      status.toUpperCase() == 'PAID' || paymentStatus.toUpperCase() == 'PAID';

  HotelHistoryEntry copyWith({String? status, String? totalAmount}) =>
      HotelHistoryEntry(
        orderId: orderId,
        orderNumber: orderNumber,
        hotelSlug: hotelSlug,
        hotelName: hotelName,
        currency: currency,
        tableLabel: tableLabel,
        totalAmount: totalAmount ?? this.totalAmount,
        status: status ?? this.status,
        paymentStatus: paymentStatus,
        createdAt: createdAt,
        qrRoute: qrRoute,
      );

  factory HotelHistoryEntry.fromJson(Map<String, dynamic> json) {
    return HotelHistoryEntry(
      orderId: json['orderId']?.toString() ?? '',
      orderNumber: json['orderNumber']?.toString() ?? '',
      hotelSlug: json['hotelSlug']?.toString() ?? '',
      hotelName: json['hotelName']?.toString() ?? 'Hotel',
      currency: json['currency']?.toString() ?? 'INR',
      tableLabel: json['tableLabel']?.toString() ?? 'Table',
      totalAmount: json['totalAmount']?.toString() ?? '0.00',
      status: (json['status']?.toString() ?? 'PENDING').toUpperCase(),
      paymentStatus: (json['paymentStatus']?.toString() ?? '').toUpperCase(),
      createdAt: json['createdAt']?.toString() ?? json['placedAt']?.toString(),
      qrRoute: json['qrRoute']?.toString() ?? '',
    );
  }

  Map<String, dynamic> toJson() => {
    'orderId': orderId,
    'orderNumber': orderNumber,
    'hotelSlug': hotelSlug,
    'hotelName': hotelName,
    'currency': currency,
    'tableLabel': tableLabel,
    'totalAmount': totalAmount,
    'status': status,
    'paymentStatus': paymentStatus,
    'createdAt': createdAt,
    'qrRoute': qrRoute,
  };

  @override
  List<Object?> get props => [orderId, orderNumber, status, totalAmount];
}
