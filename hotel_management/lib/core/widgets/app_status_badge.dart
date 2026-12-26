import 'package:flutter/material.dart';
import 'package:hotel_management/core/theme/app_colors.dart';
import 'package:hotel_management/core/theme/app_spacing.dart';

enum AppStatusTone { info, success, warning, error, neutral }

/// Semantic status pill badge for orders, tables, and payment states.
class AppStatusBadge extends StatelessWidget {
  const AppStatusBadge({
    required this.label,
    super.key,
    this.tone = AppStatusTone.info,
    this.showDot = true,
  });

  final String label;
  final AppStatusTone tone;
  final bool showDot;

  @override
  Widget build(BuildContext context) {
    final (bg, fg, border) = switch (tone) {
      AppStatusTone.info => (
        AppColors.infoContainer,
        AppColors.info,
        const Color(0xFFBFDBFE),
      ),
      AppStatusTone.success => (
        AppColors.successContainer,
        AppColors.success,
        const Color(0xFFBBF7D0),
      ),
      AppStatusTone.warning => (
        AppColors.warningContainer,
        const Color(0xFFB45309),
        const Color(0xFFFDE68A),
      ),
      AppStatusTone.error => (
        AppColors.errorContainer,
        AppColors.error,
        const Color(0xFFFECACA),
      ),
      AppStatusTone.neutral => (
        AppColors.surfaceVariant,
        AppColors.textSecondary,
        AppColors.border,
      ),
    };

    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.sm - 2,
        vertical: AppSpacing.xxs,
      ),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(AppSpacing.radiusFull),
        border: Border.all(color: border, width: 0.8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (showDot) ...[
            Container(
              width: 6,
              height: 6,
              decoration: BoxDecoration(color: fg, shape: BoxShape.circle),
            ),
            const SizedBox(width: 6),
          ],
          Text(
            label,
            style: Theme.of(context).textTheme.labelMedium?.copyWith(
              color: fg,
              fontWeight: FontWeight.w700,
              fontSize: 11.5,
            ),
          ),
        ],
      ),
    );
  }
}
