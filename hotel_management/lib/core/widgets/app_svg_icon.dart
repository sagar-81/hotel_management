import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

/// Centralized 3D iOS-style SVG icon renderer.
///
/// All navigation, brand, and feature icons can use [AppSvgIcon] backed by
/// `assets/icons/*.svg` so swapping any SVG file updates the entire app.
class AppSvgIcon extends StatelessWidget {
  const AppSvgIcon({
    required this.assetPath,
    this.size = 24,
    this.selected = true,
    this.withShadow = true,
    super.key,
  });

  final String assetPath;
  final double size;
  final bool selected;
  final bool withShadow;

  @override
  Widget build(BuildContext context) {
    final radius = size * 0.25;
    return AnimatedScale(
      scale: selected ? 1.0 : 0.92,
      duration: const Duration(milliseconds: 160),
      curve: Curves.easeOutCubic,
      child: AnimatedOpacity(
        opacity: selected ? 1.0 : 0.78,
        duration: const Duration(milliseconds: 160),
        child: Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(radius),
            boxShadow: withShadow
                ? [
                    BoxShadow(
                      color: const Color(0xFF0F172A).withValues(
                        alpha: selected ? 0.16 : 0.08,
                      ),
                      blurRadius: selected ? 8 : 4,
                      offset: Offset(0, selected ? 3 : 1.5),
                    ),
                  ]
                : null,
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(radius),
            child: SvgPicture.asset(
              assetPath,
              width: size,
              height: size,
              fit: BoxFit.cover,
            ),
          ),
        ),
      ),
    );
  }
}
