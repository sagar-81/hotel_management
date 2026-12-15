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
        return const RequestCancelledException('Request was cancelled.');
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
      final errors = data['errors'];
      if (errors is List && errors.isNotEmpty) {
        final details = errors
            .map((e) {
              if (e is Map) {
                final field = e['field']?.toString() ?? '';
                final msg = e['message']?.toString() ?? '';
                if (field.isNotEmpty && msg.isNotEmpty) {
                  return '${_prettifyField(field)}: $msg';
                }
                if (msg.isNotEmpty) return msg;
              }
              return e.toString();
            })
            .where((s) => s.trim().isNotEmpty)
            .toList();
        if (details.isNotEmpty) {
          return details.join('\n');
        }
      }

      final message = data['message'];
      if (message is String && message.trim().isNotEmpty) {
        return message.trim();
      }
    }
    return null;
  }

  static String _prettifyField(String field) {
    final cleaned = field.replaceFirst(RegExp(r'^(body|query|params)\.'), '');
    const map = {
      'vendorUser.password': 'Vendor Password',
      'vendorUser.email': 'Vendor Email',
      'vendorUser.fullName': 'Vendor Name',
      'ownerEmail': 'Owner Email',
      'ownerName': 'Owner Name',
      'slug': 'Hotel Slug',
      'name': 'Name',
    };
    return map[cleaned] ?? cleaned;
  }
}
