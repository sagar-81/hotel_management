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

  testWidgets('Hotel Vendor signs in and views dashboard KPIs and modules', (
    tester,
  ) async {
    await tester.pumpWidget(const HotelFlowApp());
    await tester.pumpAndSettle();

    await tester.tap(find.text('Hotel Vendor'));
    await tester.pumpAndSettle();
    expect(find.text('Hotel Vendor Sign In'), findsOneWidget);

    await tester.enterText(
      find.byType(TextFormField).at(0),
      'manager@grandazure.com',
    );
    await tester.enterText(find.byType(TextFormField).at(1), 'password123');

    final signInBtn = find.text('Sign In as Vendor');
    await tester.ensureVisible(signInBtn);
    await tester.tap(signInBtn);
    await tester.pumpAndSettle(const Duration(milliseconds: 500));

    expect(find.text('Grand Azure Hotel & Dining'), findsOneWidget);
    expect(find.text('Total Orders'), findsOneWidget);
    expect(find.text('148'), findsOneWidget);
    expect(find.text("Today's Sales"), findsOneWidget);
    expect(find.text('Pending Orders'), findsOneWidget);
    expect(find.text('Completed Orders'), findsOneWidget);

    final tablesTile = find.text('Tables & QR Codes');
    await tester.ensureVisible(tablesTile);
    await tester.tap(tablesTile);
    await tester.pumpAndSettle();
    expect(find.text('Tables & QR Ordering'), findsOneWidget);
  });
}
