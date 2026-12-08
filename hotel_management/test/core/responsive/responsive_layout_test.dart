import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hotel_management/app/di/injection_container.dart';
import 'package:hotel_management/app/router/app_routes.dart';
import 'package:hotel_management/core/storage/secure_storage_service.dart';
import 'package:hotel_management/core/theme/app_theme.dart';
import 'package:hotel_management/features/authentication/domain/entities/auth_user.dart';
import 'package:hotel_management/features/customer/home/presentation/pages/customer_shell.dart';
import 'package:hotel_management/features/hotel_vendor/dashboard/presentation/pages/vendor_shell.dart';
import 'package:hotel_management/shared/enums/user_role.dart';

class _InMemorySecureStorage implements SecureStorageService {
  final Map<String, String> _store = {};

  @override
  Future<void> delete({required String key}) async => _store.remove(key);

  @override
  Future<void> deleteAll() async => _store.clear();

  @override
  Future<String?> read({required String key}) async => _store[key];

  @override
  Future<void> write({required String key, required String value}) async {
    _store[key] = value;
  }
}

void main() {
  const customerUser = AuthUser(
    id: 'c1',
    fullName: 'Alex Morgan',
    email: 'alex@example.com',
    role: UserRole.customer,
  );

  const vendorUser = AuthUser(
    id: 'v1',
    fullName: 'Hotel Manager',
    email: 'manager@grandazure.com',
    role: UserRole.hotelVendor,
    hotelId: 'h1',
    hotelName: 'Grand Azure Hotel & Dining',
  );

  setUp(() async {
    await initDependencies(secureStorageOverride: _InMemorySecureStorage());
  });

  tearDown(() {
    sl.reset();
  });

  Future<void> pumpAtSize(
    WidgetTester tester, {
    required Size size,
    required Widget child,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    await tester.pumpWidget(
      MaterialApp(theme: AppTheme.lightTheme, home: child),
    );
    await tester.pumpAndSettle();
  }

  group('Responsive navigation layouts', () {
    testWidgets(
      'uses NavigationBar on small mobile (320x640) without overflow',
      (tester) async {
        await pumpAtSize(
          tester,
          size: const Size(320, 640),
          child: CustomerShell(
            location: AppRoutes.customerHome,
            user: customerUser,
            onNavigate: (_) {},
            onLogout: () {},
          ),
        );

        expect(find.byType(NavigationBar), findsOneWidget);
        expect(find.byType(NavigationRail), findsNothing);
      },
    );

    testWidgets('uses NavigationRail on tablet (768x1024)', (tester) async {
      await pumpAtSize(
        tester,
        size: const Size(768, 1024),
        child: VendorShell(
          location: AppRoutes.vendorDashboard,
          user: vendorUser,
          onNavigate: (_) {},
          onLogout: () {},
        ),
      );

      expect(find.byType(NavigationRail), findsOneWidget);
      expect(find.byType(NavigationBar), findsNothing);
    });

    testWidgets('uses persistent sidebar on desktop (1280x800)', (
      tester,
    ) async {
      await pumpAtSize(
        tester,
        size: const Size(1280, 800),
        child: VendorShell(
          location: AppRoutes.vendorDashboard,
          user: vendorUser,
          onNavigate: (_) {},
          onLogout: () {},
        ),
      );

      expect(find.byType(NavigationBar), findsNothing);
      expect(find.byType(NavigationRail), findsNothing);
      expect(find.text('Hotel Vendor'), findsOneWidget);
      expect(find.text('Tables & QR'), findsOneWidget);
    });

    testWidgets('handles short resized desktop window (1100x520) cleanly', (
      tester,
    ) async {
      await pumpAtSize(
        tester,
        size: const Size(1100, 520),
        child: CustomerShell(
          location: AppRoutes.customerHome,
          user: customerUser,
          onNavigate: (_) {},
          onLogout: () {},
        ),
      );

      expect(find.text('Customer Portal'), findsOneWidget);
    });
  });
}
