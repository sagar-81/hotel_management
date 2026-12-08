import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:hotel_management/core/security/auth_session_manager.dart';
import 'package:hotel_management/core/utils/usecase.dart';
import 'package:hotel_management/features/authentication/domain/usecases/forgot_password_usecase.dart';
import 'package:hotel_management/features/authentication/domain/usecases/login_usecase.dart';
import 'package:hotel_management/features/authentication/domain/usecases/logout_usecase.dart';
import 'package:hotel_management/features/authentication/domain/usecases/register_customer_usecase.dart';
import 'package:hotel_management/features/authentication/domain/usecases/restore_session_usecase.dart';
import 'package:hotel_management/features/authentication/presentation/bloc/auth_event.dart';
import 'package:hotel_management/features/authentication/presentation/bloc/auth_state.dart';

class AuthBloc extends Bloc<AuthEvent, AuthState> {
  AuthBloc({
    required RestoreSessionUseCase restoreSessionUseCase,
    required LoginUseCase loginUseCase,
    required RegisterCustomerUseCase registerCustomerUseCase,
    required ForgotPasswordUseCase forgotPasswordUseCase,
    required LogoutUseCase logoutUseCase,
    required AuthSessionManager sessionManager,
  }) : _restoreSessionUseCase = restoreSessionUseCase,
       _loginUseCase = loginUseCase,
       _registerCustomerUseCase = registerCustomerUseCase,
       _forgotPasswordUseCase = forgotPasswordUseCase,
       _logoutUseCase = logoutUseCase,
       super(const AuthInitial()) {
    on<AuthCheckRequested>(_onCheckRequested);
    on<AuthLoginRequested>(_onLoginRequested);
    on<AuthCustomerRegisterRequested>(_onCustomerRegisterRequested);
    on<AuthPasswordResetRequested>(_onPasswordResetRequested);
    on<AuthLogoutRequested>(_onLogoutRequested);
    on<AuthSessionExpired>(_onSessionExpired);

    _unauthorizedSub = sessionManager.onUnauthorized.listen((_) {
      add(const AuthSessionExpired());
    });
  }

  final RestoreSessionUseCase _restoreSessionUseCase;
  final LoginUseCase _loginUseCase;
  final RegisterCustomerUseCase _registerCustomerUseCase;
  final ForgotPasswordUseCase _forgotPasswordUseCase;
  final LogoutUseCase _logoutUseCase;
  StreamSubscription<void>? _unauthorizedSub;

  Future<void> _onCheckRequested(
    AuthCheckRequested event,
    Emitter<AuthState> emit,
  ) async {
    emit(const AuthLoading());
    final result = await _restoreSessionUseCase(const NoParams());
    result.fold(
      onFailure: (failure) =>
          emit(AuthUnauthenticated(message: failure.message)),
      onSuccess: (user) {
        if (user == null) {
          emit(const AuthUnauthenticated());
        } else {
          emit(AuthAuthenticated(user));
        }
      },
    );
  }

  Future<void> _onLoginRequested(
    AuthLoginRequested event,
    Emitter<AuthState> emit,
  ) async {
    emit(const AuthLoading());
    final result = await _loginUseCase(
      LoginParams(
        email: event.email,
        password: event.password,
        role: event.role,
      ),
    );
    result.fold(
      onFailure: (failure) => emit(AuthError(failure.message)),
      onSuccess: (session) => emit(AuthAuthenticated(session.user)),
    );
  }

  Future<void> _onCustomerRegisterRequested(
    AuthCustomerRegisterRequested event,
    Emitter<AuthState> emit,
  ) async {
    emit(const AuthLoading());
    final result = await _registerCustomerUseCase(
      RegisterCustomerParams(
        fullName: event.fullName,
        email: event.email,
        password: event.password,
      ),
    );
    result.fold(
      onFailure: (failure) => emit(AuthError(failure.message)),
      onSuccess: (session) => emit(AuthAuthenticated(session.user)),
    );
  }

  Future<void> _onPasswordResetRequested(
    AuthPasswordResetRequested event,
    Emitter<AuthState> emit,
  ) async {
    emit(const AuthLoading());
    final result = await _forgotPasswordUseCase(
      ForgotPasswordParams(email: event.email, role: event.role),
    );
    result.fold(
      onFailure: (failure) => emit(AuthError(failure.message)),
      onSuccess: (_) => emit(AuthPasswordResetSent(event.email)),
    );
  }

  Future<void> _onLogoutRequested(
    AuthLogoutRequested event,
    Emitter<AuthState> emit,
  ) async {
    emit(const AuthLoading());
    await _logoutUseCase(const NoParams());
    emit(const AuthUnauthenticated());
  }

  Future<void> _onSessionExpired(
    AuthSessionExpired event,
    Emitter<AuthState> emit,
  ) async {
    await _logoutUseCase(const NoParams());
    emit(
      const AuthUnauthenticated(
        message: 'Your session expired. Please sign in again.',
      ),
    );
  }

  @override
  Future<void> close() async {
    await _unauthorizedSub?.cancel();
    return super.close();
  }
}
