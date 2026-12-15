import 'package:equatable/equatable.dart';
import 'package:hotel_management/core/utils/media_url.dart';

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
    this.address,
    this.logoUrl,
    this.coverImageUrl,
    this.images = const [],
    this.paymentMode = 'DIRECT_UPI',
    this.upiId,
    this.upiPayeeName,
    this.gstEnabled = false,
    this.gstPercentage = 0.0,
    this.platformFeeEnabled = false,
    this.platformFeeAmount = 0.0,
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
  final String? address;
  final String? logoUrl;
  final String? coverImageUrl;
  final List<String> images;
  final String paymentMode;
  final String? upiId;
  final String? upiPayeeName;
  final bool gstEnabled;
  final double gstPercentage;
  final bool platformFeeEnabled;
  final double platformFeeAmount;
  final String? termsAndConditions;
  final String? privacyPolicy;

  String? get effectivePhone =>
      (contactPhone != null && contactPhone!.trim().isNotEmpty)
      ? contactPhone
      : ownerMobile;

  List<String> get galleryImages {
    if (images.isNotEmpty) return images;
    if (coverImageUrl != null && coverImageUrl!.trim().isNotEmpty) {
      return [coverImageUrl!.trim()];
    }
    return const [];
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
      address: json['address']?.toString(),
      logoUrl: logo.isNotEmpty ? logo : null,
      coverImageUrl: cover.isNotEmpty ? cover : null,
      images: rawImgs,
      paymentMode: json['paymentMode']?.toString() ?? 'DIRECT_UPI',
      upiId: json['upiId']?.toString(),
      upiPayeeName: json['upiPayeeName']?.toString(),
      gstEnabled: json['gstEnabled'] == true,
      gstPercentage:
          double.tryParse(json['gstPercentage']?.toString() ?? '0') ?? 0.0,
      platformFeeEnabled: json['platformFeeEnabled'] == true,
      platformFeeAmount:
          double.tryParse(json['platformFeeAmount']?.toString() ?? '0') ?? 0.0,
      termsAndConditions: json['termsAndConditions']?.toString(),
      privacyPolicy: json['privacyPolicy']?.toString(),
    );
  }

  @override
  List<Object?> get props => [id, name, slug, currency, images, address];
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

class MenuProduct extends Equatable {
  const MenuProduct({
    required this.id,
    required this.categoryId,
    required this.name,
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
    this.showRatings = true,
    this.averageRating = 0.0,
    this.ratingCount = 0,
    this.raw = const {},
  });

  final String id;
  final String categoryId;
  final String name;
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

    return MenuProduct(
      id: json['id']?.toString() ?? '',
      categoryId: json['categoryId']?.toString() ?? '',
      name: json['name']?.toString() ?? 'Dish',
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
    price,
    isAvailable,
    isOutOfStock,
    stockQuantity,
    averageRating,
    ratingCount,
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
  const CartLineItem({required this.product, required this.qty, this.variant});

  final MenuProduct product;
  final int qty;
  final ProductVariant? variant;

  double get unitPrice =>
      (product.price + (variant?.priceDelta ?? 0.0)).clamp(0.0, 99999999.0);
  double get lineTotal => unitPrice * qty;

  CartLineItem copyWith({int? qty}) =>
      CartLineItem(product: product, qty: qty ?? this.qty, variant: variant);

  Map<String, dynamic> toOrderItemPayload() => {
    'productId': product.id,
    'quantity': qty,
    if (variant != null && variant!.name.isNotEmpty)
      'variantName': variant!.name,
  };

  @override
  List<Object?> get props => [product.id, qty, variant];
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
  });

  final String id;
  final String productId;
  final String productName;
  final int quantity;
  final String unitPrice;
  final String lineTotal;

  factory CustomerOrderItem.fromJson(Map<String, dynamic> json) {
    return CustomerOrderItem(
      id: json['id']?.toString() ?? '',
      productId: json['productId']?.toString() ?? '',
      productName:
          json['productName']?.toString() ?? json['name']?.toString() ?? 'Item',
      quantity: (json['quantity'] as num?)?.toInt() ?? 1,
      unitPrice: json['unitPrice']?.toString() ?? '0.00',
      lineTotal: json['lineTotal']?.toString() ?? '0.00',
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'productId': productId,
    'productName': productName,
    'quantity': quantity,
    'unitPrice': unitPrice,
    'lineTotal': lineTotal,
  };

  @override
  List<Object?> get props => [id, productId, productName, quantity, lineTotal];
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
    this.couponCode,
    this.createdAt,
    this.updatedAt,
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
  final String? couponCode;
  final String? createdAt;
  final String? updatedAt;
  final List<CustomerOrderItem> items;
  final Map<String, int> productRatings;
  final AssignedWaiter? waiter;

  bool get isPaid =>
      status.toUpperCase() == 'PAID' || paymentStatus.toUpperCase() == 'PAID';
  bool get isCancelled =>
      status.toUpperCase() == 'CANCELLED' || status.toUpperCase() == 'REJECTED';
  bool get canRateItems {
    final s = status.toUpperCase();
    return s == 'SERVED' || s == 'PAYMENT_PENDING' || s == 'PAID';
  }

  CustomerOrder copyWith({
    String? status,
    String? paymentStatus,
    String? updatedAt,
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
      couponCode: couponCode,
      createdAt: createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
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
      couponCode: json['couponCode']?.toString(),
      createdAt: json['createdAt']?.toString() ?? json['placedAt']?.toString(),
      updatedAt: json['updatedAt']?.toString(),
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
    'createdAt': createdAt,
    'updatedAt': updatedAt,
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
