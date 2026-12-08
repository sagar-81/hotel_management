import 'package:hotel_management/core/utils/result.dart';
import 'package:hotel_management/core/utils/usecase.dart';
import 'package:hotel_management/features/authentication/domain/entities/auth_user.dart';
import 'package:hotel_management/features/authentication/domain/repositories/auth_repository.dart';

class RestoreSessionUseCase implements UseCase<AuthUser?, NoParams> {
  const RestoreSessionUseCase(this._repository);

  final AuthRepository _repository;

  @override
  Future<Result<AuthUser?>> call(NoParams params) {
    return _repository.restoreSession();
  }
}
