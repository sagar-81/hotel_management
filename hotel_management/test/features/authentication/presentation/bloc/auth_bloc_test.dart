import 'package:flutter_test/flutter_test.dart';
import 'package:hotel_management/core/security/auth_session_manager.dart';
import 'package:hotel_management/core/security/auth_storage_service.dart';
import 'package:hotel_management/core/storage/secure_storage_service.dart';
import 'package:hotel_management/features/authentication/data/datasources/auth_remote_datasource.dart';
import 'package:hotel_management/features/authentication/data/repositories/auth_repository_impl.dart';
import 'package:hotel_management/features/authentication/domain/usecases/forgot_password_usecase.dart';
import 'package:hotel_management/features/authentication/domain/usecases/login_usecase.dart';
import 'package:hotel_management/features/authentication/domain/usecases/logout_usecase.dart';
import 'package:hotel_management/features/authentication/domain/usecases/register_customer_usecase.dart';
import 'package:hotel_management/features/authentication/domain/usecases/restore_session_usecase.dart';
import 'package:hotel_management/features/authentication/presentation/bloc/auth_bloc.dart';
import 'package:hotel_management/features/authentication/presentation/bloc/auth_event.dart';
import 'package:hotel_management/features/authentication/presentation/bloc/auth_state.dart';
import 'package:hotel_management/shared/enums/user_role.dart';

class _InMemorySecureStorage implements SecureStorageService {
  final Map<String, String> _data = {};

  @override
  Future<void> delete({required String key}) async => _data.remove(key);

  @override
  Future<void> deleteAll() async => _data.clear();

  @override
  Future<String?> read({required String key}) async => _data[key];

  @override
  Future<void> write({required String key, required String value}) async {
    _data[key] = value;
  }
}

void main() {
  late AuthStorageService authStorage;
  late AuthSessionManager sessionManager;
  late AuthBloc authBloc;

  setUp(() {
    authStorage = AuthStorageService(_InMemorySecureStorage());
    sessionManager = AuthSessionManager();
    final repository = AuthRepositoryImpl(
      remoteDataSource: const MockAuthRemoteDataSource(),
      storageService: authStorage,
    );
    authBloc = AuthBloc(
      restoreSessionUseCase: RestoreSessionUseCase(repository),
      loginUseCase: LoginUseCase(repository),
      registerCustomerUseCase: RegisterCustomerUseCase(repository),
      forgotPasswordUseCase: ForgotPasswordUseCase(repository),
      logoutUseCase: LogoutUseCase(repository),
      sessionManager: sessionManager,
    );
  });

  tearDown(() async {
    await authBloc.close();
    await sessionManager.dispose();
  });

  test('emits AuthLoading then AuthAuthenticated on customer login', () async {
    final expectation = expectLater(
      authBloc.stream,
      emitsInOrder([
        isA<AuthLoading>(),
        isA<AuthAuthenticated>().having(
          (s) => s.user.role,
          'role',
          UserRole.customer,
        ),
      ]),
    );

    authBloc.add(
      const AuthLoginRequested(
        email: 'alex@example.com',
        password: 'password123',
        role: UserRole.customer,
      ),
    );

    await expectation;
    expect(await authStorage.getAccessToken(), isNotNull);
  });

  test('clears stored tokens when session expires (401)', () async {
    authBloc.add(
      const AuthLoginRequested(
        email: 'vendor@hotel.com',
        password: 'password123',
        role: UserRole.hotelVendor,
      ),
    );
    await expectLater(authBloc.stream, emitsThrough(isA<AuthAuthenticated>()));

    sessionManager.notifyUnauthorized();
    await expectLater(
      authBloc.stream,
      emitsThrough(isA<AuthUnauthenticated>()),
    );

    expect(await authStorage.getAccessToken(), isNull);
  });
}
