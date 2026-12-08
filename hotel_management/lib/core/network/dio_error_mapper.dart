import 'package:dio/dio.dart';
import 'package:hotel_management/core/errors/exceptions.dart';

/// Maps [DioException] instances to domain-friendly [AppException] types.
abstract final class DioErrorMapper {
  static AppException map(DioException error) {
    switch (error.type) {
      case DioExceptionType.connectionTimeout:
      case DioExceptionType.sendTimeout:
      case DioExceptionType.receiveTimeout:
      case DioExceptionType.transformTimeout:
        return const NetworkException(
          'Request timed out. Please check your connection and try again.',
        );
      case DioExceptionType.connectionError:
        return const NetworkException(
          'Unable to connect to the server. Please check your internet connection.',
        );
      case DioExceptionType.badCertificate:
        return const NetworkException('Secure connection verification failed.');
      case DioExceptionType.cancel:
        return const ServerException('Request was cancelled.');
      case DioExceptionType.badResponse:
      case DioExceptionType.unknown:
        final statusCode = error.response?.statusCode;
        final serverMessage = _extractMessage(error.response?.data);

        if (statusCode == 401) {
          return UnauthorizedException(
            serverMessage ?? 'Session expired. Please sign in again.',
          );
        }
        if (statusCode == 400 || statusCode == 422) {
          return ValidationException(serverMessage ?? 'Invalid request data.');
        }
        return ServerException(
          serverMessage ?? 'Server error occurred.',
          statusCode: statusCode,
        );
    }
  }

  static String? _extractMessage(dynamic data) {
    if (data is Map<String, dynamic>) {
      final message = data['message'];
      if (message is String && message.trim().isNotEmpty) {
        return message.trim();
      }
    }
    return null;
  }
}
