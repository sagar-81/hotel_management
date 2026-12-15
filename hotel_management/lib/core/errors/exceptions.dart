/// Base class for data-layer exceptions before mapping to domain [Failure]s.
abstract class AppException implements Exception {
  const AppException(this.message, {this.statusCode});

  final String message;
  final int? statusCode;

  @override
  String toString() =>
      '$runtimeType(statusCode: $statusCode, message: $message)';
}

class ServerException extends AppException {
  const ServerException(super.message, {super.statusCode});
}

class NetworkException extends AppException {
  const NetworkException([super.message = 'No internet connection.']);
}

class UnauthorizedException extends AppException {
  const UnauthorizedException([
    super.message = 'Session expired. Please sign in again.',
  ]) : super(statusCode: 401);
}

class CacheException extends AppException {
  const CacheException([super.message = 'Failed to access local storage.']);
}

class ValidationException extends AppException {
  const ValidationException(super.message) : super(statusCode: 400);
}

class RequestCancelledException extends AppException {
  const RequestCancelledException([super.message = 'Request cancelled.']);
}

String formatErrorMessage(Object error) {
  if (error is AppException) return error.message;
  return error.toString();
}
