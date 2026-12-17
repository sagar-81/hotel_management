import 'package:equatable/equatable.dart';

/// Domain-level failure representation used across repositories and use cases.
abstract class Failure extends Equatable {
  const Failure(this.message, {this.statusCode});

  final String message;
  final int? statusCode;

  @override
  List<Object?> get props => [message, statusCode];
}

class ServerFailure extends Failure {
  const ServerFailure(super.message, {super.statusCode});
}

class NetworkFailure extends Failure {
  const NetworkFailure([
    super.message =
        'No internet connection. Please check your Wi-Fi or mobile data and try again.',
  ]);
}

class UnauthorizedFailure extends Failure {
  const UnauthorizedFailure([
    super.message = 'Your session has expired. Please sign in again.',
  ]) : super(statusCode: 401);
}

class CacheFailure extends Failure {
  const CacheFailure([super.message = 'Unable to access saved app data.']);
}

class ValidationFailure extends Failure {
  const ValidationFailure(super.message) : super(statusCode: 400);
}

class UnknownFailure extends Failure {
  const UnknownFailure([
    super.message = 'Something went wrong. Please try again.',
  ]);
}
