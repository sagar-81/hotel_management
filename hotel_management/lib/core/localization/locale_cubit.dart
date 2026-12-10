import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:hotel_management/core/services/voice_alert_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Persists and broadcasts the active UI language (`en`, `hi`, `mr`).
/// Defaults to English (`en`).
class LocaleCubit extends Cubit<Locale> {
  LocaleCubit() : super(const Locale('en')) {
    _restoreLocale();
  }

  static const _prefsKey = 'hotelflow_locale';

  Future<void> _restoreLocale() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final code = prefs.getString(_prefsKey);
      if (code != null && ['en', 'hi', 'mr'].contains(code)) {
        _syncVoiceLang(code);
        emit(Locale(code));
      }
    } catch (_) {}
  }

  Future<void> setLocale(String languageCode) async {
    if (!['en', 'hi', 'mr'].contains(languageCode)) return;
    _syncVoiceLang(languageCode);
    emit(Locale(languageCode));
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_prefsKey, languageCode);
    } catch (_) {}
  }

  void _syncVoiceLang(String code) {
    VoiceAlertService.speechLang = switch (code) {
      'hi' => 'hi-IN',
      'mr' => 'mr-IN',
      _ => 'en-IN',
    };
  }
}
