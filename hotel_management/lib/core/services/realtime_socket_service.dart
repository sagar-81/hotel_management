import 'dart:async';
import 'package:hotel_management/app/di/injection_container.dart';
import 'package:hotel_management/core/constants/env_config.dart';
import 'package:hotel_management/core/security/auth_storage_service.dart';
import 'package:socket_io_client/socket_io_client.dart' as io;

/// Lightweight singleton Socket.IO client for zero-polling real-time updates:
/// - `product:stock_updated` (live out-of-stock / plate count across customers)
/// - `order:created` (instant AI voice & KOT auto-print for Vendor/Admin)
class RealtimeSocketService {
  RealtimeSocketService._();

  static io.Socket? _socket;
  static String? _joinedHotelId;

  static final StreamController<Map<String, dynamic>> _stockController =
      StreamController<Map<String, dynamic>>.broadcast();
  static final StreamController<Map<String, dynamic>> _orderCreatedController =
      StreamController<Map<String, dynamic>>.broadcast();

  static Stream<Map<String, dynamic>> get stockUpdates =>
      _stockController.stream;
  static Stream<Map<String, dynamic>> get orderCreated =>
      _orderCreatedController.stream;

  static String _socketOrigin() {
    final apiBase = sl<EnvConfig>().apiBaseUrl;
    final uri = Uri.tryParse(apiBase);
    if (uri == null || !uri.hasScheme) return 'http://localhost:3000';
    final portPart = uri.hasPort ? ':${uri.port}' : '';
    return '${uri.scheme}://${uri.host}$portPart';
  }

  static Future<void> connect({String? hotelId}) async {
    if (hotelId != null && hotelId.isNotEmpty) {
      _joinedHotelId = hotelId;
    }

    if (_socket != null && _socket!.connected) {
      if (_joinedHotelId != null) {
        _socket!.emit('hotel:join', _joinedHotelId);
      }
      return;
    }

    String? token;
    try {
      token = await sl<AuthStorageService>().getAccessToken();
    } catch (_) {}

    final origin = _socketOrigin();
    _socket?.dispose();
    _socket = io.io(
      origin,
      io.OptionBuilder()
          .setTransports(['websocket'])
          .enableAutoConnect()
          .enableReconnection()
          .setAuth({if (token != null && token.isNotEmpty) 'token': token})
          .build(),
    );

    _socket!.onConnect((_) {
      if (_joinedHotelId != null) {
        _socket!.emit('hotel:join', _joinedHotelId);
      }
    });

    _socket!.on('product:stock_updated', (data) {
      if (data is Map) {
        _stockController.add(Map<String, dynamic>.from(data));
      }
    });

    _socket!.on('order:created', (data) {
      if (data is Map) {
        _orderCreatedController.add(Map<String, dynamic>.from(data));
      }
    });
  }
}
