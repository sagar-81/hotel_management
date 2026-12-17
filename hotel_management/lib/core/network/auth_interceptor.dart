import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:hotel_management/core/network/api_endpoints.dart';
import 'package:hotel_management/core/security/auth_session_manager.dart';
import 'package:hotel_management/core/security/auth_storage_service.dart';
import 'package:hotel_management/core/utils/app_logger.dart';

/// Callback signature for refreshing an expired access token via Node.js API.
typedef TokenRefreshCallback = Future<String?> Function(String refreshToken);

/// Serialized Dio interceptor that injects bearer tokens and coordinates
/// 401 unauthorized handling with a refresh-token placeholder.
class AuthInterceptor extends QueuedInterceptor {
  AuthInterceptor({
    required AuthStorageService authStorage,
    required AuthSessionManager sessionManager,
    required AppLogger logger,
    this.onRefreshToken,
  }) : _authStorage = authStorage,
       _sessionManager = sessionManager,
       _logger = logger;

  final AuthStorageService _authStorage;
  final AuthSessionManager _sessionManager;
  final AppLogger _logger;
  final TokenRefreshCallback? onRefreshToken;

  static const Set<String> _publicPaths = {
    ApiEndpoints.login,
    ApiEndpoints.registerCustomer,
    ApiEndpoints.forgotPassword,
    ApiEndpoints.refreshToken,
  };

  bool _isPublicPath(String path) =>
      _publicPaths.contains(path) || path.startsWith('/public/');

  @override
  Future<void> onRequest(
    RequestOptions options,
    RequestInterceptorHandler handler,
  ) async {
    if (!_isPublicPath(options.path)) {
      final token = await _authStorage.getAccessToken();
      if (token != null && token.isNotEmpty) {
        options.headers['Authorization'] = 'Bearer $token';
      }
    }
    handler.next(options);
  }

  @override
  Future<void> onError(
    DioException err,
    ErrorInterceptorHandler handler,
  ) async {
    final statusCode = err.response?.statusCode;
    final isAuthEndpoint = _isPublicPath(err.requestOptions.path);
    final alreadyRetried = err.requestOptions.extra['retried'] == true;

    if (statusCode == 401 && !isAuthEndpoint && !alreadyRetried) {
      final refreshToken = await _authStorage.getRefreshToken();
      if (refreshToken != null &&
          refreshToken.isNotEmpty &&
          onRefreshToken != null) {
        try {
          final newToken = await onRefreshToken!(refreshToken);
          if (newToken != null && newToken.isNotEmpty) {
            final retryOptions = err.requestOptions
              ..headers['Authorization'] = 'Bearer $newToken'
              ..extra['retried'] = true;
            if (kIsWeb && retryOptions.data == null) {
              retryOptions.sendTimeout = null;
            }
            final dio = Dio(BaseOptions(baseUrl: retryOptions.baseUrl));
            final response = await dio.fetch<dynamic>(retryOptions);
            return handler.resolve(response);
          }
        } catch (refreshError, stackTrace) {
          _logger.error(
            'Refresh token attempt failed',
            error: refreshError,
            stackTrace: stackTrace,
            tag: 'Network',
          );
        }
      }

      await _authStorage.clearAuthData();
      _sessionManager.notifyUnauthorized();
    }

    handler.next(err);
  }
}
