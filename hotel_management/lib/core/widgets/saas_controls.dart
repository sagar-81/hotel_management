import 'package:flutter/material.dart';
import 'package:hotel_management/core/theme/app_colors.dart';
import 'package:hotel_management/core/theme/app_spacing.dart';
import 'package:hotel_management/core/widgets/app_card.dart';

/// Clean SaaS page header with title, subtitle/date, and optional quick actions.
class SaasPageHeader extends StatelessWidget {
  const SaasPageHeader({
    required this.title,
    super.key,
    this.subtitle,
    this.leadingBadge,
    this.actions = const [],
  });

  final String title;
  final String? subtitle;
  final Widget? leadingBadge;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return LayoutBuilder(
      builder: (context, constraints) {
        final isCompact = constraints.maxWidth < 680;
        final titleBlock = Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Flexible(
                  child: Text(
                    title,
                    style: textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: AppColors.textPrimary,
                    ),
                  ),
                ),
                if (leadingBadge != null) ...[
                  const SizedBox(width: AppSpacing.xs),
                  leadingBadge!,
                ],
              ],
            ),
            if (subtitle != null && subtitle!.isNotEmpty) ...[
              const SizedBox(height: 4),
              Text(
                subtitle!,
                style: textTheme.bodySmall?.copyWith(
                  color: AppColors.textSecondary,
                ),
              ),
            ],
          ],
        );

        if (actions.isEmpty) return titleBlock;

        if (isCompact) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              titleBlock,
              const SizedBox(height: AppSpacing.sm),
              Wrap(
                spacing: AppSpacing.xs,
                runSpacing: AppSpacing.xs,
                children: actions,
              ),
            ],
          );
        }

        return Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Expanded(child: titleBlock),
            const SizedBox(width: AppSpacing.md),
            Flexible(
              fit: FlexFit.loose,
              child: Wrap(
                alignment: WrapAlignment.end,
                spacing: AppSpacing.xs,
                runSpacing: AppSpacing.xs,
                children: actions,
              ),
            ),
          ],
        );
      },
    );
  }
}

/// Clean SaaS search input with clear button.
class SaasSearchBar extends StatelessWidget {
  const SaasSearchBar({
    required this.controller,
    super.key,
    this.hintText = 'Search...',
    this.onChanged,
    this.onClear,
  });

  final TextEditingController controller;
  final String hintText;
  final ValueChanged<String>? onChanged;
  final VoidCallback? onClear;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<TextEditingValue>(
      valueListenable: controller,
      builder: (context, value, _) {
        return TextField(
          controller: controller,
          onChanged: onChanged,
          decoration: InputDecoration(
            hintText: hintText,
            prefixIcon: const Icon(
              Icons.search_rounded,
              size: 20,
              color: AppColors.textSecondary,
            ),
            suffixIcon: value.text.isNotEmpty
                ? IconButton(
                    tooltip: 'Clear search',
                    icon: const Icon(
                      Icons.close_rounded,
                      size: 18,
                      color: AppColors.textSecondary,
                    ),
                    onPressed: () {
                      controller.clear();
                      onChanged?.call('');
                      onClear?.call();
                    },
                  )
                : null,
          ),
        );
      },
    );
  }
}

/// Filter pill strip for tables and dashboards.
class SaasFilterSection<T> extends StatelessWidget {
  const SaasFilterSection({
    required this.options,
    required this.selectedValue,
    required this.onSelected,
    super.key,
    this.label,
  });

  final String? label;
  final List<(T value, String label)> options;
  final T selectedValue;
  final ValueChanged<T> onSelected;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Wrap(
      spacing: AppSpacing.xs,
      runSpacing: AppSpacing.xs,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        if (label != null)
          Padding(
            padding: const EdgeInsets.only(right: AppSpacing.xxs),
            child: Text(
              label!,
              style: textTheme.labelMedium?.copyWith(
                color: AppColors.textSecondary,
              ),
            ),
          ),
        ...options.map((entry) {
          final isSelected = entry.$1 == selectedValue;
          return InkWell(
            onTap: () => onSelected(entry.$1),
            borderRadius: BorderRadius.circular(AppSpacing.radiusFull),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 140),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              decoration: BoxDecoration(
                color: isSelected
                    ? AppColors.primary
                    : AppColors.surface,
                borderRadius: BorderRadius.circular(AppSpacing.radiusFull),
                border: Border.all(
                  color: isSelected ? AppColors.primary : AppColors.border,
                ),
              ),
              child: Text(
                entry.$2,
                style: textTheme.labelMedium?.copyWith(
                  color: isSelected ? Colors.white : AppColors.textPrimary,
                  fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                ),
              ),
            ),
          );
        }),
      ],
    );
  }
}

/// Labeled dropdown matching [AppTextField] styling.
class CustomDropdown<T> extends StatelessWidget {
  const CustomDropdown({
    required this.label,
    required this.value,
    required this.items,
    required this.onChanged,
    super.key,
    this.hintText,
  });

  final String label;
  final T? value;
  final List<DropdownMenuItem<T>> items;
  final ValueChanged<T?>? onChanged;
  final String? hintText;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(label, style: textTheme.labelLarge),
        const SizedBox(height: AppSpacing.xs),
        DropdownButtonFormField<T>(
          initialValue: value,
          items: items,
          onChanged: onChanged,
          hint: hintText != null ? Text(hintText!) : null,
          icon: const Icon(
            Icons.keyboard_arrow_down_rounded,
            color: AppColors.textSecondary,
          ),
          borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
        ),
      ],
    );
  }
}

/// Clean SaaS pagination bar.
class PaginationWidget extends StatelessWidget {
  const PaginationWidget({
    required this.currentPage,
    required this.totalPages,
    required this.onPageChanged,
    super.key,
    this.totalItems,
  });

  final int currentPage;
  final int totalPages;
  final ValueChanged<int> onPageChanged;
  final int? totalItems;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final safeTotal = totalPages < 1 ? 1 : totalPages;

    return Row(
      children: [
        if (totalItems != null)
          Text(
            '$totalItems items',
            style: textTheme.bodySmall?.copyWith(color: AppColors.textSecondary),
          ),
        const Spacer(),
        Text(
          'Page $currentPage of $safeTotal',
          style: textTheme.labelMedium?.copyWith(
            color: AppColors.textSecondary,
          ),
        ),
        const SizedBox(width: AppSpacing.sm),
        IconButton.outlined(
          tooltip: 'Previous page',
          onPressed: currentPage > 1
              ? () => onPageChanged(currentPage - 1)
              : null,
          icon: const Icon(Icons.chevron_left_rounded, size: 18),
        ),
        const SizedBox(width: AppSpacing.xs),
        IconButton.outlined(
          tooltip: 'Next page',
          onPressed: currentPage < safeTotal
              ? () => onPageChanged(currentPage + 1)
              : null,
          icon: const Icon(Icons.chevron_right_rounded, size: 18),
        ),
      ],
    );
  }
}

/// Clean horizontal-scrollable SaaS data table wrapped in an [AppCard].
class CustomDataTable extends StatelessWidget {
  const CustomDataTable({
    required this.columns,
    required this.rows,
    super.key,
  });

  final List<DataColumn> columns;
  final List<DataRow> rows;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      padding: EdgeInsets.zero,
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: DataTable(
          headingRowHeight: 46,
          dataRowMinHeight: 54,
          dataRowMaxHeight: 68,
          horizontalMargin: 20,
          columnSpacing: 28,
          columns: columns,
          rows: rows,
        ),
      ),
    );
  }
}

/// Clean modal bottom sheet helper with drag handle and constrained width.
abstract final class CustomBottomSheet {
  static Future<T?> show<T>(
    BuildContext context, {
    required Widget child,
    String? title,
    bool isScrollControlled = true,
  }) {
    return showModalBottomSheet<T>(
      context: context,
      isScrollControlled: isScrollControlled,
      useSafeArea: true,
      backgroundColor: AppColors.surface,
      builder: (sheetContext) {
        return ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: Padding(
            padding: EdgeInsets.only(
              left: AppSpacing.md,
              right: AppSpacing.md,
              top: AppSpacing.sm,
              bottom:
                  MediaQuery.viewInsetsOf(sheetContext).bottom + AppSpacing.md,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: AppColors.borderStrong,
                      borderRadius: BorderRadius.circular(AppSpacing.radiusFull),
                    ),
                  ),
                ),
                if (title != null) ...[
                  const SizedBox(height: AppSpacing.md),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          title,
                          style: Theme.of(sheetContext).textTheme.titleLarge,
                        ),
                      ),
                      IconButton(
                        onPressed: () => Navigator.of(sheetContext).pop(),
                        icon: const Icon(Icons.close_rounded, size: 20),
                      ),
                    ],
                  ),
                  const Divider(),
                ],
                const SizedBox(height: AppSpacing.sm),
                Flexible(child: child),
              ],
            ),
          ),
        );
      },
    );
  }
}
