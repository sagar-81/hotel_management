import 'dart:convert';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';

@JS('window')
external JSObject get _window;

const String _sessionKey = 'dineease_qr_session';

void maskQrUrlFromHistory({String maskedPath = '/dine'}) {
  try {
    final location = _window.getProperty('location'.toJS) as JSObject?;
    final pathname = (location?.getProperty('pathname'.toJS) as JSString?)?.toDart ?? '';
    if (!pathname.startsWith('/qr')) return;

    final history = _window.getProperty('history'.toJS) as JSObject?;
    history?.callMethod('replaceState'.toJS, null, ''.toJS, maskedPath.toJS);
  } catch (_) {}
}

void saveDiningSession(String qrPath, {int ttlMinutes = 90}) {
  try {
    final storage = _window.getProperty('sessionStorage'.toJS) as JSObject?;
    if (storage == null || qrPath.trim().isEmpty) return;
    final payload = jsonEncode({
      'path': qrPath,
      'expiresAt': DateTime.now()
          .add(Duration(minutes: ttlMinutes))
          .millisecondsSinceEpoch,
    });
    storage.callMethod('setItem'.toJS, _sessionKey.toJS, payload.toJS);
  } catch (_) {}
}

String? readValidDiningSessionPath() {
  try {
    final storage = _window.getProperty('sessionStorage'.toJS) as JSObject?;
    if (storage == null) return null;
    final raw =
        (storage.callMethod('getItem'.toJS, _sessionKey.toJS) as JSString?)
            ?.toDart;
    if (raw == null || raw.isEmpty) return null;
    final decoded = jsonDecode(raw) as Map<String, dynamic>;
    final expiresAt = (decoded['expiresAt'] as num?)?.toInt() ?? 0;
    if (DateTime.now().millisecondsSinceEpoch > expiresAt) {
      storage.callMethod('removeItem'.toJS, _sessionKey.toJS);
      return null;
    }
    final path = decoded['path']?.toString().trim() ?? '';
    return path.isNotEmpty ? path : null;
  } catch (_) {
    return null;
  }
}

void clearDiningSession() {
  try {
    final storage = _window.getProperty('sessionStorage'.toJS) as JSObject?;
    storage?.callMethod('removeItem'.toJS, _sessionKey.toJS);
  } catch (_) {}
}
