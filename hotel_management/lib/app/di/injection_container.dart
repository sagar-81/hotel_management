import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:hotel_management/core/constants/app_constants.dart';
import 'package:hotel_management/core/constants/env_config.dart';
import 'package:hotel_management/core/network/api_client.dart';
import 'package:hotel_management/core/network/api_endpoints.dart';
import 'package:hotel_management/core/notifications/notification_alert_service.dart';
import 'package:hotel_management/core/security/auth_session_manager.dart';
import 'package:hotel_management/core/security/auth_storage_service.dart';
import 'package:hotel_management/core/storage/flutter_secure_storage_service.dart';
import 'package:hotel_management/core/storage/secure_storage_service.dart';
import 'package:hotel_management/core/utils/app_logger.dart';
import 'package:hotel_management/features/admin/data/datasources/admin_remote_datasource.dart';
import 'package:hotel_management/features/admin/presentation/bloc/admin_dashboard_cubit.dart';
import 'package:hotel_management/features/support/data/datasources/support_remote_datasource.dart';
import 'package:hotel_management/features/support/presentation/bloc/live_chat_cubit.dart';
import 'package:hotel_management/features/authentication/data/datasources/auth_remote_datasource.dart';
import 'package:hotel_management/features/authentication/data/models/auth_user_model.dart';
import 'package:hotel_management/features/authentication/data/repositories/auth_repository_impl.dart';
import 'package:hotel_management/features/authentication/domain/repositories/auth_repository.dart';
import 'package:hotel_management/features/authentication/domain/usecases/forgot_password_usecase.dart';
import 'package:hotel_management/features/authentication/domain/usecases/login_usecase.dart';
import 'package:hotel_management/features/authentication/domain/usecases/logout_usecase.dart';
import 'package:hotel_management/features/authentication/domain/usecases/register_customer_usecase.dart';
import 'package:hotel_management/features/authentication/domain/usecases/restore_session_usecase.dart';
import 'package:hotel_management/features/authentication/presentation/bloc/auth_bloc.dart';
import 'package:hotel_management/features/hotel_vendor/dashboard/presentation/bloc/vendor_dashboard_cubit.dart';
import 'package:hotel_management/features/hotel_vendor/notifications/presentation/bloc/vendor_notifications_cubit.dart';

/// Lightweight, dependency-free service locator for HotelFlow.
///
/// Keeps registration explicit, deterministic, and easy to reset in unit tests.
class ServiceLocator {
  ServiceLocator._();

  static final ServiceLocator instance = ServiceLocator._();

  final Map<Type, Object> _singletons = {};
  final Map<Type, Object Function()> _lazyFactories = {};
  final Map<Type, Object Function()> _factories = {};

  void registerSingleton<T extends Object>(T instance) {
    _singletons[T] = instance;
  }

  void registerLazySingleton<T extends Object>(T Function() factory) {
    _lazyFactories[T] = factory;
  }

  void registerFactory<T extends Object>(T Function() factory) {
    _factories[T] = factory;
  }

  T get<T extends Object>() {
    final singleton = _singletons[T];
    if (singleton != null) {
      return singleton as T;
    }

    final lazyFactory = _lazyFactories[T];
    if (lazyFactory != null) {
      final created = lazyFactory() as T;
      _singletons[T] = created;
      _lazyFactories.remove(T);
      return created;
    }

    final factory = _factories[T];
    if (factory != null) {
      return factory() as T;
    }

    throw StateError('Service of type $T is not registered in ServiceLocator.');
  }

  T call<T extends Object>() => get<T>();

  bool isRegistered<T extends Object>() {
    return _singletons.containsKey(T) ||
        _lazyFactories.containsKey(T) ||
        _factories.containsKey(T);
  }

  void reset() {
    _singletons.clear();
    _lazyFactories.clear();
    _factories.clear();
  }
}

final ServiceLocator sl = ServiceLocator.instance;

/// Initializes application dependencies in dependency order.
Future<void> initDependencies({
  EnvConfig? envConfig,
  SecureStorageService? secureStorageOverride,
}) async {
  final config = envConfig ?? EnvConfig.fromEnvironment();
  final logger = AppLogger(enabled: config.enableLogging);

  sl
    ..reset()
    ..registerSingleton<EnvConfig>(config)
    ..registerSingleton<AppLogger>(logger)
    ..registerSingleton<AuthSessionManager>(AuthSessionManager())
    ..registerLazySingleton<SecureStorageService>(
      () =>
          secureStorageOverride ??
          FlutterSecureStorageService(logger: sl<AppLogger>()),
    )
    ..registerLazySingleton<AuthStorageService>(
      () => AuthStorageService(sl<SecureStorageService>()),
    )
    ..registerLazySingleton<ApiClient>(
      () => ApiClient(
        envConfig: sl<EnvConfig>(),
        authStorage: sl<AuthStorageService>(),
        sessionManager: sl<AuthSessionManager>(),
        logger: sl<AppLogger>(),
        onRefreshToken: (refreshToken) async {
          final cfg = sl<EnvConfig>();
          final storage = sl<AuthStorageService>();
          final dio = Dio(
            BaseOptions(
              baseUrl: cfg.apiBaseUrl,
              connectTimeout: AppConstants.connectTimeout,
              receiveTimeout: AppConstants.receiveTimeout,
              sendTimeout: kIsWeb ? null : AppConstants.sendTimeout,
              headers: const {
                'Content-Type': 'application/json',
                'Accept': 'application/json',
              },
            ),
          );
          final response = await dio.post<Map<String, dynamic>>(
            ApiEndpoints.refreshToken,
            data: {'refreshToken': refreshToken},
          );
          final data = response.data?['data'] as Map<String, dynamic>?;
          if (data == null) return null;
          final tokens = data['tokens'] as Map<String, dynamic>? ?? const {};
          final newAccess = (tokens['accessToken'] as String?) ?? '';
          final newRefresh =
              (tokens['refreshToken'] as String?) ?? refreshToken;
          if (newAccess.isEmpty) return null;
          final rawUser = data['user'] as Map<String, dynamic>?;
          final user = rawUser != null
              ? AuthUserModel.fromJson(rawUser)
              : await storage.getUserSession();
          if (user != null) {
            await storage.saveSession(
              accessToken: newAccess,
              refreshToken: newRefresh,
              user: user,
            );
          }
          return newAccess;
        },
      ),
    )
    ..registerLazySingleton<AuthRemoteDataSource>(
      () => ApiAuthRemoteDataSource(
        sl<ApiClient>(),
        sl<AuthStorageService>(),
      ),
    )
    ..registerLazySingleton<AuthRepository>(
      () => AuthRepositoryImpl(
        remoteDataSource: sl<AuthRemoteDataSource>(),
        storageService: sl<AuthStorageService>(),
      ),
    )
    ..registerLazySingleton<RestoreSessionUseCase>(
      () => RestoreSessionUseCase(sl<AuthRepository>()),
    )
    ..registerLazySingleton<LoginUseCase>(
      () => LoginUseCase(sl<AuthRepository>()),
    )
    ..registerLazySingleton<RegisterCustomerUseCase>(
      () => RegisterCustomerUseCase(sl<AuthRepository>()),
    )
    ..registerLazySingleton<ForgotPasswordUseCase>(
      () => ForgotPasswordUseCase(sl<AuthRepository>()),
    )
    ..registerLazySingleton<LogoutUseCase>(
      () => LogoutUseCase(sl<AuthRepository>()),
    )
    ..registerFactory<AuthBloc>(
      () => AuthBloc(
        restoreSessionUseCase: sl<RestoreSessionUseCase>(),
        loginUseCase: sl<LoginUseCase>(),
        registerCustomerUseCase: sl<RegisterCustomerUseCase>(),
        forgotPasswordUseCase: sl<ForgotPasswordUseCase>(),
        logoutUseCase: sl<LogoutUseCase>(),
        sessionManager: sl<AuthSessionManager>(),
      ),
    )
    ..registerFactory<VendorDashboardCubit>(VendorDashboardCubit.new)
    ..registerLazySingleton<AdminRemoteDataSource>(
      () => AdminRemoteDataSource(sl<ApiClient>()),
    )
    ..registerFactory<AdminDashboardCubit>(
      () => AdminDashboardCubit(sl<AdminRemoteDataSource>()),
    )
    ..registerLazySingleton<SupportRemoteDataSource>(
      () => SupportRemoteDataSource(sl<ApiClient>()),
    )
    ..registerLazySingleton<NotificationAlertService>(
      NotificationAlertService.new,
    )
    ..registerFactory<VendorNotificationsCubit>(
      () => VendorNotificationsCubit(
        sl<ApiClient>(),
        sl<NotificationAlertService>(),
      ),
    )
    ..registerFactory<LiveChatCubit>(
      () => LiveChatCubit(sl<SupportRemoteDataSource>()),
    );
}
