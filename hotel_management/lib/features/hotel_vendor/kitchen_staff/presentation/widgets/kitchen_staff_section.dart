import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:hotel_management/app/di/injection_container.dart';
import 'package:hotel_management/core/network/api_client.dart';
import 'package:hotel_management/core/theme/app_colors.dart';
import 'package:hotel_management/core/theme/app_spacing.dart';
import 'package:hotel_management/core/utils/input_validators.dart';
import 'package:hotel_management/core/widgets/app_card.dart';
import 'package:hotel_management/core/widgets/app_dialog.dart';
import 'package:hotel_management/core/widgets/app_text_field.dart';
import 'package:hotel_management/features/hotel_vendor/kitchen_staff/data/models/kitchen_staff_member.dart';
import 'package:hotel_management/features/hotel_vendor/kitchen_staff/presentation/bloc/vendor_kitchen_staff_cubit.dart';

/// Kitchen staff manager (Name + 10-digit WhatsApp mobile, no photo needed)
/// so hotels without a thermal printer can send KOT orders directly to cooks.
class KitchenStaffSection extends StatelessWidget {
  const KitchenStaffSection({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider<VendorKitchenStaffCubit>(
      create: (_) => VendorKitchenStaffCubit(api: sl<ApiClient>())..loadStaff(),
      child: const _KitchenStaffCardView(),
    );
  }
}

class _KitchenStaffCardView extends StatelessWidget {
  const _KitchenStaffCardView();

  Future<void> _showStaffDialog(
    BuildContext context, {
    KitchenStaffMember? existing,
  }) async {
    final cubit = context.read<VendorKitchenStaffCubit>();
    final nameCtrl = TextEditingController(text: existing?.name ?? '');
    final phoneCtrl = TextEditingController(text: existing?.phone ?? '');
    String selectedRole = existing?.roleLabel ?? 'Kitchen Chef';
    String? dialogError;
    bool saving = false;

    const roles = [
      'Kitchen Chef',
      'Starter Section',
      'Main Course',
      'Tandoor / Roti',
      'Counter / Beverage',
    ];

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: Text(
            existing == null ? 'Add Kitchen Staff' : 'Edit Kitchen Staff',
          ),
          content: SizedBox(
            width: 380,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (dialogError != null) ...[
                    Text(
                      dialogError!,
                      style: TextStyle(
                        color: Theme.of(ctx).colorScheme.error,
                        fontSize: 13,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xs),
                  ],
                  AppTextField(
                    controller: nameCtrl,
                    label: 'Cook / Staff Name *',
                    prefixIcon: Icons.person_outline,
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  AppTextField(
                    controller: phoneCtrl,
                    label: 'WhatsApp Mobile Number (10 digits) *',
                    prefixIcon: Icons.phone_outlined,
                    keyboardType: TextInputType.phone,
                    inputFormatters: AppInputValidators.phoneFormatters,
                    maxLength: 10,
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  DropdownButtonFormField<String>(
                    initialValue: roles.contains(selectedRole)
                        ? selectedRole
                        : roles.first,
                    decoration: const InputDecoration(
                      labelText: 'Kitchen Section / Role',
                      border: OutlineInputBorder(),
                    ),
                    items: roles
                        .map((r) => DropdownMenuItem(value: r, child: Text(r)))
                        .toList(),
                    onChanged: (v) {
                      if (v != null) {
                        setDialogState(() => selectedRole = v);
                      }
                    },
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: saving ? null : () => Navigator.of(ctx).pop(),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: saving
                  ? null
                  : () async {
                      final name = nameCtrl.text.trim();
                      final phone = phoneCtrl.text.trim();
                      if (name.length < 2) {
                        setDialogState(
                          () => dialogError = 'Enter staff name (min 2 chars).',
                        );
                        return;
                      }
                      if (!AppInputValidators.isValidPhone10(phone)) {
                        setDialogState(
                          () => dialogError =
                              'Enter valid 10-digit WhatsApp mobile number.',
                        );
                        return;
                      }
                      setDialogState(() {
                        saving = true;
                        dialogError = null;
                      });
                      final ok = existing == null
                          ? await cubit.addStaff(
                              name: name,
                              phone: phone,
                              roleLabel: selectedRole,
                            )
                          : await cubit.updateStaff(
                              id: existing.id,
                              name: name,
                              phone: phone,
                              roleLabel: selectedRole,
                            );
                      if (ctx.mounted && ok) {
                        Navigator.of(ctx).pop();
                      } else if (ctx.mounted) {
                        setDialogState(() => saving = false);
                      }
                    },
              child: Text(saving ? 'Saving...' : 'Save'),
            ),
          ],
        ),
      ),
    );
    nameCtrl.dispose();
    phoneCtrl.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return BlocConsumer<VendorKitchenStaffCubit, VendorKitchenStaffState>(
      listenWhen: (prev, curr) => prev.snackId != curr.snackId,
      listener: (context, state) {
        if (state.snackMessage != null && state.snackMessage!.isNotEmpty) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(state.snackMessage!),
              backgroundColor: state.snackIsError
                  ? AppColors.error
                  : AppColors.success,
            ),
          );
        }
      },
      builder: (context, state) {
        final cubit = context.read<VendorKitchenStaffCubit>();
        return AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Kitchen Staff (WhatsApp KOT)',
                          style: textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Add kitchen cooks (Name + Mobile) to send orders directly to WhatsApp if you do not have a printer.',
                          style: textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                  FilledButton.icon(
                    onPressed: () => _showStaffDialog(context),
                    icon: const Icon(Icons.person_add_alt_1_outlined, size: 18),
                    label: const Text('Add Staff'),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.sm),
              if (state.isLoading)
                const Padding(
                  padding: EdgeInsets.all(AppSpacing.md),
                  child: Center(child: CircularProgressIndicator()),
                )
              else if (state.staff.isEmpty)
                const Text(
                  'No kitchen staff added yet. Tap "Add Staff" to add your cooks.',
                )
              else
                ...state.staff.map(
                  (m) => ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: CircleAvatar(
                      backgroundColor: AppColors.primaryContainer,
                      child: Text(
                        m.name.isNotEmpty ? m.name[0].toUpperCase() : 'K',
                        style: const TextStyle(
                          color: AppColors.primary,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    title: Text(
                      '${m.name} • ${m.phone}',
                      style: textTheme.titleSmall,
                    ),
                    subtitle: Text(m.roleLabel),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          icon: const Icon(Icons.edit_outlined, size: 20),
                          tooltip: 'Edit Staff',
                          onPressed: () =>
                              _showStaffDialog(context, existing: m),
                        ),
                        IconButton(
                          icon: Icon(
                            Icons.delete_outline,
                            size: 20,
                            color: Theme.of(context).colorScheme.error,
                          ),
                          tooltip: 'Remove Staff',
                          onPressed: () async {
                            final confirmed = await AppDialog.showConfirmation(
                              context,
                              title: 'Remove Kitchen Staff',
                              message: 'Remove ${m.name} (${m.phone})?',
                              confirmLabel: 'Remove',
                              isDestructive: true,
                            );
                            if (confirmed) {
                              await cubit.deleteStaff(m);
                            }
                          },
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}
