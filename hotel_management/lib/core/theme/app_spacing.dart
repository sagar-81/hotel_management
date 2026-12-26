import 'package:flutter/material.dart';

/// Consistent spacing, radius, and layout tokens across the SaaS application.
abstract final class AppSpacing {
  static const double xxs = 4;
  static const double xs = 8;
  static const double sm = 12;
  static const double md = 16;
  static const double lg = 24;
  static const double xl = 32;
  static const double xxl = 48;

  static const double radiusXs = 8;
  static const double radiusSm = 10;
  static const double radiusMd = 14;
  static const double radiusLg = 20;
  static const double radiusFull = 999;

  static const double inputHeight = 46;
  static const double buttonHeight = 46;
  static const double sidebarExpandedWidth = 256;
  static const double sidebarCollapsedWidth = 76;

  static const EdgeInsets pagePaddingMobile = EdgeInsets.all(md);
  static const EdgeInsets pagePaddingDesktop = EdgeInsets.all(lg);
  static const EdgeInsets cardPadding = EdgeInsets.all(md);
  static const EdgeInsets cardPaddingLg = EdgeInsets.all(20);
}
