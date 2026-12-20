import 'package:hotel_management/core/constants/app_constants.dart';
import 'package:hotel_management/core/errors/exceptions.dart';
import 'package:hotel_management/core/network/api_client.dart';
import 'package:hotel_management/core/network/api_endpoints.dart';
import 'package:hotel_management/core/security/auth_storage_service.dart';
import 'package:hotel_management/features/authentication/data/models/auth_user_model.dart';
import 'package:hotel_management/shared/enums/user_role.dart';

/// Response payload returned by remote authentication endpoints.
class AuthResponseModel {
  const AuthResponseModel({
    required this.user,
    required this.accessToken,
    required this.refreshToken,
  });

  final AuthUserModel user;
  final String accessToken;
  final String refreshToken;
}

/// Remote data source contract for authentication.
///
/// Replace [MockAuthRemoteDataSource] with a Dio-backed implementation once
/// the Node.js + PostgreSQL backend endpoints are available.
abstract interface class AuthRemoteDataSource {
  Future<AuthResponseModel> login({
    required String email,
    required String password,
    required UserRole role,
  });

  Future<AuthResponseModel> registerCustomer({
    required String fullName,
    required String email,
    required String password,
  });

  Future<void> requestPasswordReset({
    required String email,
    required UserRole role,
  });

  Future<void> logout();
}

/// Real Dio-backed authentication data source connected to the Node.js + MySQL API.
class ApiAuthRemoteDataSource implements AuthRemoteDataSource {
  const ApiAuthRemoteDataSource(this._apiClient, this._storageService);

  final ApiClient _apiClient;
  final AuthStorageService _storageService;

  @override
  Future<AuthResponseModel> login({
    required String email,
    required String password,
    required UserRole role,
  }) async {
    final endpoint = switch (role) {
      UserRole.superAdmin => ApiEndpoints.adminLogin,
      UserRole.hotelVendor ||
      UserRole.waiter ||
      UserRole.kitchenStaff => ApiEndpoints.vendorLogin,
      UserRole.customer => ApiEndpoints.login,
    };

    final cleanId = email.trim();
    final response = await _apiClient.post<Map<String, dynamic>>(
      endpoint,
      data: {
        'email': cleanId,
        'identifier': cleanId,
        'password': password,
      },
    );
    final data = response.data?['data'] as Map<String, dynamic>? ?? {};
    final userJson = data['user'] as Map<String, dynamic>? ?? {};
    final tokens = data['tokens'] as Map<String, dynamic>? ?? {};
    final accessToken =
        (tokens['accessToken'] as String?) ??
        (data['accessToken'] as String?) ??
        '';
    final refreshToken =
        (tokens['refreshToken'] as String?) ??
        (data['refreshToken'] as String?) ??
        '';

    if (accessToken.isEmpty || userJson.isEmpty) {
      throw ServerException(
        'Invalid authentication response from server.',
      );
    }

    return AuthResponseModel(
      user: AuthUserModel.fromJson(userJson),
      accessToken: accessToken,
      refreshToken: refreshToken,
    );
  }

  @override
  Future<AuthResponseModel> registerCustomer({
    required String fullName,
    required String email,
    required String password,
  }) async {
    final response = await _apiClient.post<Map<String, dynamic>>(
      ApiEndpoints.registerCustomer,
      data: {
        'fullName': fullName.trim(),
        'email': email.trim(),
        'password': password,
      },
    );
    final data = response.data?['data'] as Map<String, dynamic>? ?? {};
    final userJson = data['user'] as Map<String, dynamic>? ?? {};
    final tokens = data['tokens'] as Map<String, dynamic>? ?? {};
    final accessToken = (tokens['accessToken'] as String?) ?? '';
    final refreshToken = (tokens['refreshToken'] as String?) ?? '';

    return AuthResponseModel(
      user: AuthUserModel.fromJson(userJson),
      accessToken: accessToken,
      refreshToken: refreshToken,
    );
  }

  @override
  Future<void> requestPasswordReset({
    required String email,
    required UserRole role,
  }) async {
    await _apiClient.post<Map<String, dynamic>>(
      ApiEndpoints.forgotPassword,
      data: {'email': email.trim(), 'role': role.value},
    );
  }

  @override
  Future<void> logout() async {
    try {
      final refreshToken = await _storageService.getRefreshToken();
      if (refreshToken != null && refreshToken.isNotEmpty) {
        await _apiClient.post<Map<String, dynamic>>(
          ApiEndpoints.logout,
          data: {'refreshToken': refreshToken},
        );
      }
    } catch (_) {}
  }
}

/// Mock-only data source for local UI/UX development prior to backend integration.
///
/// IMPORTANT: This is NOT real authentication and must never be shipped as
/// production authentication.
class MockAuthRemoteDataSource implements AuthRemoteDataSource {
  const MockAuthRemoteDataSource();

  @override
  Future<AuthResponseModel> login({
    required String email,
    required String password,
    required UserRole role,
  }) async {
    await Future<void>.delayed(const Duration(milliseconds: 250));

    final normalizedEmail = email.trim().toLowerCase();
    if (normalizedEmail.isEmpty || !normalizedEmail.contains('@')) {
      throw const ValidationException('Please enter a valid email address.');
    }
    if (password.length < 6) {
      throw const ValidationException(
        'Password must be at least 6 characters long.',
      );
    }

    final isVendor = role == UserRole.hotelVendor;
    final isAdmin = role == UserRole.superAdmin;
    final user = AuthUserModel(
      id: isAdmin
          ? 'admin_demo_01'
          : isVendor
          ? 'vendor_demo_01'
          : 'customer_demo_01',
      fullName: isAdmin
          ? '${AppConstants.appName} Super Admin'
          : isVendor
          ? 'Grand Azure Hotel Manager'
          : 'Alex Morgan',
      email: normalizedEmail,
      role: role,
      hotelId: isVendor ? 'hotel_azure_01' : null,
      hotelName: isVendor ? 'Grand Azure Hotel & Dining' : null,
    );

    return AuthResponseModel(
      user: user,
      accessToken: 'mock_access_${role.value}_token',
      refreshToken: 'mock_refresh_${role.value}_token',
    );
  }

  @override
  Future<AuthResponseModel> registerCustomer({
    required String fullName,
    required String email,
    required String password,
  }) async {
    await Future<void>.delayed(const Duration(milliseconds: 250));

    if (fullName.trim().length < 2) {
      throw const ValidationException('Please enter your full name.');
    }
    if (!email.contains('@')) {
      throw const ValidationException('Please enter a valid email address.');
    }
    if (password.length < 6) {
      throw const ValidationException(
        'Password must be at least 6 characters long.',
      );
    }

    final user = AuthUserModel(
      id: 'customer_${email.hashCode.abs()}',
      fullName: fullName.trim(),
      email: email.trim().toLowerCase(),
      role: UserRole.customer,
    );

    return AuthResponseModel(
      user: user,
      accessToken: 'mock_access_customer_token',
      refreshToken: 'mock_refresh_customer_token',
    );
  }

  @override
  Future<void> requestPasswordReset({
    required String email,
    required UserRole role,
  }) async {
    await Future<void>.delayed(const Duration(milliseconds: 200));

    if (!email.contains('@')) {
      throw const ValidationException('Please enter a valid email address.');
    }
  }

  @override
  Future<void> logout() async {
    await Future<void>.delayed(const Duration(milliseconds: 100));
  }
}
