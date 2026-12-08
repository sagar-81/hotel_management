import 'dart:convert';
import 'package:hotel_management/core/constants/app_constants.dart';
import 'package:hotel_management/core/storage/secure_storage_service.dart';
import 'package:hotel_management/features/authentication/data/models/auth_user_model.dart';

/// Manages authentication tokens and non-sensitive user session metadata.
///
/// Never stores passwords or raw credentials.
class AuthStorageService {
  const AuthStorageService(this._secureStorage);

  final SecureStorageService _secureStorage;

  Future<void> saveSession({
    required String accessToken,
    required String refreshToken,
    required AuthUserModel user,
  }) async {
    await Future.wait([
      _secureStorage.write(
        key: AppConstants.accessTokenKey,
        value: accessToken,
      ),
      _secureStorage.write(
        key: AppConstants.refreshTokenKey,
        value: refreshToken,
      ),
      _secureStorage.write(
        key: AppConstants.userSessionKey,
        value: jsonEncode(user.toJson()),
      ),
    ]);
  }

  Future<String?> getAccessToken() {
    return _secureStorage.read(key: AppConstants.accessTokenKey);
  }

  Future<String?> getRefreshToken() {
    return _secureStorage.read(key: AppConstants.refreshTokenKey);
  }

  Future<AuthUserModel?> getUserSession() async {
    final raw = await _secureStorage.read(key: AppConstants.userSessionKey);
    if (raw == null || raw.isEmpty) return null;

    try {
      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      return AuthUserModel.fromJson(decoded);
    } on FormatException {
      await clearAuthData();
      return null;
    }
  }

  Future<void> clearAuthData() async {
    await Future.wait([
      _secureStorage.delete(key: AppConstants.accessTokenKey),
      _secureStorage.delete(key: AppConstants.refreshTokenKey),
      _secureStorage.delete(key: AppConstants.userSessionKey),
    ]);
  }
}
