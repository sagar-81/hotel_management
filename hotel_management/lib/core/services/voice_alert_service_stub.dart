import 'package:flutter/services.dart';

Future<void> unlockPlatformAudio() async {}

Future<void> playPlatformRingChime({int repeats = 4}) async {
  for (var i = 0; i < repeats; i++) {
    await SystemSound.play(SystemSoundType.alert);
    await HapticFeedback.heavyImpact();
    if (i < repeats - 1) {
      await Future<void>.delayed(const Duration(milliseconds: 550));
    }
  }
}

Future<void> speakPlatformVoice(String message, {String lang = 'en-IN'}) async {
  await playPlatformRingChime(repeats: 4);
}

void triggerPlatformPrint() {}
