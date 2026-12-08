import 'package:hotel_management/core/utils/result.dart';
import 'package:hotel_management/core/utils/usecase.dart';
import 'package:hotel_management/features/authentication/domain/repositories/auth_repository.dart';

class LogoutUseCase implements UseCase<void, NoParams> {
  const LogoutUseCase(this._repository);

  final AuthRepository _repository;

  @override
  Future<Result<void>> call(NoParams params) {
    return _repository.logout();
  }
}
