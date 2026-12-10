import 'package:flutter/material.dart';

abstract final class AppColors {
  static const Color primary = Color(0xFF2447FF);
  static const Color primaryDark = Color(0xFF1A34CC);
  static const Color primaryLight = Color(0xFF5472FF);
  static const Color primaryContainer = Color(0xFFEDF1FF);

  static const Color secondary = Color(0xFF38BDF8);
  static const Color secondaryContainer = Color(0xFFE0F2FE);

  static const Color background = Color(0xFFF3F6FD);
  static const Color surface = Color(0xFFFFFFFF);
  static const Color surfaceVariant = Color(0xFFEEF2FB);

  static const Color textPrimary = Color(0xFF111827);
  static const Color textSecondary = Color(0xFF64748B);
  static const Color textMuted = Color(0xFF94A3B8);

  static const Color border = Color(0xFFE8EEFA);
  static const Color divider = Color(0xFFF1F5FB);

  static const Color priceAccent = Color(0xFFEF5350);

  static const Color success = Color(0xFF16A34A);
  static const Color successContainer = Color(0xFFDCFCE7);

  static const Color warning = Color(0xFFF59E0B);
  static const Color warningContainer = Color(0xFFFEF3C7);

  static const Color error = Color(0xFFFF5A5F);
  static const Color errorContainer = Color(0xFFFFECEE);

  static const Color info = Color(0xFF2447FF);
  static const Color infoContainer = Color(0xFFEDF1FF);

  static const LinearGradient primaryGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFF3B5BFF), Color(0xFF1E3DF5)],
  );
}
