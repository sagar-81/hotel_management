import 'package:hotel_management/core/errors/exceptions.dart';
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
          ? 'HotelFlow Super Admin'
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
