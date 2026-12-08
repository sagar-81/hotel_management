import 'package:equatable/equatable.dart';
import 'package:hotel_management/core/utils/result.dart';
import 'package:hotel_management/core/utils/usecase.dart';
import 'package:hotel_management/features/authentication/domain/repositories/auth_repository.dart';
import 'package:hotel_management/shared/enums/user_role.dart';

class ForgotPasswordParams extends Equatable {
  const ForgotPasswordParams({required this.email, required this.role});

  final String email;
  final UserRole role;

  @override
  List<Object?> get props => [email, role];
}

class ForgotPasswordUseCase implements UseCase<void, ForgotPasswordParams> {
  const ForgotPasswordUseCase(this._repository);

  final AuthRepository _repository;

  @override
  Future<Result<void>> call(ForgotPasswordParams params) {
    return _repository.requestPasswordReset(
      email: params.email,
      role: params.role,
    );
  }
}
