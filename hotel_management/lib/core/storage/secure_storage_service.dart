/// Abstraction over key-value secure storage.
///
/// Platform limitations & security notes:
/// - **Android**: Uses EncryptedSharedPreferences / Android Keystore. Ensure
///   `allowBackup` is disabled or excluded for encrypted prefs in production.
/// - **iOS / macOS**: Uses Keychain Services. Keychain entries can persist
///   across app reinstalls unless explicitly cleared on first launch.
/// - **Windows**: Uses Windows DPAPI / Credential Manager scoped to the
///   signed-in Windows user account.
/// - **Web**: `flutter_secure_storage` on Web falls back to WebCrypto +
///   `localStorage`, which is NOT hardware-backed and remains accessible to
///   XSS scripts. For production Web deployments, prefer `HttpOnly`, `Secure`,
///   `SameSite=Strict` cookies issued by the Node.js backend.
abstract interface class SecureStorageService {
  Future<void> write({required String key, required String value});
  Future<String?> read({required String key});
  Future<void> delete({required String key});
  Future<void> deleteAll();
}
