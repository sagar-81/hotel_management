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
  });

  final String label;
  final AppStatusTone tone;

  @override
  Widget build(BuildContext context) {
    final (bg, fg) = switch (tone) {
      AppStatusTone.info => (AppColors.infoContainer, AppColors.info),
      AppStatusTone.success => (AppColors.successContainer, AppColors.success),
      AppStatusTone.warning => (AppColors.warningContainer, AppColors.warning),
      AppStatusTone.error => (AppColors.errorContainer, AppColors.error),
      AppStatusTone.neutral => (
        AppColors.surfaceVariant,
        AppColors.textSecondary,
      ),
    };

    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.sm,
        vertical: AppSpacing.xxs,
      ),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(AppSpacing.radiusFull),
      ),
      child: Text(
        label,
        style: Theme.of(context).textTheme.labelMedium?.copyWith(color: fg),
      ),
    );
  }
}
