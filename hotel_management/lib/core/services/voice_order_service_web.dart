import 'dart:async';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';

@JS('window')
external JSObject get _window;

bool isWebSpeechSupported() {
  return _window.hasProperty('SpeechRecognition'.toJS).toDart ||
      _window.hasProperty('webkitSpeechRecognition'.toJS).toDart;
}

Future<String?> listenOnce({String lang = 'en-IN'}) {
  final hasStd = _window.hasProperty('SpeechRecognition'.toJS).toDart;
  final hasWebkit = _window.hasProperty('webkitSpeechRecognition'.toJS).toDart;
  if (!hasStd && !hasWebkit) return Future.value(null);

  final ctor = (_window.getProperty(
    (hasStd ? 'SpeechRecognition' : 'webkitSpeechRecognition').toJS,
  )) as JSFunction?;
  if (ctor == null) return Future.value(null);

  final recognition = ctor.callAsConstructor<JSObject>();
  recognition.setProperty('lang'.toJS, lang.toJS);
  recognition.setProperty('interimResults'.toJS, false.toJS);
  recognition.setProperty('maxAlternatives'.toJS, 1.toJS);

  final completer = Completer<String?>();
  void finish(String? text) {
    if (!completer.isCompleted) {
      completer.complete(text);
    }
  }

  recognition.setProperty(
    'onresult'.toJS,
    ((JSObject event) {
      try {
        final results = event.getProperty('results'.toJS) as JSObject?;
        final first = results?.getProperty('0'.toJS) as JSObject?;
        final alt = first?.getProperty('0'.toJS) as JSObject?;
        final transcript = alt?.getProperty('transcript'.toJS);
        final text = (transcript as JSString?)?.toDart.trim();
        finish((text != null && text.isNotEmpty) ? text : null);
      } catch (_) {
        finish(null);
      }
    }).toJS,
  );

  recognition.setProperty(
    'onerror'.toJS,
    ((JSObject _) => finish(null)).toJS,
  );
  recognition.setProperty(
    'onend'.toJS,
    (() => finish(null)).toJS,
  );

  try {
    recognition.callMethod('start'.toJS);
  } catch (_) {
    finish(null);
  }

  return completer.future.timeout(
    const Duration(seconds: 9),
    onTimeout: () {
      try {
        recognition.callMethod('stop'.toJS);
      } catch (_) {}
      return null;
    },
  );
}
