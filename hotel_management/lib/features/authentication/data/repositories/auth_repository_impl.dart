import 'package:hotel_management/core/errors/exceptions.dart';
import 'package:hotel_management/core/errors/failures.dart';
import 'package:hotel_management/core/security/auth_storage_service.dart';
import 'package:hotel_management/core/utils/result.dart';
import 'package:hotel_management/features/authentication/data/datasources/auth_remote_datasource.dart';
import 'package:hotel_management/features/authentication/domain/entities/auth_session.dart';
import 'package:hotel_management/features/authentication/domain/entities/auth_user.dart';
import 'package:hotel_management/features/authentication/domain/repositories/auth_repository.dart';
import 'package:hotel_management/shared/enums/user_role.dart';

class AuthRepositoryImpl implements AuthRepository {
  const AuthRepositoryImpl({
    required AuthRemoteDataSource remoteDataSource,
    required AuthStorageService storageService,
  }) : _remoteDataSource = remoteDataSource,
       _storageService = storageService;

  final AuthRemoteDataSource _remoteDataSource;
  final AuthStorageService _storageService;

  @override
  Future<Result<AuthUser?>> restoreSession() async {
    try {
      final token = await _storageService.getAccessToken();
      if (token == null || token.isEmpty) {
        return const Success(null);
      }
      final user = await _storageService.getUserSession();
      if (user == null) {
        await _storageService.clearAuthData();
        return const Success(null);
      }
      return Success(user);
    } on CacheException catch (e) {
      return ErrorResult(CacheFailure(e.message));
    } catch (_) {
      return const ErrorResult(UnknownFailure());
    }
  }

  @override
  Future<Result<AuthSession>> login({
    required String email,
    required String password,
    required UserRole role,
  }) async {
    try {
      final response = await _remoteDataSource.login(
        email: email,
        password: password,
        role: role,
      );
      await _storageService.saveSession(
        accessToken: response.accessToken,
        refreshToken: response.refreshToken,
        user: response.user,
      );
      return Success(
        AuthSession(
          user: response.user,
          accessToken: response.accessToken,
          refreshToken: response.refreshToken,
        ),
      );
    } on AppException catch (e) {
      return ErrorResult(_mapException(e));
    } catch (_) {
      return const ErrorResult(UnknownFailure());
    }
  }

  @override
  Future<Result<AuthSession>> registerCustomer({
    required String fullName,
    required String email,
    required String password,
  }) async {
    try {
      final response = await _remoteDataSource.registerCustomer(
        fullName: fullName,
        email: email,
        password: password,
      );
      await _storageService.saveSession(
        accessToken: response.accessToken,
        refreshToken: response.refreshToken,
        user: response.user,
      );
      return Success(
        AuthSession(
          user: response.user,
          accessToken: response.accessToken,
          refreshToken: response.refreshToken,
        ),
      );
    } on AppException catch (e) {
      return ErrorResult(_mapException(e));
    } catch (_) {
      return const ErrorResult(UnknownFailure());
    }
  }

  @override
  Future<Result<void>> requestPasswordReset({
    required String email,
    required UserRole role,
  }) async {
    try {
      await _remoteDataSource.requestPasswordReset(email: email, role: role);
      return const Success(null);
    } on AppException catch (e) {
      return ErrorResult(_mapException(e));
    } catch (_) {
      return const ErrorResult(UnknownFailure());
    }
  }

  @override
  Future<Result<void>> logout() async {
    try {
      await _remoteDataSource.logout();
      await _storageService.clearAuthData();
      return const Success(null);
    } on AppException catch (e) {
      await _storageService.clearAuthData();
      return ErrorResult(_mapException(e));
    } catch (_) {
      await _storageService.clearAuthData();
      return const ErrorResult(UnknownFailure());
    }
  }

  Failure _mapException(AppException exception) {
    return switch (exception) {
      ValidationException(:final message) => ValidationFailure(message),
      UnauthorizedException(:final message) => UnauthorizedFailure(message),
      NetworkException(:final message) => NetworkFailure(message),
      CacheException(:final message) => CacheFailure(message),
      ServerException(:final message, :final statusCode) => ServerFailure(
        message,
        statusCode: statusCode,
      ),
      _ => UnknownFailure(exception.message),
    };
  }
}
