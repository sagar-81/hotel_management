import 'package:hotel_management/core/services/voice_alert_service_stub.dart'
    if (dart.library.js_interop) 'package:hotel_management/core/services/voice_alert_service_web.dart';

/// Plays a kitchen/admin notification chime and speaks the AI order alert.
class VoiceAlertService {
  VoiceAlertService._();

  static bool voiceEnabled = true;
  static String speechLang = 'en-IN';

  static Future<void> announceNewOrder(String message) async {
    if (!voiceEnabled) return;
    await speakPlatformVoice(message, lang: speechLang);
  }

  static void printCurrentPage() {
    triggerPlatformPrint();
  }
}
