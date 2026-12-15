import 'package:hotel_management/core/services/voice_alert_service_stub.dart'
    if (dart.library.js_interop) 'package:hotel_management/core/services/voice_alert_service_web.dart';

/// Plays a kitchen/admin notification chime and speaks the AI order alert.
class VoiceAlertService {
  VoiceAlertService._();

  static bool voiceEnabled = true;
  static String speechLang = 'en-IN';
  static final Set<String> _announcedOrderIds = <String>{};

  static Future<void> unlockAudio() => unlockPlatformAudio();

  static Future<void> playTestBell() async {
    await unlockPlatformAudio();
    await playPlatformRingChime();
  }

  static Future<void> playRingAndAnnounce({
    required String message,
    String? orderId,
  }) async {
    if (!voiceEnabled) return;
    if (orderId != null && orderId.isNotEmpty) {
      if (_announcedOrderIds.contains(orderId)) return;
      _announcedOrderIds.add(orderId);
      if (_announcedOrderIds.length > 200) {
        _announcedOrderIds.remove(_announcedOrderIds.first);
      }
    }
    await speakPlatformVoice(message, lang: speechLang);
  }

  static Future<void> announceNewOrder(String message) async {
    if (!voiceEnabled) return;
    await speakPlatformVoice(message, lang: speechLang);
  }

  static void printCurrentPage() {
    triggerPlatformPrint();
  }
}
