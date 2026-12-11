import 'package:hotel_management/core/network/api_client.dart';
import 'package:hotel_management/core/network/api_endpoints.dart';
import 'package:hotel_management/features/admin/data/models/admin_models.dart';

class AdminRemoteDataSource {
  const AdminRemoteDataSource(this._apiClient);

  final ApiClient _apiClient;

  Future<AdminDashboardSummary> fetchDashboard({
    String range = 'last_30_days',
  }) async {
    final response = await _apiClient.get<Map<String, dynamic>>(
      ApiEndpoints.adminDashboard,
      queryParameters: {'range': range},
    );
    final data = response.data?['data'] as Map<String, dynamic>? ?? {};
    return AdminDashboardSummary.fromJson(data);
  }

  Future<List<AdminHotelItem>> fetchHotels({String? search}) async {
    final response = await _apiClient.get<Map<String, dynamic>>(
      ApiEndpoints.adminHotels,
      queryParameters: {
        'limit': 50,
        if (search != null && search.trim().isNotEmpty) 'search': search.trim(),
      },
    );
    final items = response.data?['data'] as List<dynamic>? ?? [];
    return items
        .map((e) => AdminHotelItem.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<AdminHotelItem> createHotel(Map<String, dynamic> payload) async {
    final response = await _apiClient.post<Map<String, dynamic>>(
      ApiEndpoints.adminHotels,
      data: payload,
    );
    final data = response.data?['data'] as Map<String, dynamic>? ?? {};
    return AdminHotelItem.fromJson(data);
  }

  Future<AdminHotelItem> updateHotelStatus(String hotelId, String status) async {
    final response = await _apiClient.patch<Map<String, dynamic>>(
      '${ApiEndpoints.adminHotels}/$hotelId/status',
      data: {'status': status},
    );
    final data = response.data?['data'] as Map<String, dynamic>? ?? {};
    return AdminHotelItem.fromJson(data);
  }

  Future<Map<String, dynamic>> deleteHotel(String hotelId) async {
    final response = await _apiClient.delete<Map<String, dynamic>>(
      '${ApiEndpoints.adminHotels}/$hotelId',
    );
    return response.data?['data'] as Map<String, dynamic>? ?? {};
  }

  Future<List<Map<String, dynamic>>> fetchUsers({
    String? role,
    String? search,
  }) async {
    final response = await _apiClient.get<Map<String, dynamic>>(
      '/admin/users',
      queryParameters: {
        'limit': 100,
        if (role != null && role.isNotEmpty) 'role': role,
        if (search != null && search.trim().isNotEmpty) 'search': search.trim(),
      },
    );
    final items = response.data?['data'] as List<dynamic>? ?? [];
    return items.cast<Map<String, dynamic>>();
  }

  Future<void> deleteUser(String userId) async {
    await _apiClient.delete<Map<String, dynamic>>('/admin/users/$userId');
  }

  Future<Map<String, dynamic>> fetchHotelDetails(String hotelId) async {
    final response = await _apiClient.get<Map<String, dynamic>>(
      '${ApiEndpoints.adminHotels}/$hotelId',
    );
    return response.data?['data'] as Map<String, dynamic>? ?? {};
  }

  Future<Map<String, dynamic>> updateHotelSettings(
    String hotelId,
    Map<String, dynamic> payload,
  ) async {
    final response = await _apiClient.put<Map<String, dynamic>>(
      '${ApiEndpoints.adminHotels}/$hotelId',
      data: payload,
    );
    return response.data?['data'] as Map<String, dynamic>? ?? {};
  }

  Future<List<SubscriptionPlanItem>> fetchSubscriptionPlans() async {
    final response = await _apiClient.get<Map<String, dynamic>>(
      ApiEndpoints.adminSubscriptionPlans,
      queryParameters: {'limit': 50},
    );
    final items = response.data?['data'] as List<dynamic>? ?? [];
    return items
        .map((e) => SubscriptionPlanItem.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<SubscriptionPlanItem> createSubscriptionPlan(
    Map<String, dynamic> payload,
  ) async {
    final response = await _apiClient.post<Map<String, dynamic>>(
      ApiEndpoints.adminSubscriptionPlans,
      data: payload,
    );
    final data = response.data?['data'] as Map<String, dynamic>? ?? {};
    return SubscriptionPlanItem.fromJson(data);
  }

  Future<SubscriptionPlanItem> updateSubscriptionPlan(
    String planId,
    Map<String, dynamic> payload,
  ) async {
    final response = await _apiClient.put<Map<String, dynamic>>(
      '${ApiEndpoints.adminSubscriptionPlans}/$planId',
      data: payload,
    );
    final data = response.data?['data'] as Map<String, dynamic>? ?? {};
    return SubscriptionPlanItem.fromJson(data);
  }

  Future<void> deleteSubscriptionPlan(String planId) async {
    await _apiClient.delete<Map<String, dynamic>>(
      '${ApiEndpoints.adminSubscriptionPlans}/$planId',
    );
  }

  Future<List<AuditLogItem>> fetchAuditLogs() async {
    final response = await _apiClient.get<Map<String, dynamic>>(
      ApiEndpoints.adminAuditLogs,
      queryParameters: {'limit': 50},
    );
    final items = response.data?['data'] as List<dynamic>? ?? [];
    return items
        .map((e) => AuditLogItem.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<List<Map<String, dynamic>>> fetchAllOrders({
    String? hotelId,
    String? status,
    String dateFilter = 'all',
  }) async {
    final response = await _apiClient.get<Map<String, dynamic>>(
      ApiEndpoints.adminOrders,
      queryParameters: {
        'limit': 50,
        'dateFilter': dateFilter,
        if (hotelId != null && hotelId.isNotEmpty) 'hotelId': hotelId,
        if (status != null && status.isNotEmpty) 'status': status,
      },
    );
    final items = response.data?['data'] as List<dynamic>? ?? [];
    return items.cast<Map<String, dynamic>>();
  }

  Future<Map<String, dynamic>> fetchHotelDashboard(String hotelId) async {
    final response = await _apiClient.get<Map<String, dynamic>>(
      '${ApiEndpoints.adminHotels}/$hotelId/dashboard',
    );
    final data = response.data?['data'] as Map<String, dynamic>? ?? {};
    return data['stats'] as Map<String, dynamic>? ?? data;
  }

  Future<Map<String, dynamic>> fetchHotelTodayOrderSummary(
    String hotelId,
  ) async {
    final response = await _apiClient.get<Map<String, dynamic>>(
      '${ApiEndpoints.adminHotels}/$hotelId/orders/today-summary',
    );
    return response.data?['data'] as Map<String, dynamic>? ?? {};
  }

  Future<List<Map<String, dynamic>>> fetchHotelOrders(
    String hotelId, {
    String? status,
    String dateFilter = 'all',
    DateTime? customDate,
  }) async {
    final response = await _apiClient.get<Map<String, dynamic>>(
      '${ApiEndpoints.adminHotels}/$hotelId/orders',
      queryParameters: {
        'limit': 50,
        'dateFilter': dateFilter,
        if (dateFilter == 'custom' && customDate != null) ...{
          'startDate': customDate.toIso8601String(),
          'endDate': customDate.toIso8601String(),
        },
        if (status != null && status.isNotEmpty) 'status': status,
      },
    );
    final items = response.data?['data'] as List<dynamic>? ?? [];
    return items.cast<Map<String, dynamic>>();
  }

  Future<void> updateHotelOrderStatus(
    String hotelId,
    String orderId,
    String status, {
    String? rejectionReason,
  }) async {
    await _apiClient.patch<Map<String, dynamic>>(
      '${ApiEndpoints.adminHotels}/$hotelId/orders/$orderId/status',
      data: {
        'status': status,
        if (rejectionReason != null && rejectionReason.isNotEmpty)
          'rejectionReason': rejectionReason,
      },
    );
  }

  Future<Map<String, dynamic>> fetchHotelOrderKot(
    String hotelId,
    String orderId,
  ) async {
    final response = await _apiClient.get<Map<String, dynamic>>(
      '${ApiEndpoints.adminHotels}/$hotelId/orders/$orderId/kot',
    );
    return response.data?['data'] as Map<String, dynamic>? ?? {};
  }

  Future<List<Map<String, dynamic>>> fetchHotelTables(String hotelId) async {
    final response = await _apiClient.get<Map<String, dynamic>>(
      '${ApiEndpoints.adminHotels}/$hotelId/tables',
    );
    final items = response.data?['data'] as List<dynamic>? ?? [];
    return items.cast<Map<String, dynamic>>();
  }

  Future<void> bulkAddHotelTables(
    String hotelId, {
    required int count,
    int capacity = 4,
  }) async {
    await _apiClient.post<Map<String, dynamic>>(
      '${ApiEndpoints.adminHotels}/$hotelId/tables/bulk',
      data: {'count': count, 'capacity': capacity},
    );
  }

  Future<Map<String, dynamic>> fetchHotelTableAnalytics(
    String hotelId, {
    String range = 'today',
    DateTime? customDate,
  }) async {
    final response = await _apiClient.get<Map<String, dynamic>>(
      '${ApiEndpoints.adminHotels}/$hotelId/tables/analytics',
      queryParameters: {
        'range': range,
        if (range == 'custom' && customDate != null) ...{
          'startDate': customDate.toIso8601String(),
          'endDate': customDate.toIso8601String(),
        },
      },
    );
    return response.data?['data'] as Map<String, dynamic>? ?? {};
  }

  Future<Map<String, dynamic>> fetchHotelTableLatestQr(
    String hotelId,
    String tableId,
  ) async {
    final response = await _apiClient.get<Map<String, dynamic>>(
      '${ApiEndpoints.adminHotels}/$hotelId/tables/$tableId/qr',
    );
    return response.data?['data'] as Map<String, dynamic>? ?? {};
  }

  Future<Map<String, dynamic>> regenerateHotelTableQr(
    String hotelId,
    String tableId,
  ) async {
    final response = await _apiClient.post<Map<String, dynamic>>(
      '${ApiEndpoints.adminHotels}/$hotelId/tables/$tableId/qr',
    );
    return response.data?['data'] as Map<String, dynamic>? ?? {};
  }

  Future<List<Map<String, dynamic>>> fetchSubscriptions({
    String? status,
    String? subscriptionType,
    bool expiringSoon = false,
  }) async {
    final response = await _apiClient.get<Map<String, dynamic>>(
      ApiEndpoints.adminSubscriptions,
      queryParameters: {
        'limit': 50,
        if (status != null && status.isNotEmpty) 'status': status,
        if (subscriptionType != null && subscriptionType.isNotEmpty)
          'subscriptionType': subscriptionType,
        if (expiringSoon) 'expiringSoon': 'true',
      },
    );
    final items = response.data?['data'] as List<dynamic>? ?? [];
    return items.cast<Map<String, dynamic>>();
  }

  Future<void> assignHotelSubscription(
    String hotelId, {
    required String planId,
    required String subscriptionType,
    String? notes,
  }) async {
    await _apiClient.post<Map<String, dynamic>>(
      '${ApiEndpoints.adminHotels}/$hotelId/subscription',
      data: {
        'planId': planId,
        'subscriptionType': subscriptionType,
        if (notes != null && notes.isNotEmpty) 'notes': notes,
      },
    );
  }

  Future<void> extendHotelSubscription(
    String hotelId, {
    required int extraDays,
    String? reason,
  }) async {
    await _apiClient.patch<Map<String, dynamic>>(
      '${ApiEndpoints.adminHotels}/$hotelId/subscription/extend',
      data: {
        'extraDays': extraDays,
        if (reason != null && reason.isNotEmpty) 'reason': reason,
      },
    );
  }

  Future<void> updateHotelSubscriptionStatus(
    String hotelId,
    String status,
  ) async {
    await _apiClient.patch<Map<String, dynamic>>(
      '${ApiEndpoints.adminHotels}/$hotelId/subscription/status',
      data: {'status': status},
    );
  }

  Future<List<Map<String, dynamic>>> fetchTransactions({
    String? hotelId,
    String? status,
    String? transactionType,
  }) async {
    final response = await _apiClient.get<Map<String, dynamic>>(
      ApiEndpoints.adminTransactions,
      queryParameters: {
        'limit': 50,
        if (hotelId != null && hotelId.isNotEmpty) 'hotelId': hotelId,
        if (status != null && status.isNotEmpty) 'status': status,
        if (transactionType != null && transactionType.isNotEmpty)
          'transactionType': transactionType,
      },
    );
    final items = response.data?['data'] as List<dynamic>? ?? [];
    return items.cast<Map<String, dynamic>>();
  }
}
