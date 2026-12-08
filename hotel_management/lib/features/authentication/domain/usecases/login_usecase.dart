import 'package:equatable/equatable.dart';
import 'package:hotel_management/core/utils/result.dart';
import 'package:hotel_management/core/utils/usecase.dart';
import 'package:hotel_management/features/authentication/domain/entities/auth_session.dart';
import 'package:hotel_management/features/authentication/domain/repositories/auth_repository.dart';
import 'package:hotel_management/shared/enums/user_role.dart';

class LoginParams extends Equatable {
  const LoginParams({
    required this.email,
    required this.password,
    required this.role,
  });

  final String email;
  final String password;
  final UserRole role;

  @override
  List<Object?> get props => [email, password, role];
}

class LoginUseCase implements UseCase<AuthSession, LoginParams> {
  const LoginUseCase(this._repository);

  final AuthRepository _repository;

  @override
  Future<Result<AuthSession>> call(LoginParams params) {
    return _repository.login(
      email: params.email,
      password: params.password,
      role: params.role,
    );
  }
}
