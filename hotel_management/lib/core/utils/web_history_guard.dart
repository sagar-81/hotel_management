import 'web_history_guard_stub.dart'
    if (dart.library.js_interop) 'web_history_guard_web.dart'
    as impl;

/// Masks `/qr/<token>` from Chrome History via `history.replaceState('/dine')`
/// while preserving a short-lived dining session for genuine in-hotel refreshes.
class WebHistoryGuard {
  WebHistoryGuard._();

  static void maskQrUrlFromHistory({String maskedPath = '/dine'}) =>
      impl.maskQrUrlFromHistory(maskedPath: maskedPath);

  static void saveDiningSession(String qrPath, {int ttlMinutes = 90}) =>
      impl.saveDiningSession(qrPath, ttlMinutes: ttlMinutes);

  static String? readValidDiningSessionPath() =>
      impl.readValidDiningSessionPath();

  static void clearDiningSession() => impl.clearDiningSession();
}
