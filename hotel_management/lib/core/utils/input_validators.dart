import 'package:flutter/services.dart';

abstract final class AppInputValidators {
  /// Allows only digits and up to 2 decimal places (prevents letters/symbols).
  static final List<TextInputFormatter> priceFormatters = [
    FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d{0,2}')),
  ];

  /// Allows only integer digits.
  static final List<TextInputFormatter> digitsOnly = [
    FilteringTextInputFormatter.digitsOnly,
  ];

  /// Restricts mobile numbers to exactly up to 10 numeric digits.
  static final List<TextInputFormatter> phoneFormatters = [
    FilteringTextInputFormatter.digitsOnly,
    LengthLimitingTextInputFormatter(10),
  ];

  static final RegExp _emailRegex = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');
  static final RegExp _phone10Regex = RegExp(r'^\d{10}$');

  static bool isValidEmail(String value) =>
      _emailRegex.hasMatch(value.trim());

  static bool isValidPhone10(String value) =>
      _phone10Regex.hasMatch(value.trim());

  static bool isValidPrice(String value, {bool allowZero = false}) {
    final parsed = double.tryParse(value.trim());
    if (parsed == null) return false;
    return allowZero ? parsed >= 0 : parsed > 0;
  }
}
