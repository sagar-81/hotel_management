import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:hotel_management/core/theme/app_spacing.dart';
import 'package:hotel_management/core/utils/input_validators.dart';
import 'package:hotel_management/core/widgets/app_button.dart';
import 'package:hotel_management/core/widgets/app_card.dart';
import 'package:hotel_management/core/widgets/app_loading_indicator.dart';
import 'package:hotel_management/core/widgets/app_state_view.dart';
import 'package:hotel_management/core/widgets/app_status_badge.dart';
import 'package:hotel_management/core/widgets/app_svg_icon.dart';
import 'package:hotel_management/core/widgets/app_text_field.dart';
import 'package:hotel_management/features/admin/data/models/admin_models.dart';
import 'package:hotel_management/features/admin/presentation/bloc/admin_dashboard_cubit.dart';

class AdminPlansPage extends StatefulWidget {
  const AdminPlansPage({super.key});

  @override
  State<AdminPlansPage> createState() => _AdminPlansPageState();
}

class _AdminPlansPageState extends State<AdminPlansPage> {
  @override
  void initState() {
    super.initState();
    context.read<AdminDashboardCubit>().loadPlans();
  }

  Future<void> _showCreatePlanDialog({SubscriptionPlanItem? plan}) async {
    final isEdit = plan != null;
    final nameCtrl = TextEditingController(text: plan?.name ?? '');
    final codeCtrl = TextEditingController(text: plan?.code ?? '');
    final priceCtrl = TextEditingController(text: plan?.monthlyPrice ?? '499.00');
    final yearlyCtrl = TextEditingController(text: plan?.yearlyPrice ?? '4990.00');
    final maxTablesCtrl = TextEditingController(
      text: (plan?.maxTables ?? 15).toString(),
    );
    final maxProductsCtrl = TextEditingController(
      text: (plan?.maxMenuItems ?? 100).toString(),
    );
    final cubit = context.read<AdminDashboardCubit>();
    String? dialogError;
    bool submitting = false;

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: Text(
            isEdit
                ? 'Edit Plan — ${plan.code}'
                : 'Create Subscription Plan (₹ INR)',
          ),
          content: SizedBox(
            width: 400,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (dialogError != null) ...[
                    Container(
                      padding: const EdgeInsets.all(AppSpacing.sm),
                      decoration: BoxDecoration(
                        color: Theme.of(ctx).colorScheme.errorContainer,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        dialogError!,
                        style: TextStyle(
                          color: Theme.of(ctx).colorScheme.onErrorContainer,
                          fontSize: 13,
                        ),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.sm),
                  ],
                  AppTextField(controller: nameCtrl, label: 'Plan Name *'),
                  const SizedBox(height: AppSpacing.sm),
                  AppTextField(
                    controller: codeCtrl,
                    label: 'Plan Code * (e.g. GROWTH)',
                    enabled: !isEdit,
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  AppTextField(
                    controller: priceCtrl,
                    label: 'Monthly Price (₹)',
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    inputFormatters: AppInputValidators.priceFormatters,
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  AppTextField(
                    controller: yearlyCtrl,
                    label: 'Yearly Price (₹)',
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    inputFormatters: AppInputValidators.priceFormatters,
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  Row(
                    children: [
                      Expanded(
                        child: AppTextField(
                          controller: maxTablesCtrl,
                          label: 'Max Tables',
                          keyboardType: TextInputType.number,
                          inputFormatters: AppInputValidators.digitsOnly,
                        ),
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      Expanded(
                        child: AppTextField(
                          controller: maxProductsCtrl,
                          label: 'Max Products',
                          keyboardType: TextInputType.number,
                          inputFormatters: AppInputValidators.digitsOnly,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: submitting ? null : () => Navigator.of(ctx).pop(),
              child: const Text('Cancel'),
            ),
            AppButton(
              label: submitting
                  ? (isEdit ? 'Updating...' : 'Creating...')
                  : (isEdit ? 'Update' : 'Create'),
              fullWidth: false,
              onPressed: submitting
                  ? null
                  : () async {
                      final name = nameCtrl.text.trim();
                      final code = codeCtrl.text.trim().toUpperCase();
                      if (name.length < 2) {
                        setDialogState(
                          () => dialogError = 'Plan Name must be at least 2 characters.',
                        );
                        return;
                      }
                      if (!isEdit &&
                          (code.length < 2 || !RegExp(r'^[A-Z0-9_]+$').hasMatch(code))) {
                        setDialogState(
                          () => dialogError =
                              'Plan Code must use uppercase letters, numbers, or underscores.',
                        );
                        return;
                      }
                      if (!AppInputValidators.isValidPrice(
                            priceCtrl.text,
                            allowZero: true,
                          ) ||
                          !AppInputValidators.isValidPrice(
                            yearlyCtrl.text,
                            allowZero: true,
                          )) {
                        setDialogState(
                          () => dialogError =
                              'Enter valid numeric amounts for Monthly and Yearly prices.',
                        );
                        return;
                      }
                      setDialogState(() {
                        submitting = true;
                        dialogError = null;
                      });

                      final monthly = double.tryParse(priceCtrl.text.trim()) ?? 0;
                      final payload = {
                        'name': name,
                        if (!isEdit) 'code': code,
                        'planType': monthly <= 0 ? 'FREE' : 'PAID',
                        'monthlyPrice': priceCtrl.text.trim(),
                        'yearlyPrice': yearlyCtrl.text.trim(),
                        'maxTables': int.tryParse(maxTablesCtrl.text.trim()) ?? 2,
                        'maxMenuItems':
                            int.tryParse(maxProductsCtrl.text.trim()) ?? 10,
                      };
                      final ok = isEdit
                          ? await cubit.updatePlan(plan.id, payload)
                          : await cubit.createPlan(payload);
                      if (!ctx.mounted) return;
                      if (ok) {
                        Navigator.of(ctx).pop();
                      } else {
                        setDialogState(() {
                          submitting = false;
                          dialogError = cubit.state.errorMessage ??
                              (isEdit ? 'Failed to update plan.' : 'Failed to create plan.');
                        });
                      }
                    },
            ),
          ],
        ),
      ),
    );
    nameCtrl.dispose();
    codeCtrl.dispose();
    priceCtrl.dispose();
    yearlyCtrl.dispose();
    maxTablesCtrl.dispose();
    maxProductsCtrl.dispose();
  }

  Future<void> _confirmDeletePlan(SubscriptionPlanItem plan) async {
    final cubit = context.read<AdminDashboardCubit>();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Subscription Plan?'),
        content: Text('Delete "${plan.name}" (${plan.code})?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(ctx).colorScheme.error,
            ),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (ok == true) {
      await cubit.deletePlan(plan.id);
    }
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return BlocBuilder<AdminDashboardCubit, AdminDashboardState>(
      builder: (context, state) {
        return Padding(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              AppButton(
                label: 'New Plan',
                icon: Icons.add,
                fullWidth: false,
                onPressed: _showCreatePlanDialog,
              ),
              const SizedBox(height: AppSpacing.md),
              Expanded(
                child: state.isLoading && state.plans.isEmpty
                    ? const AppLoadingIndicator(message: 'Loading plans...')
                    : state.errorMessage != null && state.plans.isEmpty
                    ? AppEmptyState(
                        icon: Icons.error_outline,
                        title: 'Unable to load plans',
                        message: state.errorMessage!,
                        actionLabel: 'Retry',
                        onAction: () =>
                            context.read<AdminDashboardCubit>().loadPlans(),
                      )
                    : ListView.separated(
                        itemCount: state.plans.length,
                        separatorBuilder: (_, _) =>
                            const SizedBox(height: AppSpacing.sm),
                        itemBuilder: (context, index) {
                          final plan = state.plans[index];
                          return AppCard(
                            child: ListTile(
                              title: Text(
                                '${plan.name} (${plan.code})',
                                style: textTheme.titleSmall,
                              ),
                              subtitle: Text(
                                '${plan.planType} • ₹${plan.monthlyPrice}/mo • ₹${plan.yearlyPrice}/yr • ${plan.maxMenuItems} products • ${plan.maxTables} tables',
                              ),
                              trailing: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  AppSvgIconButton(
                                    assetPath: AppSvgAssets.edit,
                                    size: 28,
                                    tooltip: 'Edit Plan',
                                    onPressed: () =>
                                        _showCreatePlanDialog(plan: plan),
                                  ),
                                  const SizedBox(width: 4),
                                  AppSvgIconButton(
                                    assetPath: AppSvgAssets.delete,
                                    size: 28,
                                    tooltip: 'Delete Plan',
                                    onPressed: () => _confirmDeletePlan(plan),
                                  ),
                                  const SizedBox(width: 6),
                                  AppStatusBadge(
                                    label: plan.isActive ? 'ACTIVE' : 'DISABLED',
                                    tone: plan.isActive
                                        ? AppStatusTone.success
                                        : AppStatusTone.neutral,
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
              ),
            ],
          ),
        );
      },
    );
  }
}
