import 'package:flutter/material.dart';
import 'package:hotel_management/core/widgets/app_svg_icon.dart';

/// Centralized brand icon widget for the entire application.
///
/// Backed by the 3D iOS-style SVG at [assetPath] (`assets/icons/app_icon.svg`).
/// To change the app icon everywhere in the UI tomorrow, simply replace
/// `assets/icons/app_icon.svg` (and `assets/icons/app_icon.png` for launcher).
class AppBrandIcon extends StatelessWidget {
  const AppBrandIcon({
    this.size = 40,
    super.key,
  });

  /// Single source of truth for the app icon SVG asset.
  static const String assetPath = 'assets/icons/app_icon.svg';

  final double size;

  @override
  Widget build(BuildContext context) {
    return AppSvgIcon(
      assetPath: assetPath,
      size: size,
      selected: true,
      withShadow: true,
    );
  }
}
