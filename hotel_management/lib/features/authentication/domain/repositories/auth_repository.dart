import 'package:hotel_management/core/utils/result.dart';
import 'package:hotel_management/features/authentication/domain/entities/auth_session.dart';
import 'package:hotel_management/features/authentication/domain/entities/auth_user.dart';
import 'package:hotel_management/shared/enums/user_role.dart';

/// Authentication repository contract decoupled from data-source details.
abstract interface class AuthRepository {
  Future<Result<AuthUser?>> restoreSession();

  Future<Result<AuthSession>> login({
    required String email,
    required String password,
    required UserRole role,
  });

  Future<Result<AuthSession>> registerCustomer({
    required String fullName,
    required String email,
    required String password,
  });

  Future<Result<void>> requestPasswordReset({
    required String email,
    required UserRole role,
  });

  Future<Result<void>> logout();
}
