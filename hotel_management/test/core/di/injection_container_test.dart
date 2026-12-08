import 'package:flutter_test/flutter_test.dart';
import 'package:hotel_management/app/di/injection_container.dart';
import 'package:hotel_management/core/constants/env_config.dart';
import 'package:hotel_management/core/errors/failures.dart';
import 'package:hotel_management/core/utils/app_logger.dart';
import 'package:hotel_management/core/utils/result.dart';

void main() {
  tearDown(() {
    sl.reset();
  });

  group('ServiceLocator & initDependencies', () {
    test('registers EnvConfig and AppLogger', () async {
      await initDependencies(
        envConfig: const EnvConfig(
          environment: Environment.dev,
          apiBaseUrl: 'http://localhost:3000/api/v1',
          enableLogging: true,
        ),
      );

      expect(sl.isRegistered<EnvConfig>(), isTrue);
      expect(sl.isRegistered<AppLogger>(), isTrue);
      expect(sl<EnvConfig>().isDev, isTrue);
      expect(sl<AppLogger>().enabled, isTrue);
    });

    test('throws StateError when accessing unregistered service', () {
      expect(() => sl<EnvConfig>(), throwsStateError);
    });
  });

  group('Result', () {
    test('fold invokes onSuccess for Success', () {
      const result = Success<int>(42);
      final output = result.fold(
        onFailure: (_) => -1,
        onSuccess: (value) => value * 2,
      );
      expect(output, 84);
    });

    test('fold invokes onFailure for ErrorResult', () {
      const result = ErrorResult<int>(ServerFailure('Oops', statusCode: 500));
      final output = result.fold(
        onFailure: (failure) => failure.message,
        onSuccess: (_) => 'ok',
      );
      expect(output, 'Oops');
    });
  });
}
