import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hotel_management/core/constants/env_config.dart';
import 'package:hotel_management/core/errors/exceptions.dart';
import 'package:hotel_management/core/network/api_client.dart';
import 'package:hotel_management/core/security/auth_session_manager.dart';
import 'package:hotel_management/core/security/auth_storage_service.dart';
import 'package:hotel_management/core/storage/secure_storage_service.dart';
import 'package:hotel_management/core/utils/app_logger.dart';
import 'package:hotel_management/features/authentication/data/models/auth_user_model.dart';
import 'package:hotel_management/shared/enums/user_role.dart';

class _InMemorySecureStorage implements SecureStorageService {
  final Map<String, String> _store = {};

  @override
  Future<void> delete({required String key}) async => _store.remove(key);

  @override
  Future<void> deleteAll() async => _store.clear();

  @override
  Future<String?> read({required String key}) async => _store[key];

  @override
  Future<void> write({required String key, required String value}) async {
    _store[key] = value;
  }
}

class _StubHttpClientAdapter implements HttpClientAdapter {
  _StubHttpClientAdapter(this._responder);

  final ResponseBody Function(RequestOptions options) _responder;
  RequestOptions? lastRequest;

  @override
  void close({bool force = false}) {}

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    lastRequest = options;
    return _responder(options);
  }
}

void main() {
  late AuthStorageService authStorage;
  late AuthSessionManager sessionManager;
  late ApiClient apiClient;

  ApiClient buildClient(_StubHttpClientAdapter adapter) {
    final client = ApiClient(
      envConfig: const EnvConfig(
        environment: Environment.dev,
        apiBaseUrl: 'http://localhost:3000/api/v1',
        enableLogging: false,
      ),
      authStorage: authStorage,
      sessionManager: sessionManager,
      logger: const AppLogger(enabled: false),
    );
    client.rawDio.httpClientAdapter = adapter;
    return client;
  }

  setUp(() {
    authStorage = AuthStorageService(_InMemorySecureStorage());
    sessionManager = AuthSessionManager();
  });

  tearDown(() async {
    await sessionManager.dispose();
  });

  test('injects Bearer token on protected requests', () async {
    await authStorage.saveSession(
      accessToken: 'jwt_token_abc',
      refreshToken: 'refresh_xyz',
      user: const AuthUserModel(
        id: '1',
        fullName: 'Alex',
        email: 'alex@example.com',
        role: UserRole.customer,
      ),
    );

    final adapter = _StubHttpClientAdapter(
      (_) => ResponseBody.fromString(
        jsonEncode({'ok': true}),
        200,
        headers: {
          Headers.contentTypeHeader: [Headers.jsonContentType],
        },
      ),
    );
    apiClient = buildClient(adapter);

    final response = await apiClient.get<Map<String, dynamic>>(
      '/customer/hotels',
    );
    expect(response.statusCode, 200);
    expect(
      adapter.lastRequest?.headers['Authorization'],
      'Bearer jwt_token_abc',
    );
  });

  test('clears tokens and emits unauthorized event on 401 response', () async {
    await authStorage.saveSession(
      accessToken: 'expired_token',
      refreshToken: 'refresh_xyz',
      user: const AuthUserModel(
        id: '1',
        fullName: 'Alex',
        email: 'alex@example.com',
        role: UserRole.customer,
      ),
    );

    final adapter = _StubHttpClientAdapter(
      (_) => ResponseBody.fromString(
        jsonEncode({'message': 'Token expired'}),
        401,
        headers: {
          Headers.contentTypeHeader: [Headers.jsonContentType],
        },
      ),
    );
    apiClient = buildClient(adapter);

    var unauthorizedFired = false;
    final sub = sessionManager.onUnauthorized.listen((_) {
      unauthorizedFired = true;
    });
    addTearDown(sub.cancel);

    await expectLater(
      () => apiClient.get<dynamic>('/vendor/dashboard'),
      throwsA(isA<UnauthorizedException>()),
    );

    await Future<void>.delayed(Duration.zero);
    expect(unauthorizedFired, isTrue);
    expect(await authStorage.getAccessToken(), isNull);
  });

  test('maps 500 server response to ServerException', () async {
    final adapter = _StubHttpClientAdapter(
      (_) => ResponseBody.fromString(
        jsonEncode({'message': 'Database unavailable'}),
        500,
        headers: {
          Headers.contentTypeHeader: [Headers.jsonContentType],
        },
      ),
    );
    apiClient = buildClient(adapter);

    await expectLater(
      () => apiClient.get<dynamic>('/customer/hotels'),
      throwsA(
        isA<ServerException>().having((e) => e.statusCode, 'statusCode', 500),
      ),
    );
  });
}
