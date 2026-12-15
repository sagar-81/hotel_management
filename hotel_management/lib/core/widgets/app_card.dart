import 'package:flutter/material.dart';
import 'package:hotel_management/core/theme/app_spacing.dart';

/// Reusable elevated surface card with gradient support, crisp border, and optional tap.
class AppCard extends StatelessWidget {
  const AppCard({
    required this.child,
    super.key,
    this.padding = AppSpacing.cardPadding,
    this.onTap,
    this.backgroundColor,
    this.borderColor,
    this.gradient,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;
  final Color? backgroundColor;
  final Color? borderColor;
  final Gradient? gradient;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(AppSpacing.radiusMd);
    final effectiveGradient =
        gradient ??
        (backgroundColor == null
            ? const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [Color(0xFFFFFFFF), Color(0xFFF1F6FF)],
              )
            : null);

    return Container(
      decoration: BoxDecoration(
        color: effectiveGradient == null ? backgroundColor : null,
        gradient: effectiveGradient,
        borderRadius: radius,
        border: Border.all(
          color: borderColor ?? const Color(0xFFD6E3FF),
          width: 0.9,
        ),
        boxShadow: const [
          BoxShadow(
            color: Color(0x141E3A8A),
            blurRadius: 22,
            offset: Offset(0, 8),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: radius,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          borderRadius: radius,
          child: Padding(padding: padding, child: child),
        ),
      ),
    );
  }
}
