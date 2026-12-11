import 'package:hotel_management/core/network/api_client.dart';
import 'package:hotel_management/core/network/api_endpoints.dart';
import 'package:hotel_management/features/support/data/models/support_models.dart';

class SupportRemoteDataSource {
  const SupportRemoteDataSource(this._apiClient);

  final ApiClient _apiClient;

  // Platform Contact (Admin <-> Vendor)
  Future<PlatformContactInfo> fetchAdminPlatformContact() async {
    final res = await _apiClient.get<Map<String, dynamic>>(
      ApiEndpoints.adminSettingsContact,
    );
    return PlatformContactInfo.fromJson(
      res.data?['data'] as Map<String, dynamic>? ?? {},
    );
  }

  Future<PlatformContactInfo> updateAdminPlatformContact(
    Map<String, dynamic> payload,
  ) async {
    final res = await _apiClient.put<Map<String, dynamic>>(
      ApiEndpoints.adminSettingsContact,
      data: payload,
    );
    return PlatformContactInfo.fromJson(
      res.data?['data'] as Map<String, dynamic>? ?? {},
    );
  }

  Future<PlatformContactInfo> fetchVendorPlatformContact() async {
    final res = await _apiClient.get<Map<String, dynamic>>(
      ApiEndpoints.vendorPlatformContact,
    );
    return PlatformContactInfo.fromJson(
      res.data?['data'] as Map<String, dynamic>? ?? {},
    );
  }

  // Hotel Contact, Policies & FAQs
  Future<HotelContactInfo> fetchPublicHotelContact(String slug) async {
    final res = await _apiClient.get<Map<String, dynamic>>(
      '${ApiEndpoints.publicHotels}/$slug/contact',
    );
    return HotelContactInfo.fromJson(
      res.data?['data'] as Map<String, dynamic>? ?? {},
    );
  }

  Future<HotelPoliciesInfo> fetchPublicPolicies(String slug) async {
    final res = await _apiClient.get<Map<String, dynamic>>(
      '${ApiEndpoints.publicHotels}/$slug/policies',
    );
    return HotelPoliciesInfo.fromJson(
      res.data?['data'] as Map<String, dynamic>? ?? {},
    );
  }

  Future<HotelPoliciesInfo> fetchVendorPolicies() async {
    final res = await _apiClient.get<Map<String, dynamic>>(
      ApiEndpoints.vendorPolicies,
    );
    return HotelPoliciesInfo.fromJson(
      res.data?['data'] as Map<String, dynamic>? ?? {},
    );
  }

  Future<HotelPoliciesInfo> updateVendorPolicies(
    Map<String, dynamic> payload,
  ) async {
    final res = await _apiClient.put<Map<String, dynamic>>(
      ApiEndpoints.vendorPolicies,
      data: payload,
    );
    return HotelPoliciesInfo.fromJson(
      res.data?['data'] as Map<String, dynamic>? ?? {},
    );
  }

  Future<List<HotelFaqItem>> fetchPublicFaqs(String slug) async {
    final res = await _apiClient.get<Map<String, dynamic>>(
      '${ApiEndpoints.publicHotels}/$slug/faqs',
    );
    final data = res.data?['data'] as Map<String, dynamic>? ?? {};
    final list = data['faqs'] as List<dynamic>? ?? [];
    return list
        .map((e) => HotelFaqItem.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<List<HotelFaqItem>> fetchVendorFaqs() async {
    final res = await _apiClient.get<Map<String, dynamic>>(
      ApiEndpoints.vendorFaqs,
    );
    final list = res.data?['data'] as List<dynamic>? ?? [];
    return list
        .map((e) => HotelFaqItem.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<HotelFaqItem> createVendorFaq(Map<String, dynamic> payload) async {
    final res = await _apiClient.post<Map<String, dynamic>>(
      ApiEndpoints.vendorFaqs,
      data: payload,
    );
    return HotelFaqItem.fromJson(
      res.data?['data'] as Map<String, dynamic>? ?? {},
    );
  }

  Future<HotelFaqItem> updateVendorFaq(
    String faqId,
    Map<String, dynamic> payload,
  ) async {
    final res = await _apiClient.put<Map<String, dynamic>>(
      '${ApiEndpoints.vendorFaqs}/$faqId',
      data: payload,
    );
    return HotelFaqItem.fromJson(
      res.data?['data'] as Map<String, dynamic>? ?? {},
    );
  }

  Future<void> deleteVendorFaq(String faqId) async {
    await _apiClient.delete<Map<String, dynamic>>(
      '${ApiEndpoints.vendorFaqs}/$faqId',
    );
  }

  // Feedback
  Future<CustomerFeedbackItem> submitCustomerFeedback(
    Map<String, dynamic> payload,
  ) async {
    final res = await _apiClient.post<Map<String, dynamic>>(
      ApiEndpoints.customerFeedback,
      data: payload,
    );
    return CustomerFeedbackItem.fromJson(
      res.data?['data'] as Map<String, dynamic>? ?? {},
    );
  }

  Future<List<CustomerFeedbackItem>> fetchVendorFeedback() async {
    final res = await _apiClient.get<Map<String, dynamic>>(
      ApiEndpoints.vendorFeedback,
    );
    final list = res.data?['data'] as List<dynamic>? ?? [];
    return list
        .map((e) => CustomerFeedbackItem.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  // Live Chat Tickets & Messages
  Future<List<ChatTicketItem>> fetchAdminVendorChats() async {
    final res = await _apiClient.get<Map<String, dynamic>>(
      ApiEndpoints.adminChats,
    );
    final list = res.data?['data'] as List<dynamic>? ?? [];
    return list
        .map((e) => ChatTicketItem.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<ChatTicketItem> openAdminVendorChat(String hotelId) async {
    final res = await _apiClient.post<Map<String, dynamic>>(
      '${ApiEndpoints.adminChats}/hotels/$hotelId',
    );
    return ChatTicketItem.fromJson(
      res.data?['data'] as Map<String, dynamic>? ?? {},
    );
  }

  Future<List<ChatTicketItem>> fetchVendorCustomerTickets() async {
    final res = await _apiClient.get<Map<String, dynamic>>(
      ApiEndpoints.vendorSupportTickets,
    );
    final list = res.data?['data'] as List<dynamic>? ?? [];
    return list
        .map((e) => ChatTicketItem.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<ChatTicketItem> createCustomerTicket(
    Map<String, dynamic> payload,
  ) async {
    final res = await _apiClient.post<Map<String, dynamic>>(
      ApiEndpoints.customerSupportTickets,
      data: payload,
    );
    final data = res.data?['data'] as Map<String, dynamic>? ?? {};
    return ChatTicketItem.fromJson(
      data['ticket'] as Map<String, dynamic>? ?? {},
    );
  }

  Future<List<ChatMessageItem>> fetchMessages(String endpointPath) async {
    final res = await _apiClient.get<Map<String, dynamic>>(endpointPath);
    final data = res.data?['data'] as Map<String, dynamic>? ?? {};
    final list = data['messages'] as List<dynamic>? ?? [];
    return list
        .map((e) => ChatMessageItem.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<ChatMessageItem> sendMessage(
    String endpointPath,
    Map<String, dynamic> payload,
  ) async {
    final res = await _apiClient.post<Map<String, dynamic>>(
      endpointPath,
      data: payload,
    );
    return ChatMessageItem.fromJson(
      res.data?['data'] as Map<String, dynamic>? ?? {},
    );
  }

  Future<void> markRead(String endpointPath) async {
    await _apiClient.patch<Map<String, dynamic>>(endpointPath);
  }

  // Post-Order Product Rating
  Future<void> rateOrderProduct(
    String orderId,
    Map<String, dynamic> payload,
  ) async {
    await _apiClient.post<Map<String, dynamic>>(
      '${ApiEndpoints.customerOrders}/$orderId/rate',
      data: payload,
    );
  }
}
