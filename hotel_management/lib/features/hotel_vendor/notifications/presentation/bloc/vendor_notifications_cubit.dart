import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:hotel_management/core/errors/exceptions.dart';
import 'package:hotel_management/core/network/api_client.dart';
import 'package:hotel_management/core/network/api_endpoints.dart';
import 'package:hotel_management/core/notifications/notification_alert_service.dart';

class VendorNotificationItem extends Equatable {
  const VendorNotificationItem({
    required this.id,
    required this.type,
    required this.title,
    required this.body,
    required this.playSound,
    required this.isRead,
    required this.metadata,
    required this.createdAt,
  });

  final String id;
  final String type;
  final String title;
  final String body;
  final bool playSound;
  final bool isRead;
  final Map<String, dynamic> metadata;
  final String createdAt;

  String? get tableNumber => metadata['tableNumber'] as String?;
  String? get orderNumber => metadata['orderNumber'] as String?;

  factory VendorNotificationItem.fromJson(Map<String, dynamic> json) {
    return VendorNotificationItem(
      id: (json['id'] as String?) ?? '',
      type: (json['type'] as String?) ?? 'NEW_ORDER',
      title: (json['title'] as String?) ?? '',
      body: (json['body'] as String?) ?? '',
      playSound: (json['playSound'] as bool?) ?? true,
      isRead: (json['isRead'] as bool?) ?? false,
      metadata: (json['metadata'] as Map<String, dynamic>?) ?? const {},
      createdAt: (json['createdAt'] as String?) ?? '',
    );
  }

  @override
  List<Object?> get props => [id, type, title, isRead, createdAt];
}

class VendorNotificationsState extends Equatable {
  const VendorNotificationsState({
    this.isLoading = false,
    this.errorMessage,
    this.unreadCount = 0,
    this.items = const [],
  });

  final bool isLoading;
  final String? errorMessage;
  final int unreadCount;
  final List<VendorNotificationItem> items;

  VendorNotificationsState copyWith({
    bool? isLoading,
    String? errorMessage,
    bool clearError = false,
    int? unreadCount,
    List<VendorNotificationItem>? items,
  }) {
    return VendorNotificationsState(
      isLoading: isLoading ?? this.isLoading,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      unreadCount: unreadCount ?? this.unreadCount,
      items: items ?? this.items,
    );
  }

  @override
  List<Object?> get props => [isLoading, errorMessage, unreadCount, items];
}

class VendorNotificationsCubit extends Cubit<VendorNotificationsState> {
  VendorNotificationsCubit(this._apiClient, this._alertService)
    : super(const VendorNotificationsState());

  final ApiClient _apiClient;
  final NotificationAlertService _alertService;

  Future<void> loadNotifications() async {
    emit(state.copyWith(isLoading: true, clearError: true));
    try {
      final res = await _apiClient.get<Map<String, dynamic>>(
        ApiEndpoints.vendorNotifications,
      );
      final rawList = res.data?['data'] as List<dynamic>? ?? [];
      final meta = res.data?['meta'] as Map<String, dynamic>? ?? {};
      final items = rawList
          .map((e) => VendorNotificationItem.fromJson(e as Map<String, dynamic>))
          .toList();
      final unreadCount = (meta['unreadCount'] as num?)?.toInt() ?? 0;

      emit(
        state.copyWith(
          isLoading: false,
          items: items,
          unreadCount: unreadCount,
        ),
      );
    } catch (e) {
      emit(
        state.copyWith(isLoading: false, errorMessage: formatErrorMessage(e)),
      );
    }
  }

  Future<void> handleIncomingNotification(VendorNotificationItem item) async {
    await _alertService.playKitchenOrPaymentAlert(playSound: item.playSound);
    emit(
      state.copyWith(
        items: [item, ...state.items],
        unreadCount: state.unreadCount + 1,
      ),
    );
  }

  Future<void> markAllRead() async {
    try {
      await _apiClient.patch<Map<String, dynamic>>(
        '${ApiEndpoints.vendorNotifications}/read-all',
      );
      await loadNotifications();
    } catch (_) {}
  }
}
