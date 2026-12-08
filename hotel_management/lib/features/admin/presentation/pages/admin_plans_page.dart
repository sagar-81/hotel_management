import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:hotel_management/core/theme/app_spacing.dart';
import 'package:hotel_management/core/widgets/app_button.dart';
import 'package:hotel_management/core/widgets/app_card.dart';
import 'package:hotel_management/core/widgets/app_loading_indicator.dart';
import 'package:hotel_management/core/widgets/app_state_view.dart';
import 'package:hotel_management/core/widgets/app_status_badge.dart';
import 'package:hotel_management/core/widgets/app_text_field.dart';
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

  Future<void> _showCreatePlanDialog() async {
    final nameCtrl = TextEditingController();
    final codeCtrl = TextEditingController();
    final priceCtrl = TextEditingController(text: '29.00');
    final cubit = context.read<AdminDashboardCubit>();

    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Create Subscription Plan'),
        content: SizedBox(
          width: 380,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              AppTextField(controller: nameCtrl, label: 'Plan Name'),
              const SizedBox(height: AppSpacing.sm),
              AppTextField(
                controller: codeCtrl,
                label: 'Plan Code (e.g. GROWTH)',
              ),
              const SizedBox(height: AppSpacing.sm),
              AppTextField(controller: priceCtrl, label: 'Monthly Price'),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cancel'),
          ),
          AppButton(
            label: 'Create',
            fullWidth: false,
            onPressed: () async {
              final ok = await cubit.createPlan({
                'name': nameCtrl.text.trim(),
                'code': codeCtrl.text.trim().toUpperCase(),
                'planType': priceCtrl.text.trim() == '0.00' ? 'FREE' : 'PAID',
                'monthlyPrice': priceCtrl.text.trim(),
                'yearlyPrice': priceCtrl.text.trim(),
              });
              if (ok && ctx.mounted) {
                Navigator.of(ctx).pop();
              }
            },
          ),
        ],
      ),
    );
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
                                '${plan.planType} • \$${plan.monthlyPrice}/mo • ${plan.maxMenuItems} items • ${plan.maxTables} tables',
                              ),
                              trailing: AppStatusBadge(
                                label: plan.isActive ? 'ACTIVE' : 'DISABLED',
                                tone: plan.isActive
                                    ? AppStatusTone.success
                                    : AppStatusTone.neutral,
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
