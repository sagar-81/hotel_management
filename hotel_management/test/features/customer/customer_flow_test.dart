import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hotel_management/app/app.dart';
import 'package:hotel_management/app/di/injection_container.dart';
import 'package:hotel_management/core/storage/secure_storage_service.dart';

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
  setUp(() async {
    await initDependencies(secureStorageOverride: _InMemorySecureStorage());
  });

  tearDown(() {
    sl.reset();
  });

  testWidgets('Customer can sign in and navigate across customer tabs', (
    tester,
  ) async {
    await tester.pumpWidget(const HotelFlowApp());
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byType(TextFormField).at(0),
      'alex@example.com',
    );
    await tester.enterText(find.byType(TextFormField).at(1), 'password123');

    final signInBtn = find.text('Sign In as Customer');
    await tester.ensureVisible(signInBtn);
    await tester.tap(signInBtn);
    await tester.pumpAndSettle(const Duration(milliseconds: 400));

    expect(find.text('Welcome back, Alex Morgan'), findsOneWidget);

    await tester.tap(find.text('Menu'));
    await tester.pumpAndSettle();
    expect(find.text('Hotel Menu Catalog'), findsOneWidget);

    await tester.tap(find.text('Cart'));
    await tester.pumpAndSettle();
    expect(find.text('Your cart is empty'), findsOneWidget);

    await tester.tap(find.text('Orders'));
    await tester.pumpAndSettle();
    expect(find.text('No active orders yet'), findsOneWidget);

    await tester.tap(find.text('Profile'));
    await tester.pumpAndSettle();
    expect(find.text('alex@example.com'), findsOneWidget);
  });

  testWidgets('Can navigate to Customer Register and Forgot Password', (
    tester,
  ) async {
    await tester.pumpWidget(const HotelFlowApp());
    await tester.pumpAndSettle();

    final createAccountBtn = find.text('Create account');
    await tester.ensureVisible(createAccountBtn);
    await tester.tap(createAccountBtn);
    await tester.pumpAndSettle();
    expect(find.text('Create Customer Account'), findsOneWidget);

    final signInLink = find.text('Sign in');
    await tester.ensureVisible(signInLink);
    await tester.tap(signInLink);
    await tester.pumpAndSettle();
    expect(find.text('Customer Sign In'), findsOneWidget);

    final forgotBtn = find.text('Forgot password?');
    await tester.ensureVisible(forgotBtn);
    await tester.tap(forgotBtn);
    await tester.pumpAndSettle();
    expect(find.text('Reset Password'), findsOneWidget);
  });
}
