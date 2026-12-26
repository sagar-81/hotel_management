import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:hotel_management/core/localization/app_localizations.dart';
import 'package:hotel_management/core/localization/locale_cubit.dart';
import 'package:hotel_management/core/theme/app_colors.dart';
import 'package:hotel_management/core/theme/app_spacing.dart';

/// Compact 3-language switcher (English / हिन्दी / मराठी).
class LanguageSwitcher extends StatelessWidget {
  const LanguageSwitcher({super.key});

  @override
  Widget build(BuildContext context) {
    LocaleCubit? localeCubit;
    try {
      localeCubit = context.watch<LocaleCubit>();
    } catch (_) {
      localeCubit = null;
    }
    final currentCode = localeCubit?.state.languageCode ?? 'en';
    final shortLabel = AppLocalizations.shortLabels[currentCode] ?? 'EN';

    return PopupMenuButton<String>(
      tooltip: context.tr('language'),
      initialValue: currentCode,
      onSelected: (code) => localeCubit?.setLocale(code),
      itemBuilder: (_) => const [
        PopupMenuItem(value: 'en', child: Text('English (Default)')),
        PopupMenuItem(value: 'hi', child: Text('हिन्दी (Hindi)')),
        PopupMenuItem(value: 'mr', child: Text('मराठी (Marathi)')),
      ],
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: AppColors.primaryContainer,
          borderRadius: BorderRadius.circular(AppSpacing.radiusFull),
          border: Border.all(color: AppColors.border),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.translate, size: 16, color: AppColors.primary),
            const SizedBox(width: 4),
            Text(
              shortLabel,
              style: Theme.of(context).textTheme.labelMedium?.copyWith(
                color: AppColors.primary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
