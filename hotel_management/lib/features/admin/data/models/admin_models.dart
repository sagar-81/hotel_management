import 'package:equatable/equatable.dart';
import 'package:hotel_management/core/utils/media_url.dart';

class AdminDashboardSummary extends Equatable {
  const AdminDashboardSummary({
    required this.range,
    required this.totalHotels,
    required this.enabledActiveHotels,
    required this.inactiveHotels,
    required this.suspendedHotels,
    required this.registeredToday,
    required this.registeredThisMonth,
    required this.onFreeSubscription,
    required this.onPaidSubscription,
    required this.activeSubscriptions,
    required this.expiringSoonSubscriptions,
    required this.todayRevenue,
    required this.monthlyRevenue,
    required this.subscriptionRevenue,
    required this.successfulTransactions,
    required this.failedTransactions,
    required this.activeHotelsInPeriod,
    required this.dailyOrdersAcrossHotels,
    required this.totalCustomers,
    required this.totalVendorAccounts,
    required this.planDistribution,
  });

  final String range;
  final int totalHotels;
  final int enabledActiveHotels;
  final int inactiveHotels;
  final int suspendedHotels;
  final int registeredToday;
  final int registeredThisMonth;
  final int onFreeSubscription;
  final int onPaidSubscription;
  final int activeSubscriptions;
  final int expiringSoonSubscriptions;
  final String todayRevenue;
  final String monthlyRevenue;
  final String subscriptionRevenue;
  final int successfulTransactions;
  final int failedTransactions;
  final int activeHotelsInPeriod;
  final int dailyOrdersAcrossHotels;
  final int totalCustomers;
  final int totalVendorAccounts;
  final List<PlanDistributionItem> planDistribution;

  factory AdminDashboardSummary.fromJson(Map<String, dynamic> json) {
    final period = json['period'] as Map<String, dynamic>? ?? {};
    final hotels = json['hotels'] as Map<String, dynamic>? ?? {};
    final subs = json['subscriptions'] as Map<String, dynamic>? ?? {};
    final rev = json['revenue'] as Map<String, dynamic>? ?? {};
    final activity = json['activity'] as Map<String, dynamic>? ?? {};
    final graphs = json['graphs'] as Map<String, dynamic>? ?? {};
    final distRaw = graphs['subscriptionPlanDistribution'] as List<dynamic>? ?? [];

    return AdminDashboardSummary(
      range: (period['range'] as String?) ?? 'last_30_days',
      totalHotels: (hotels['total'] as num?)?.toInt() ?? 0,
      enabledActiveHotels: (hotels['enabledActive'] as num?)?.toInt() ?? 0,
      inactiveHotels: (hotels['inactive'] as num?)?.toInt() ?? 0,
      suspendedHotels: (hotels['suspended'] as num?)?.toInt() ?? 0,
      registeredToday: (hotels['registeredToday'] as num?)?.toInt() ?? 0,
      registeredThisMonth: (hotels['registeredThisMonth'] as num?)?.toInt() ?? 0,
      onFreeSubscription: (hotels['onFreeSubscription'] as num?)?.toInt() ?? 0,
      onPaidSubscription: (hotels['onPaidSubscription'] as num?)?.toInt() ?? 0,
      activeSubscriptions: (subs['active'] as num?)?.toInt() ?? 0,
      expiringSoonSubscriptions: (subs['expiringSoon'] as num?)?.toInt() ?? 0,
      todayRevenue: (rev['todayRevenue'] as String?) ?? '0.00',
      monthlyRevenue: (rev['monthlyRevenue'] as String?) ?? '0.00',
      subscriptionRevenue: (rev['subscriptionRevenue'] as String?) ?? '0.00',
      successfulTransactions: (rev['successfulTransactions'] as num?)?.toInt() ?? 0,
      failedTransactions: (rev['failedTransactions'] as num?)?.toInt() ?? 0,
      activeHotelsInPeriod: (activity['activeHotelsInPeriod'] as num?)?.toInt() ?? 0,
      dailyOrdersAcrossHotels: (activity['dailyOrdersAcrossHotels'] as num?)?.toInt() ?? 0,
      totalCustomers: (activity['totalCustomers'] as num?)?.toInt() ?? 0,
      totalVendorAccounts: (activity['totalVendorAccounts'] as num?)?.toInt() ?? 0,
      planDistribution: distRaw
          .map((e) => PlanDistributionItem.fromJson(e as Map<String, dynamic>))
          .toList(),
    );
  }

  @override
  List<Object?> get props => [
    range,
    totalHotels,
    enabledActiveHotels,
    activeSubscriptions,
    monthlyRevenue,
    activeHotelsInPeriod,
  ];
}

class PlanDistributionItem extends Equatable {
  const PlanDistributionItem({
    required this.planName,
    required this.planCode,
    required this.count,
  });

  final String planName;
  final String planCode;
  final int count;

  factory PlanDistributionItem.fromJson(Map<String, dynamic> json) {
    return PlanDistributionItem(
      planName: (json['planName'] as String?) ?? 'Unknown',
      planCode: (json['planCode'] as String?) ?? 'UNKNOWN',
      count: (json['count'] as num?)?.toInt() ?? 0,
    );
  }

  @override
  List<Object?> get props => [planName, planCode, count];
}

class AdminHotelItem extends Equatable {
  const AdminHotelItem({
    required this.id,
    required this.hotelCode,
    required this.name,
    required this.slug,
    required this.status,
    required this.currency,
    this.address,
    this.city,
    this.state,
    this.country,
    this.phone,
    this.ownerName,
    this.ownerEmail,
    this.logoUrl,
    this.coverImageUrl,
    this.images = const [],
  });

  final String id;
  final String hotelCode;
  final String name;
  final String slug;
  final String status;
  final String currency;
  final String? address;
  final String? city;
  final String? state;
  final String? country;
  final String? phone;
  final String? ownerName;
  final String? ownerEmail;
  final String? logoUrl;
  final String? coverImageUrl;
  final List<String> images;

  List<String> get allGalleryPhotos {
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

  factory AdminHotelItem.fromJson(Map<String, dynamic> json) {
    final parsedImages = resolveMediaUrlList(json['images']);
    final logo = resolveMediaUrl(json['logoUrl']?.toString());
    final cover = resolveMediaUrl(json['coverImageUrl']?.toString());
    return AdminHotelItem(
      id: (json['id'] as String?) ?? '',
      hotelCode: (json['hotelCode'] as String?) ?? '',
      name: (json['name'] as String?) ?? '',
      slug: (json['slug'] as String?) ?? '',
      status: (json['status'] as String?) ?? 'ACTIVE',
      currency: (json['currency'] as String?) ?? 'INR',
      address: json['address'] as String?,
      city: json['city'] as String?,
      state: json['state'] as String?,
      country: json['country'] as String?,
      phone: (json['phone'] ?? json['ownerMobile'])?.toString(),
      ownerName: json['ownerName'] as String?,
      ownerEmail: json['ownerEmail'] as String?,
      logoUrl: logo.isNotEmpty ? logo : null,
      coverImageUrl: cover.isNotEmpty ? cover : null,
      images: parsedImages,
    );
  }

  @override
  List<Object?> get props => [
    id,
    hotelCode,
    name,
    status,
    address,
    logoUrl,
    coverImageUrl,
    images,
  ];
}

class SubscriptionPlanItem extends Equatable {
  const SubscriptionPlanItem({
    required this.id,
    required this.name,
    required this.code,
    required this.planType,
    required this.monthlyPrice,
    required this.yearlyPrice,
    required this.maxMenuItems,
    required this.maxTables,
    required this.isActive,
  });

  final String id;
  final String name;
  final String code;
  final String planType;
  final String monthlyPrice;
  final String yearlyPrice;
  final int maxMenuItems;
  final int maxTables;
  final bool isActive;

  factory SubscriptionPlanItem.fromJson(Map<String, dynamic> json) {
    return SubscriptionPlanItem(
      id: (json['id'] as String?) ?? '',
      name: (json['name'] as String?) ?? '',
      code: (json['code'] as String?) ?? '',
      planType: (json['planType'] as String?) ?? 'PAID',
      monthlyPrice: (json['monthlyPrice'] as String?) ?? '0.00',
      yearlyPrice: (json['yearlyPrice'] as String?) ?? '0.00',
      maxMenuItems: (json['maxMenuItems'] as num?)?.toInt() ?? 0,
      maxTables: (json['maxTables'] as num?)?.toInt() ?? 0,
      isActive: (json['isActive'] as bool?) ?? true,
    );
  }

  @override
  List<Object?> get props => [id, code, planType, monthlyPrice, isActive];
}

class AuditLogItem extends Equatable {
  const AuditLogItem({
    required this.id,
    required this.action,
    required this.targetType,
    this.targetId,
    this.adminEmail,
    required this.createdAt,
  });

  final String id;
  final String action;
  final String targetType;
  final String? targetId;
  final String? adminEmail;
  final String createdAt;

  factory AuditLogItem.fromJson(Map<String, dynamic> json) {
    final adminUser = json['adminUser'] as Map<String, dynamic>?;
    return AuditLogItem(
      id: (json['id'] as String?) ?? '',
      action: (json['action'] as String?) ?? '',
      targetType: (json['targetType'] as String?) ?? '',
      targetId: json['targetId'] as String?,
      adminEmail: adminUser?['email'] as String?,
      createdAt: (json['createdAt'] as String?) ?? '',
    );
  }

  @override
  List<Object?> get props => [id, action, targetType, createdAt];
}
