import 'package:flutter/material.dart';
import 'package:hotel_management/core/theme/app_colors.dart';
import 'package:hotel_management/core/theme/app_spacing.dart';

/// Reusable SaaS surface card with crisp border, subtle shadow, and desktop hover feedback.
class AppCard extends StatefulWidget {
  const AppCard({
    required this.child,
    super.key,
    this.padding = AppSpacing.cardPadding,
    this.onTap,
    this.backgroundColor,
    this.borderColor,
    this.gradient,
    this.radius,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;
  final Color? backgroundColor;
  final Color? borderColor;
  final Gradient? gradient;
  final double? radius;

  @override
  State<AppCard> createState() => _AppCardState();
}

class _AppCardState extends State<AppCard> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final borderRadius = BorderRadius.circular(
      widget.radius ?? AppSpacing.radiusMd,
    );
    final isInteractive = widget.onTap != null;
    final defaultBorder = widget.borderColor ?? AppColors.border;
    final effectiveBorder = (_hovered && isInteractive)
        ? AppColors.primary.withValues(alpha: 0.45)
        : defaultBorder;

    return MouseRegion(
      cursor: isInteractive ? SystemMouseCursors.click : MouseCursor.defer,
      onEnter: isInteractive ? (_) => setState(() => _hovered = true) : null,
      onExit: isInteractive ? (_) => setState(() => _hovered = false) : null,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        curve: Curves.easeOut,
        decoration: BoxDecoration(
          color: widget.gradient == null
              ? (widget.backgroundColor ?? AppColors.surface)
              : null,
          gradient: widget.gradient,
          borderRadius: borderRadius,
          border: Border.all(color: effectiveBorder, width: 1),
          boxShadow: [
            BoxShadow(
              color: (_hovered && isInteractive)
                  ? const Color(0x142563EB)
                  : AppColors.shadow,
              blurRadius: (_hovered && isInteractive) ? 18 : 10,
              offset: Offset(0, (_hovered && isInteractive) ? 6 : 2),
            ),
          ],
        ),
        child: Material(
          color: Colors.transparent,
          borderRadius: borderRadius,
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: widget.onTap,
            borderRadius: borderRadius,
            hoverColor: AppColors.primary.withValues(alpha: 0.03),
            splashColor: AppColors.primary.withValues(alpha: 0.06),
            child: Padding(padding: widget.padding, child: widget.child),
          ),
        ),
      ),
    );
  }
}
