import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:hotel_management/core/constants/app_constants.dart';
import 'package:hotel_management/core/constants/env_config.dart';
import 'package:hotel_management/core/network/auth_interceptor.dart';
import 'package:hotel_management/core/network/dio_error_mapper.dart';
import 'package:hotel_management/core/security/auth_session_manager.dart';
import 'package:hotel_management/core/security/auth_storage_service.dart';
import 'package:hotel_management/core/utils/app_logger.dart';

/// Reusable Dio-based HTTP client configured for the HotelFlow Node.js API.
class ApiClient {
  ApiClient({
    required EnvConfig envConfig,
    required AuthStorageService authStorage,
    required AuthSessionManager sessionManager,
    required AppLogger logger,
    Dio? dio,
    TokenRefreshCallback? onRefreshToken,
  }) : _logger = logger,
       _dio =
           dio ??
           Dio(
             BaseOptions(
               baseUrl: envConfig.apiBaseUrl,
               connectTimeout: AppConstants.connectTimeout,
               receiveTimeout: AppConstants.receiveTimeout,
               sendTimeout: kIsWeb ? null : AppConstants.sendTimeout,
               headers: const {
                 'Content-Type': 'application/json',
                 'Accept': 'application/json',
               },
             ),
           ) {
    _dio.interceptors.addAll([
      AuthInterceptor(
        authStorage: authStorage,
        sessionManager: sessionManager,
        logger: logger,
        onRefreshToken: onRefreshToken,
      ),
      if (envConfig.enableLogging) _SafeLoggingInterceptor(_logger),
    ]);
  }

  final Dio _dio;
  final AppLogger _logger;

  Dio get rawDio => _dio;

  Future<Response<T>> get<T>(
    String path, {
    Map<String, dynamic>? queryParameters,
    Options? options,
    CancelToken? cancelToken,
  }) async {
    try {
      return await _dio.get<T>(
        path,
        queryParameters: queryParameters,
        options: options,
        cancelToken: cancelToken,
      );
    } on DioException catch (e) {
      throw DioErrorMapper.map(e);
    }
  }

  Future<Response<T>> post<T>(
    String path, {
    Object? data,
    Map<String, dynamic>? queryParameters,
    Options? options,
  }) async {
    try {
      return await _dio.post<T>(
        path,
        data: data,
        queryParameters: queryParameters,
        options: options,
      );
    } on DioException catch (e) {
      throw DioErrorMapper.map(e);
    }
  }

  Future<Response<T>> put<T>(
    String path, {
    Object? data,
    Map<String, dynamic>? queryParameters,
    Options? options,
  }) async {
    try {
      return await _dio.put<T>(
        path,
        data: data,
        queryParameters: queryParameters,
        options: options,
      );
    } on DioException catch (e) {
      throw DioErrorMapper.map(e);
    }
  }

  Future<Response<T>> patch<T>(
    String path, {
    Object? data,
    Map<String, dynamic>? queryParameters,
    Options? options,
  }) async {
    try {
      return await _dio.patch<T>(
        path,
        data: data,
        queryParameters: queryParameters,
        options: options,
      );
    } on DioException catch (e) {
      throw DioErrorMapper.map(e);
    }
  }

  Future<Response<T>> delete<T>(
    String path, {
    Object? data,
    Map<String, dynamic>? queryParameters,
    Options? options,
  }) async {
    try {
      return await _dio.delete<T>(
        path,
        data: data,
        queryParameters: queryParameters,
        options: options,
      );
    } on DioException catch (e) {
      throw DioErrorMapper.map(e);
    }
  }
}

class _SafeLoggingInterceptor extends Interceptor {
  const _SafeLoggingInterceptor(this._logger);

  final AppLogger _logger;

  @override
  void onRequest(RequestOptions options, RequestInterceptorHandler handler) {
    _logger.info('--> ${options.method} ${options.path}', tag: 'HTTP');
    handler.next(options);
  }

  @override
  void onResponse(
    Response<dynamic> response,
    ResponseInterceptorHandler handler,
  ) {
    _logger.info(
      '<-- ${response.statusCode} ${response.requestOptions.path}',
      tag: 'HTTP',
    );
    handler.next(response);
  }

  @override
  void onError(DioException err, ErrorInterceptorHandler handler) {
    _logger.warning(
      '<-- ERROR ${err.response?.statusCode ?? err.type.name} '
      '${err.requestOptions.path}',
      tag: 'HTTP',
    );
    handler.next(err);
  }
}
