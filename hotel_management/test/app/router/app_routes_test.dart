import 'package:flutter_test/flutter_test.dart';
import 'package:hotel_management/app/router/app_routes.dart';
import 'package:hotel_management/features/authentication/domain/entities/auth_user.dart';
import 'package:hotel_management/features/authentication/presentation/bloc/auth_state.dart';
import 'package:hotel_management/shared/enums/user_role.dart';

void main() {
  const customerUser = AuthUser(
    id: 'c1',
    fullName: 'Alex',
    email: 'alex@example.com',
    role: UserRole.customer,
  );

  const vendorUser = AuthUser(
    id: 'v1',
    fullName: 'Manager',
    email: 'manager@hotel.com',
    role: UserRole.hotelVendor,
    hotelId: 'h1',
  );

  group('AppRouteGuard', () {
    test('redirects unauthenticated user from protected routes to login', () {
      expect(
        AppRouteGuard.resolveRedirect(
          location: AppRoutes.customerHome,
          authState: const AuthUnauthenticated(),
        ),
        AppRoutes.login,
      );
      expect(
        AppRouteGuard.resolveRedirect(
          location: AppRoutes.vendorDashboard,
          authState: const AuthUnauthenticated(),
        ),
        AppRoutes.login,
      );
    });

    test('allows unauthenticated access to QR deep links', () {
      expect(
        AppRouteGuard.resolveRedirect(
          location: '/qr/hotel-1/table-4',
          authState: const AuthUnauthenticated(),
        ),
        isNull,
      );
    });

    test('prevents customer from accessing vendor routes', () {
      expect(
        AppRouteGuard.resolveRedirect(
          location: AppRoutes.vendorDashboard,
          authState: const AuthAuthenticated(customerUser),
        ),
        AppRoutes.customerHome,
      );
    });

    test('prevents vendor from accessing customer routes', () {
      expect(
        AppRouteGuard.resolveRedirect(
          location: AppRoutes.customerCart,
          authState: const AuthAuthenticated(vendorUser),
        ),
        AppRoutes.vendorDashboard,
      );
    });
  });

  group('QrDeepLinkData.tryParse', () {
    test('parses path-based QR URLs', () {
      final parsed = QrDeepLinkData.tryParse(
        Uri.parse('https://hotelflow.app/qr/hotel_01/table_12'),
      );
      expect(
        parsed,
        const QrDeepLinkData(hotelId: 'hotel_01', tableId: 'table_12'),
      );
    });

    test('parses query-based QR URLs', () {
      final parsed = QrDeepLinkData.tryParse(
        Uri.parse('/qr?hotelId=hotel_02&tableId=table_05'),
      );
      expect(
        parsed,
        const QrDeepLinkData(hotelId: 'hotel_02', tableId: 'table_05'),
      );
    });
  });
}
