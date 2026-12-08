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
import 'package:hotel_management/features/admin/presentation/pages/admin_hotel_operations_page.dart';

class AdminHotelsPage extends StatefulWidget {
  const AdminHotelsPage({super.key});

  @override
  State<AdminHotelsPage> createState() => _AdminHotelsPageState();
}

class _AdminHotelsPageState extends State<AdminHotelsPage> {
  final _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    context.read<AdminDashboardCubit>().loadHotels();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _showRegisterDialog() async {
    final nameCtrl = TextEditingController();
    final slugCtrl = TextEditingController();
    final ownerCtrl = TextEditingController();
    final emailCtrl = TextEditingController();
    final vendorEmailCtrl = TextEditingController();
    final vendorPassCtrl = TextEditingController();
    final cubit = context.read<AdminDashboardCubit>();

    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Register New Hotel'),
        content: SizedBox(
          width: 420,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                AppTextField(controller: nameCtrl, label: 'Hotel Name'),
                const SizedBox(height: AppSpacing.sm),
                AppTextField(
                  controller: slugCtrl,
                  label: 'Hotel Slug (e.g. grand-hotel)',
                ),
                const SizedBox(height: AppSpacing.sm),
                AppTextField(controller: ownerCtrl, label: 'Owner Name'),
                const SizedBox(height: AppSpacing.sm),
                AppTextField(controller: emailCtrl, label: 'Owner Email'),
                const SizedBox(height: AppSpacing.sm),
                AppTextField(
                  controller: vendorEmailCtrl,
                  label: 'Primary Vendor Login Email',
                ),
                const SizedBox(height: AppSpacing.sm),
                AppTextField(
                  controller: vendorPassCtrl,
                  label: 'Vendor Initial Password',
                  isPassword: true,
                ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cancel'),
          ),
          AppButton(
            label: 'Register',
            fullWidth: false,
            onPressed: () async {
              final ok = await cubit.registerHotel({
                'name': nameCtrl.text.trim(),
                'slug': slugCtrl.text.trim(),
                'ownerName': ownerCtrl.text.trim(),
                'ownerEmail': emailCtrl.text.trim(),
                if (vendorEmailCtrl.text.trim().isNotEmpty)
                  'vendorUser': {
                    'email': vendorEmailCtrl.text.trim(),
                    'password': vendorPassCtrl.text,
                    'fullName': ownerCtrl.text.trim().isNotEmpty
                        ? ownerCtrl.text.trim()
                        : nameCtrl.text.trim(),
                  },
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
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Expanded(
                    child: AppTextField(
                      controller: _searchController,
                      label: 'Search hotels by name, slug, or code',
                      prefixIcon: Icons.search,
                      onFieldSubmitted: (val) =>
                          context.read<AdminDashboardCubit>().loadHotels(
                            search: val,
                          ),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  AppButton(
                    label: 'Register Hotel',
                    icon: Icons.add_business_outlined,
                    fullWidth: false,
                    onPressed: _showRegisterDialog,
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.md),
              Expanded(
                child: state.isLoading && state.hotels.isEmpty
                    ? const AppLoadingIndicator(message: 'Loading hotels...')
                    : state.errorMessage != null && state.hotels.isEmpty
                    ? AppEmptyState(
                        icon: Icons.error_outline,
                        title: 'Failed to load hotels',
                        message: state.errorMessage!,
                        actionLabel: 'Retry',
                        onAction: () =>
                            context.read<AdminDashboardCubit>().loadHotels(),
                      )
                    : state.hotels.isEmpty
                    ? const AppEmptyState(
                        icon: Icons.apartment_outlined,
                        title: 'No hotels registered',
                        message:
                            'Register your first hotel tenant to get started.',
                      )
                    : ListView.separated(
                        itemCount: state.hotels.length,
                        separatorBuilder: (_, _) =>
                            const SizedBox(height: AppSpacing.sm),
                        itemBuilder: (context, index) {
                          final hotel = state.hotels[index];
                          final isSuspended = hotel.status == 'SUSPENDED';
                          return AppCard(
                            onTap: () {
                              Navigator.of(context).push(
                                MaterialPageRoute<void>(
                                  builder: (_) =>
                                      AdminHotelOperationsPage(hotel: hotel),
                                ),
                              );
                            },
                            child: ListTile(
                              title: Text(
                                '${hotel.name} (${hotel.hotelCode})',
                                style: textTheme.titleSmall,
                              ),
                              subtitle: Text(
                                '${hotel.slug} • ${hotel.city ?? 'N/A'} • ${hotel.currency}',
                              ),
                              trailing: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  IconButton(
                                    icon: const Icon(Icons.open_in_new),
                                    tooltip: 'Inspect Orders, Tables & QR',
                                    onPressed: () {
                                      Navigator.of(context).push(
                                        MaterialPageRoute<void>(
                                          builder: (_) =>
                                              AdminHotelOperationsPage(
                                            hotel: hotel,
                                          ),
                                        ),
                                      );
                                    },
                                  ),
                                  AppStatusBadge(
                                    label: hotel.status,
                                    tone: hotel.status == 'ACTIVE'
                                        ? AppStatusTone.success
                                        : isSuspended
                                        ? AppStatusTone.error
                                        : AppStatusTone.warning,
                                  ),
                                  const SizedBox(width: AppSpacing.xs),
                                  PopupMenuButton<String>(
                                    onSelected: (status) => context
                                        .read<AdminDashboardCubit>()
                                        .updateHotelStatus(hotel.id, status),
                                    itemBuilder: (_) => const [
                                      PopupMenuItem(
                                        value: 'ACTIVE',
                                        child: Text('Activate'),
                                      ),
                                      PopupMenuItem(
                                        value: 'INACTIVE',
                                        child: Text('Deactivate'),
                                      ),
                                      PopupMenuItem(
                                        value: 'SUSPENDED',
                                        child: Text('Suspend'),
                                      ),
                                    ],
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
