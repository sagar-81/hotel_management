import 'package:flutter/services.dart';

Future<void> speakPlatformVoice(String message, {String lang = 'en-IN'}) async {
  await SystemSound.play(SystemSoundType.alert);
}

void triggerPlatformPrint() {}
