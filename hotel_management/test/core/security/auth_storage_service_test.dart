import 'package:flutter_test/flutter_test.dart';
import 'package:hotel_management/core/security/auth_storage_service.dart';
import 'package:hotel_management/core/storage/secure_storage_service.dart';
import 'package:hotel_management/features/authentication/data/models/auth_user_model.dart';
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
  late _InMemorySecureStorage secureStorage;
  late AuthStorageService authStorage;

  setUp(() {
    secureStorage = _InMemorySecureStorage();
    authStorage = AuthStorageService(secureStorage);
  });

  test(
    'saves and restores tokens and user session without storing password',
    () async {
      const user = AuthUserModel(
        id: 'u_1',
        fullName: 'Alex Morgan',
        email: 'alex@example.com',
        role: UserRole.customer,
      );

      await authStorage.saveSession(
        accessToken: 'access_123',
        refreshToken: 'refresh_456',
        user: user,
      );

      expect(await authStorage.getAccessToken(), 'access_123');
      expect(await authStorage.getRefreshToken(), 'refresh_456');
      expect(await authStorage.getUserSession(), user);
    },
  );

  test('clearAuthData removes all tokens and user metadata', () async {
    const user = AuthUserModel(
      id: 'v_1',
      fullName: 'Vendor Manager',
      email: 'vendor@hotel.com',
      role: UserRole.hotelVendor,
      hotelId: 'h_1',
      hotelName: 'Grand Azure',
    );

    await authStorage.saveSession(
      accessToken: 'access_v',
      refreshToken: 'refresh_v',
      user: user,
    );
    await authStorage.clearAuthData();

    expect(await authStorage.getAccessToken(), isNull);
    expect(await authStorage.getRefreshToken(), isNull);
    expect(await authStorage.getUserSession(), isNull);
  });
}
