import 'package:equatable/equatable.dart';
import 'package:hotel_management/core/utils/result.dart';
import 'package:hotel_management/core/utils/usecase.dart';
import 'package:hotel_management/features/authentication/domain/entities/auth_session.dart';
import 'package:hotel_management/features/authentication/domain/repositories/auth_repository.dart';

class RegisterCustomerParams extends Equatable {
  const RegisterCustomerParams({
    required this.fullName,
    required this.email,
    required this.password,
  });

  final String fullName;
  final String email;
  final String password;

  @override
  List<Object?> get props => [fullName, email, password];
}

class RegisterCustomerUseCase
    implements UseCase<AuthSession, RegisterCustomerParams> {
  const RegisterCustomerUseCase(this._repository);

  final AuthRepository _repository;

  @override
  Future<Result<AuthSession>> call(RegisterCustomerParams params) {
    return _repository.registerCustomer(
      fullName: params.fullName,
      email: params.email,
      password: params.password,
    );
  }
}
