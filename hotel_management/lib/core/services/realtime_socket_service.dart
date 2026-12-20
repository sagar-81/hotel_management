import 'dart:async';
import 'package:hotel_management/app/di/injection_container.dart';
import 'package:hotel_management/core/constants/env_config.dart';
import 'package:hotel_management/core/security/auth_storage_service.dart';
import 'package:socket_io_client/socket_io_client.dart' as io;

/// Lightweight singleton Socket.IO client for zero-polling real-time updates:
/// - `product:stock_updated` (live out-of-stock / plate count across customers)
/// - `order:created` (instant AI voice & KOT auto-print for Vendor/Admin)
/// - `order:status_updated` (live PREPARING / READY / SERVED / PAID updates)
class RealtimeSocketService {
  RealtimeSocketService._();

  static io.Socket? _socket;
  static String? _joinedHotelId;
  static String? _joinedTableHotelId;
  static String? _joinedTableId;
  static String? _connectedToken;
  static final Set<String> _joinedOrderIds = <String>{};

  static final StreamController<Map<String, dynamic>> _stockController =
      StreamController<Map<String, dynamic>>.broadcast();
  static final StreamController<Map<String, dynamic>> _orderCreatedController =
      StreamController<Map<String, dynamic>>.broadcast();
  static final StreamController<Map<String, dynamic>> _orderStatusController =
      StreamController<Map<String, dynamic>>.broadcast();
  static final StreamController<Map<String, dynamic>> _orderUpdatedController =
      StreamController<Map<String, dynamic>>.broadcast();
  static final StreamController<Map<String, dynamic>> _pendingCountController =
      StreamController<Map<String, dynamic>>.broadcast();
  static final StreamController<Map<String, dynamic>> _waiterCallController =
      StreamController<Map<String, dynamic>>.broadcast();
  static final StreamController<Map<String, dynamic>> _tableCartController =
      StreamController<Map<String, dynamic>>.broadcast();

  static Stream<Map<String, dynamic>> get stockUpdates =>
      _stockController.stream;
  static Stream<Map<String, dynamic>> get orderCreated =>
      _orderCreatedController.stream;
  static Stream<Map<String, dynamic>> get orderStatusUpdated =>
      _orderStatusController.stream;
  static Stream<Map<String, dynamic>> get orderUpdated =>
      _orderUpdatedController.stream;
  static Stream<Map<String, dynamic>> get pendingOrderCountUpdates =>
      _pendingCountController.stream;
  static Stream<Map<String, dynamic>> get tableCallWaiter =>
      _waiterCallController.stream;
  static Stream<Map<String, dynamic>> get tableCartUpdates =>
      _tableCartController.stream;

  static Future<void> joinTableCart(String hotelId, String tableId) async {
    _joinedTableHotelId = hotelId;
    _joinedTableId = tableId;
    await connect();
    _socket?.emit('table:join', {'hotelId': hotelId, 'tableId': tableId});
  }

  static void emitTableCartSet({
    required String hotelId,
    required String tableId,
    required List<Map<String, dynamic>> items,
    String updatedBy = 'Guest',
  }) {
    _socket?.emit('table:cart_set', {
      'hotelId': hotelId,
      'tableId': tableId,
      'items': items,
      'updatedBy': updatedBy,
    });
  }

  static void emitTableCartClear(String hotelId, String tableId) {
    _socket?.emit('table:cart_clear', {'hotelId': hotelId, 'tableId': tableId});
  }

  static String _socketOrigin() {
    final apiBase = sl<EnvConfig>().apiBaseUrl;
    final uri = Uri.tryParse(apiBase);
    if (uri == null || !uri.hasScheme) return 'http://localhost:3000';
    final portPart = uri.hasPort ? ':${uri.port}' : '';
    return '${uri.scheme}://${uri.host}$portPart';
  }

  static void _emitJoins() {
    final socket = _socket;
    if (socket == null || !socket.connected) return;
    if (_joinedHotelId != null && _joinedHotelId!.isNotEmpty) {
      socket.emit('hotel:join', _joinedHotelId);
    }
    for (final orderId in _joinedOrderIds) {
      socket.emit('order:join', orderId);
    }
  }

  /// Subscribes to live status updates (`PREPARING`, `READY`, `SERVED`, `PAID`)
  /// for a specific order without polling any HTTP endpoints.
  static Future<void> joinOrder(String orderId) async {
    final clean = orderId.trim();
    if (clean.isEmpty) return;
    _joinedOrderIds.add(clean);
    if (_socket != null && _socket!.connected) {
      _socket!.emit('order:join', clean);
    } else {
      await connect();
    }
  }

  static Future<void> connect({String? hotelId}) async {
    if (hotelId != null && hotelId.isNotEmpty) {
      _joinedHotelId = hotelId;
    }

    String? token;
    try {
      token = await sl<AuthStorageService>().getAccessToken();
    } catch (_) {}

    if (_socket != null &&
        _socket!.connected &&
        _connectedToken == token) {
      _emitJoins();
      return;
    }

    _connectedToken = token;
    final origin = _socketOrigin();
    _socket?.dispose();
    _socket = io.io(
      origin,
      io.OptionBuilder()
          .setTransports(['websocket', 'polling'])
          .enableAutoConnect()
          .enableReconnection()
          .setAuth({if (token != null && token.isNotEmpty) 'token': token})
          .build(),
    );

    _socket!.onConnect((_) => _emitJoins());
    _socket!.on('reconnect', (_) => _emitJoins());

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

    _socket!.on('order:status_updated', (data) {
      if (data is Map) {
        _orderStatusController.add(Map<String, dynamic>.from(data));
      }
    });

    _socket!.on('order:updated', (data) {
      if (data is Map) {
        _orderUpdatedController.add(Map<String, dynamic>.from(data));
      }
    });

    _socket!.on('order:pending_count', (data) {
      if (data is Map) {
        _pendingCountController.add(Map<String, dynamic>.from(data));
      }
    });

    _socket!.on('table:call_waiter', (data) {
      if (data is Map) {
        _waiterCallController.add(Map<String, dynamic>.from(data));
      }
    });

    _socket!.on('table:cart_updated', (data) {
      if (data is Map) {
        _tableCartController.add(Map<String, dynamic>.from(data));
      }
    });

    if (_joinedTableHotelId != null && _joinedTableId != null) {
      _socket!.emit('table:join', {
        'hotelId': _joinedTableHotelId,
        'tableId': _joinedTableId,
      });
    }
  }
}
