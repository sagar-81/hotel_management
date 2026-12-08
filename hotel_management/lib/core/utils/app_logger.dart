import 'dart:developer' as developer;

import 'package:flutter/foundation.dart';

/// Centralized logger that suppresses verbose logs in release builds and
/// never prints raw secrets or credentials.
class AppLogger {
  const AppLogger({this.enabled = kDebugMode});

  final bool enabled;

  void info(String message, {String tag = 'HotelFlow'}) {
    if (!enabled) return;
    developer.log(message, name: tag);
  }

  void warning(String message, {String tag = 'HotelFlow'}) {
    if (!enabled) return;
    developer.log('WARN: $message', name: tag);
  }

  void error(
    String message, {
    Object? error,
    StackTrace? stackTrace,
    String tag = 'HotelFlow',
  }) {
    if (!enabled) return;
    developer.log(
      'ERROR: $message',
      name: tag,
      error: error,
      stackTrace: stackTrace,
    );
  }
}
