import 'dart:async';

import 'package:dio/dio.dart';
import 'package:hotel_management/core/errors/failures.dart';
import 'package:hotel_management/core/network/dio_error_mapper.dart';

/// Base class for data-layer exceptions before mapping to domain [Failure]s.
abstract class AppException implements Exception {
  const AppException(this.message, {this.statusCode});

  final String message;
  final int? statusCode;

  @override
  String toString() => message;
}

class ServerException extends AppException {
  const ServerException(super.message, {super.statusCode});
}

class NetworkException extends AppException {
  const NetworkException([
    super.message =
        'No internet connection. Please check your Wi-Fi or mobile data and try again.',
  ]);
}

class UnauthorizedException extends AppException {
  const UnauthorizedException([
    super.message = 'Your session has expired. Please sign in again.',
  ]) : super(statusCode: 401);
}

class CacheException extends AppException {
  const CacheException([super.message = 'Unable to access saved app data.']);
}

class ValidationException extends AppException {
  const ValidationException(super.message) : super(statusCode: 400);
}

class RequestCancelledException extends AppException {
  const RequestCancelledException([super.message = 'Request was cancelled.']);
}

const String kNoInternetMessage =
    'No internet connection. Please check your Wi-Fi or mobile data and try again.';
const String kServerDownMessage =
    'Server is currently down or unreachable. Please try again in a moment.';
const String kTimeoutMessage =
    'Request timed out. Please check your internet connection and try again.';

bool isNetworkErrorMessage(String message) {
  final lower = message.toLowerCase();
  return lower.contains('no internet') ||
      lower.contains('check your wi-fi') ||
      lower.contains('check your connection') ||
      lower.contains('network');
}

bool isServerDownErrorMessage(String message) {
  final lower = message.toLowerCase();
  return lower.contains('server is currently down') ||
      lower.contains('server is temporarily') ||
      lower.contains('server unavailable') ||
      lower.contains('unreachable');
}

/// Converts any exception, [Failure], [DioException], or raw error string
/// into a clear, user-friendly message without technical jargon.
String formatErrorMessage(Object error) {
  if (error is AppException) return humanizeErrorMessage(error.message);
  if (error is Failure) return humanizeErrorMessage(error.message);
  if (error is DioException) {
    return humanizeErrorMessage(DioErrorMapper.map(error).message);
  }
  if (error is TimeoutException) return kTimeoutMessage;
  return humanizeErrorMessage(error.toString());
}

String humanizeErrorMessage(String raw) {
  var msg = raw.trim();
  if (msg.isEmpty || msg.startsWith("Instance of '")) {
    return 'Something went wrong. Please try again.';
  }

  // Unwrap legacy AppException.toString format if passed as a plain string.
  final appExMatch = RegExp(
    r'^(?:ServerException|NetworkException|UnauthorizedException|CacheException|ValidationException|RequestCancelledException)\(statusCode:\s*[^,]+,\s*message:\s*(.+)\)$',
    dotAll: true,
  ).firstMatch(msg);
  if (appExMatch != null) {
    msg = appExMatch.group(1)!.trim();
  }

  msg = msg
      .replaceFirst(RegExp(r'^Exception:\s*', caseSensitive: false), '')
      .replaceFirst(RegExp(r'^Error:\s*', caseSensitive: false), '')
      .trim();

  final lower = msg.toLowerCase();

  if (lower.contains('connection refused') ||
      lower.contains('econnrefused') ||
      lower.contains('err_connection_refused') ||
      lower.contains('bad gateway') ||
      lower.contains('service unavailable') ||
      lower.contains('gateway timeout') ||
      lower.contains('status code of 502') ||
      lower.contains('status code of 503') ||
      lower.contains('status code of 504') ||
      lower == 'server error occurred.' ||
      lower == 'internal server error') {
    return kServerDownMessage;
  }

  if (lower.contains('timed out') ||
      lower.contains('timeoutexception') ||
      lower.contains('connectiontimeout') ||
      lower.contains('receivetimeout') ||
      lower.contains('sendtimeout')) {
    return kTimeoutMessage;
  }

  if (lower.contains('socketexception') ||
      lower.contains('failed host lookup') ||
      lower.contains('network is unreachable') ||
      lower.contains('no route to host') ||
      lower.contains('software caused connection abort') ||
      lower.contains('connection reset') ||
      lower.contains('connection closed') ||
      lower.contains('connectionerror') ||
      lower.contains('xmlhttprequest') ||
      lower.contains('clientexception') ||
      lower.contains('failed to fetch') ||
      lower.contains('err_internet_disconnected') ||
      lower.contains('err_network_changed') ||
      lower.contains('err_name_not_resolved') ||
      lower.contains('handshakeexception')) {
    return kNoInternetMessage;
  }

  if (lower.contains('dioexception')) {
    return kNoInternetMessage;
  }

  if (lower.contains('formatexception') ||
      lower.contains('typeerror') ||
      lower.contains('rangeerror') ||
      lower.contains('stateerror') ||
      lower.contains('nosuchmethoderror') ||
      lower.contains('is not a subtype of')) {
    return 'Something went wrong while loading data. Please try again.';
  }

  return msg;
}
