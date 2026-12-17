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
        return const NetworkException(kTimeoutMessage);
      case DioExceptionType.connectionError:
        return _mapConnectionError(error.error);
      case DioExceptionType.badCertificate:
        return const NetworkException(
          'Secure connection failed. Please check your network and try again.',
        );
      case DioExceptionType.cancel:
        return const RequestCancelledException('Request was cancelled.');
      case DioExceptionType.unknown:
        if (error.response == null) {
          return _mapConnectionError(error.error);
        }
        return _mapResponseError(error);
      case DioExceptionType.badResponse:
        return _mapResponseError(error);
    }
  }

  static NetworkException _mapConnectionError(Object? innerError) {
    final raw = (innerError?.toString() ?? '').toLowerCase();
    if (raw.contains('connection refused') ||
        raw.contains('econnrefused') ||
        raw.contains('err_connection_refused')) {
      return const NetworkException(kServerDownMessage);
    }
    if (raw.contains('failed host lookup') ||
        raw.contains('network is unreachable') ||
        raw.contains('no route to host') ||
        raw.contains('err_internet_disconnected') ||
        raw.contains('err_name_not_resolved')) {
      return const NetworkException(kNoInternetMessage);
    }
    return const NetworkException(
      'No internet connection or server is down. Please check your Wi-Fi / mobile data and try again.',
    );
  }

  static AppException _mapResponseError(DioException error) {
    final statusCode = error.response?.statusCode;
    final serverMessage = _extractMessage(error.response?.data);

    if (statusCode == 401) {
      return UnauthorizedException(
        serverMessage ?? 'Your session has expired. Please sign in again.',
      );
    }
    if (statusCode == 403) {
      return ServerException(
        serverMessage ?? 'You do not have permission to perform this action.',
        statusCode: statusCode,
      );
    }
    if (statusCode == 404) {
      return ServerException(
        serverMessage ?? 'Requested details could not be found.',
        statusCode: statusCode,
      );
    }
    if (statusCode == 429) {
      return ServerException(
        serverMessage ?? 'Too many requests right now. Please wait a moment and try again.',
        statusCode: statusCode,
      );
    }
    if (statusCode == 400 || statusCode == 422) {
      return ValidationException(
        serverMessage ?? 'Please check the entered details and try again.',
      );
    }
    if (statusCode != null && statusCode >= 500) {
      if (statusCode == 502 || statusCode == 503 || statusCode == 504) {
        return ServerException(kServerDownMessage, statusCode: statusCode);
      }
      final lowerMsg = (serverMessage ?? '').toLowerCase();
      final cleanServerMsg =
          (serverMessage == null ||
                  lowerMsg == 'internal server error' ||
                  lowerMsg == 'something went wrong')
              ? 'Server is temporarily unavailable. Please try again in a moment.'
              : serverMessage;
      return ServerException(cleanServerMsg, statusCode: statusCode);
    }
    return ServerException(
      humanizeErrorMessage(
        serverMessage ?? 'Something went wrong. Please try again.',
      ),
      statusCode: statusCode,
    );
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
