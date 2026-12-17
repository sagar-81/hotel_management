import 'package:flutter/material.dart';

/// Centralized brand icon widget for the entire DineEase application.
///
/// Renders the high-resolution DineEase brand mark (`assets/icons/app_icon.png`)
/// inside a crisp iOS-style squircle frame with subtle drop shadow.
class AppBrandIcon extends StatelessWidget {
  const AppBrandIcon({
    this.size = 40,
    super.key,
  });

  /// Single source of truth for the brand icon asset paths.
  static const String assetPath = 'assets/icons/app_icon.svg';
  static const String pngAssetPath = 'assets/icons/app_icon.png';

  final double size;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(size * 0.25);
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        borderRadius: radius,
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF1E3A8A).withValues(alpha: 0.28),
            blurRadius: size * 0.24,
            offset: Offset(0, size * 0.08),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: radius,
        child: Image.asset(
          pngAssetPath,
          width: size,
          height: size,
          fit: BoxFit.cover,
          filterQuality: FilterQuality.high,
        ),
      ),
    );
  }
}
