import 'package:flutter/services.dart';

Future<void> unlockPlatformAudio() async {}

Future<void> playPlatformRingChime() async {
  await SystemSound.play(SystemSoundType.alert);
  await HapticFeedback.heavyImpact();
  await Future<void>.delayed(const Duration(milliseconds: 220));
  await SystemSound.play(SystemSoundType.alert);
}

Future<void> speakPlatformVoice(String message, {String lang = 'en-IN'}) async {
  await playPlatformRingChime();
}

void triggerPlatformPrint() {}
