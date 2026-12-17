import 'package:flutter/material.dart';
import 'package:hotel_management/core/theme/app_colors.dart';
import 'package:hotel_management/core/theme/app_spacing.dart';
import 'package:hotel_management/core/widgets/app_svg_icon.dart';

enum AppButtonVariant { primary, secondary, text, destructive }

/// Reusable Material 3 button supporting loading states, icons, SVG icons, and variants.
class AppButton extends StatelessWidget {
  const AppButton({
    required this.label,
    required this.onPressed,
    super.key,
    this.variant = AppButtonVariant.primary,
    this.isLoading = false,
    this.fullWidth = true,
    this.icon,
    this.svgAsset,
  });

  final String label;
  final VoidCallback? onPressed;
  final AppButtonVariant variant;
  final bool isLoading;
  final bool fullWidth;
  final IconData? icon;
  final String? svgAsset;

  @override
  Widget build(BuildContext context) {
    final effectiveOnPressed = isLoading ? null : onPressed;
    final content = _ButtonContent(
      label: label,
      isLoading: isLoading,
      icon: icon,
      svgAsset: svgAsset,
      spinnerColor:
          variant == AppButtonVariant.primary ||
              variant == AppButtonVariant.destructive
          ? Colors.white
          : AppColors.primary,
    );

    final Widget button = switch (variant) {
      AppButtonVariant.primary => DecoratedBox(
        decoration: BoxDecoration(
          gradient: effectiveOnPressed != null ? AppColors.primaryGradient : null,
          color: effectiveOnPressed == null ? AppColors.border : null,
          borderRadius: BorderRadius.circular(AppSpacing.radiusFull),
          boxShadow: effectiveOnPressed != null
              ? const [
                  BoxShadow(
                    color: Color(0x382447FF),
                    blurRadius: 16,
                    offset: Offset(0, 6),
                  ),
                ]
              : null,
        ),
        child: ElevatedButton(
          onPressed: effectiveOnPressed,
          style: ElevatedButton.styleFrom(
            backgroundColor: Colors.transparent,
            shadowColor: Colors.transparent,
            disabledBackgroundColor: Colors.transparent,
          ),
          child: content,
        ),
      ),
      AppButtonVariant.secondary => OutlinedButton(
        onPressed: effectiveOnPressed,
        child: content,
      ),
      AppButtonVariant.text => TextButton(
        onPressed: effectiveOnPressed,
        child: content,
      ),
      AppButtonVariant.destructive => ElevatedButton(
        onPressed: effectiveOnPressed,
        style: ElevatedButton.styleFrom(
          backgroundColor: AppColors.error,
          foregroundColor: Colors.white,
        ),
        child: content,
      ),
    };

    if (!fullWidth) return button;

    return SizedBox(width: double.infinity, child: button);
  }
}

class _ButtonContent extends StatelessWidget {
  const _ButtonContent({
    required this.label,
    required this.isLoading,
    required this.spinnerColor,
    this.icon,
    this.svgAsset,
  });

  final String label;
  final bool isLoading;
  final Color spinnerColor;
  final IconData? icon;
  final String? svgAsset;

  @override
  Widget build(BuildContext context) {
    if (isLoading) {
      return SizedBox(
        height: 20,
        width: 20,
        child: CircularProgressIndicator(
          strokeWidth: 2.2,
          valueColor: AlwaysStoppedAnimation<Color>(spinnerColor),
        ),
      );
    }

    if (svgAsset != null) {
      return Row(
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          AppSvgIcon(assetPath: svgAsset!, size: 20, withShadow: false),
          const SizedBox(width: AppSpacing.xs),
          Flexible(child: Text(label, overflow: TextOverflow.ellipsis)),
        ],
      );
    }

    if (icon == null) {
      return Text(label, overflow: TextOverflow.ellipsis);
    }

    return Row(
      mainAxisSize: MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Icon(icon, size: 18),
        const SizedBox(width: AppSpacing.xs),
        Flexible(child: Text(label, overflow: TextOverflow.ellipsis)),
      ],
    );
  }
}
