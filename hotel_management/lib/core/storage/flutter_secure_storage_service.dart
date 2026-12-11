import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:hotel_management/core/errors/exceptions.dart';
import 'package:hotel_management/core/storage/secure_storage_service.dart';
import 'package:hotel_management/core/utils/app_logger.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Production implementation backed by [FlutterSecureStorage] on native
/// platforms and [SharedPreferences] on Web (avoiding localhost WebCrypto
/// `DomException OperationError` failures).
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
  static const String _webPrefix = 'hf_web_';

  @override
  Future<void> write({required String key, required String value}) async {
    try {
      if (kIsWeb) {
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString('$_webPrefix$key', value);
        return;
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
      if (kIsWeb) {
        final prefs = await SharedPreferences.getInstance();
        return prefs.getString('$_webPrefix$key');
      }
      return await _storage.read(key: key);
    } catch (error, stackTrace) {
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
      if (kIsWeb) {
        final prefs = await SharedPreferences.getInstance();
        await prefs.remove('$_webPrefix$key');
        return;
      }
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
      if (kIsWeb) {
        final prefs = await SharedPreferences.getInstance();
        final keys = prefs.getKeys().where((k) => k.startsWith(_webPrefix));
        for (final k in keys.toList()) {
          await prefs.remove(k);
        }
        return;
      }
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
