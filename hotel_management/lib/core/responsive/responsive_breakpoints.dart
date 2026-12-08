import 'package:flutter/material.dart';
import 'package:hotel_management/core/constants/app_constants.dart';
import 'package:hotel_management/core/theme/app_spacing.dart';

enum ScreenSize { mobile, tablet, desktop }

/// Reusable responsive breakpoint utilities for HotelFlow.
abstract final class ResponsiveBreakpoints {
  static ScreenSize fromWidth(double width) {
    if (width < AppConstants.mobileMaxWidth) {
      return ScreenSize.mobile;
    }
    if (width < AppConstants.tabletMaxWidth) {
      return ScreenSize.tablet;
    }
    return ScreenSize.desktop;
  }

  static ScreenSize of(BuildContext context) {
    return fromWidth(MediaQuery.sizeOf(context).width);
  }

  static bool isMobile(BuildContext context) =>
      of(context) == ScreenSize.mobile;

  static bool isTablet(BuildContext context) =>
      of(context) == ScreenSize.tablet;

  static bool isDesktop(BuildContext context) =>
      of(context) == ScreenSize.desktop;

  static EdgeInsets pagePadding(BuildContext context) {
    return isMobile(context)
        ? AppSpacing.pagePaddingMobile
        : AppSpacing.pagePaddingDesktop;
  }
}
