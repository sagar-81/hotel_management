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

  testWidgets(
    'HotelFlowApp redirects unauthenticated user to Customer Sign In',
    (tester) async {
      await tester.pumpWidget(const HotelFlowApp());
      await tester.pumpAndSettle();

      expect(find.text('Customer Sign In'), findsOneWidget);
      expect(find.text('Sign In as Customer'), findsOneWidget);
    },
  );
}
