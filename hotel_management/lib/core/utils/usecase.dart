import 'package:equatable/equatable.dart';
import 'package:hotel_management/core/utils/result.dart';

/// Base contract for all domain use cases.
abstract interface class UseCase<T, Params> {
  Future<Result<T>> call(Params params);
}

/// Marker parameter class for use cases that take no arguments.
class NoParams extends Equatable {
  const NoParams();

  @override
  List<Object?> get props => const [];
}
