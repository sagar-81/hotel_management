import 'dart:js_interop';
import 'package:flutter/services.dart';

@JS('window.speechSynthesis')
external JSObject? get _speechSynthesis;

@JS('SpeechSynthesisUtterance')
extension type _SpeechSynthesisUtterance._(JSObject _) implements JSObject {
  external factory _SpeechSynthesisUtterance(String text);
  external set lang(String value);
  external set rate(double value);
  external set pitch(double value);
  external set volume(double value);
}

extension type _SpeechSynthesisExt(JSObject _) implements JSObject {
  external void speak(_SpeechSynthesisUtterance utterance);
}

@JS('window.print')
external void _windowPrint();

Future<void> speakPlatformVoice(
  String message, {
  String lang = 'en-IN',
}) async {
  await SystemSound.play(SystemSoundType.alert);
  final synth = _speechSynthesis;
  if (synth == null || message.trim().isEmpty) return;
  try {
    final api = _SpeechSynthesisExt(synth);
    // Do not call cancel() so simultaneous orders (Table 1, 2, 3) queue cleanly.
    final utterance = _SpeechSynthesisUtterance(message)
      ..lang = lang
      ..rate = 0.98
      ..pitch = 1.0
      ..volume = 1.0;
    api.speak(utterance);
  } catch (_) {}
}

void triggerPlatformPrint() {
  try {
    _windowPrint();
  } catch (_) {}
}
