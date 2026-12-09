import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:hotel_management/core/errors/exceptions.dart';
import 'package:hotel_management/core/storage/secure_storage_service.dart';
import 'package:hotel_management/core/utils/app_logger.dart';

/// Production implementation backed by [FlutterSecureStorage] with
/// platform-appropriate options.
class FlutterSecureStorageService implements SecureStorageService {
  FlutterSecureStorageService({
    required AppLogger logger,
    FlutterSecureStorage? storage,
  }) : _logger = logger,
       _storage =
           storage ??
           const FlutterSecureStorage(
             iOptions: IOSOptions(
               accessibility: KeychainAccessibility.first_unlock_this_device,
             ),
             mOptions: MacOsOptions(
               accessibility: KeychainAccessibility.first_unlock_this_device,
             ),
           );

  final FlutterSecureStorage _storage;
  final AppLogger _logger;

  @override
  Future<void> write({required String key, required String value}) async {
    try {
      if (kIsWeb) {
        _logger.warning(
          'Writing to WebCrypto/localStorage fallback. Use HttpOnly cookies '
          'for production Web auth.',
          tag: 'Security',
        );
      }
      await _storage.write(key: key, value: value);
    } catch (error, stackTrace) {
      _logger.error(
        'Failed to write secure storage key: $key',
        error: error,
        stackTrace: stackTrace,
        tag: 'Security',
      );
      throw const CacheException('Failed to store sensitive data securely.');
    }
  }

  @override
  Future<String?> read({required String key}) async {
    try {
      return await _storage.read(key: key);
    } catch (error, stackTrace) {
      if (kIsWeb) {
        // WebCrypto OperationError happens on localhost port changes or stale
        // browser storage keys; clear the unreadable key and return null.
        _logger.warning(
          'Clearing unreadable Web secure storage key ($key): $error',
          tag: 'Security',
        );
        try {
          await _storage.delete(key: key);
        } catch (_) {}
        return null;
      }
      _logger.error(
        'Failed to read secure storage key: $key',
        error: error,
        stackTrace: stackTrace,
        tag: 'Security',
      );
      throw const CacheException('Failed to read from secure storage.');
    }
  }

  @override
  Future<void> delete({required String key}) async {
    try {
      await _storage.delete(key: key);
    } catch (error, stackTrace) {
      _logger.error(
        'Failed to delete secure storage key: $key',
        error: error,
        stackTrace: stackTrace,
        tag: 'Security',
      );
      throw const CacheException('Failed to delete from secure storage.');
    }
  }

  @override
  Future<void> deleteAll() async {
    try {
      await _storage.deleteAll();
    } catch (error, stackTrace) {
      _logger.error(
        'Failed to clear secure storage',
        error: error,
        stackTrace: stackTrace,
        tag: 'Security',
      );
      throw const CacheException('Failed to clear secure storage.');
    }
  }
}
