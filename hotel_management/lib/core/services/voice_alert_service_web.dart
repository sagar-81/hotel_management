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

@JS('AudioContext')
extension type _WebAudioContext._(JSObject _) implements JSObject {
  external factory _WebAudioContext();
  external JSObject get destination;
  external double get currentTime;
  external String get state;
  external JSPromise<JSAny?> resume();
  external _OscillatorNode createOscillator();
  external _GainNode createGain();
}

extension type _OscillatorNode._(JSObject _) implements JSObject {
  external set type(String value);
  external _AudioParam get frequency;
  external void connect(JSObject target);
  external void start([double when]);
  external void stop([double when]);
}

extension type _GainNode._(JSObject _) implements JSObject {
  external _AudioParam get gain;
  external void connect(JSObject target);
}

extension type _AudioParam._(JSObject _) implements JSObject {
  external set value(double v);
  external void setValueAtTime(double value, double startTime);
  external void exponentialRampToValueAtTime(double value, double endTime);
}

@JS('window.print')
external void _windowPrint();

_WebAudioContext? _sharedAudioCtx;

_WebAudioContext? _ensureAudioContext() {
  try {
    _sharedAudioCtx ??= _WebAudioContext();
    if (_sharedAudioCtx!.state == 'suspended') {
      _sharedAudioCtx!.resume();
    }
    return _sharedAudioCtx;
  } catch (_) {
    return null;
  }
}

Future<void> unlockPlatformAudio() async {
  _ensureAudioContext();
}

Future<void> playPlatformRingChime({int repeats = 4}) async {
  try {
    final ctx = _ensureAudioContext();
    if (ctx != null) {
      if (ctx.state == 'suspended') {
        await ctx.resume().toDart;
      }
      final now = ctx.currentTime;
      const notes = [880.0, 1174.66, 1318.51];
      const repeatGapSeconds = 0.72;
      for (var r = 0; r < repeats; r++) {
        final ringBase = now + (r * repeatGapSeconds);
        for (var i = 0; i < notes.length; i++) {
          final start = ringBase + (i * 0.13);
          final stop = start + 0.36;
          final osc = ctx.createOscillator();
          final gain = ctx.createGain();
          osc.type = 'triangle';
          osc.frequency.setValueAtTime(notes[i], start);
          gain.gain.setValueAtTime(0.001, start);
          gain.gain.exponentialRampToValueAtTime(0.48, start + 0.02);
          gain.gain.exponentialRampToValueAtTime(0.001, stop);
          osc.connect(gain);
          gain.connect(ctx.destination);
          osc.start(start);
          osc.stop(stop);
        }
      }
    }
  } catch (_) {}
  await SystemSound.play(SystemSoundType.alert);
}

Future<void> speakPlatformVoice(
  String message, {
  String lang = 'en-IN',
}) async {
  await playPlatformRingChime(repeats: 4);
  final synth = _speechSynthesis;
  if (synth == null || message.trim().isEmpty) return;
  await Future<void>.delayed(const Duration(milliseconds: 2200));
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
