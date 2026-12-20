import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:hotel_management/core/theme/app_spacing.dart';
import 'package:hotel_management/core/utils/input_validators.dart';
import 'package:hotel_management/core/widgets/app_button.dart';
import 'package:hotel_management/core/widgets/app_card.dart';
import 'package:hotel_management/core/widgets/app_dialog.dart';
import 'package:hotel_management/core/widgets/app_loading_indicator.dart';
import 'package:hotel_management/core/widgets/app_state_view.dart';
import 'package:hotel_management/core/widgets/app_status_badge.dart';
import 'package:hotel_management/core/widgets/app_svg_icon.dart';
import 'package:hotel_management/core/widgets/app_text_field.dart';
import 'package:hotel_management/core/widgets/multi_image_picker_section.dart';
import 'package:hotel_management/features/admin/data/models/admin_models.dart';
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
    final addressCtrl = TextEditingController();
    final phoneCtrl = TextEditingController();
    final ownerCtrl = TextEditingController();
    final emailCtrl = TextEditingController();
    final vendorEmailCtrl = TextEditingController();
    final vendorPassCtrl = TextEditingController();
    final cubit = context.read<AdminDashboardCubit>();
    List<String> logoImages = [];
    List<String> bannerImages = [];
    List<String> selectedImages = [];
    String? dialogError;
    bool submitting = false;

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: const Text('Register New Hotel'),
          content: SizedBox(
            width: 420,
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
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(
                            Icons.error_outline,
                            size: 18,
                            color: Theme.of(ctx).colorScheme.error,
                          ),
                          const SizedBox(width: AppSpacing.xs),
                          Expanded(
                            child: Text(
                              dialogError!,
                              style: TextStyle(
                                color: Theme.of(ctx).colorScheme.onErrorContainer,
                                fontSize: 13,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: AppSpacing.sm),
                  ],
                  AppTextField(controller: nameCtrl, label: 'Hotel Name *'),
                  const SizedBox(height: AppSpacing.sm),
                  AppTextField(
                    controller: slugCtrl,
                    label: 'Hotel Slug * (e.g. grand-hotel)',
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  AppTextField(
                    controller: addressCtrl,
                    label: 'Full Hotel Address *',
                    maxLines: 2,
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  AppTextField(
                    controller: phoneCtrl,
                    label: 'Hotel Contact Phone (10 digits)',
                    keyboardType: TextInputType.phone,
                    inputFormatters: AppInputValidators.phoneFormatters,
                    maxLength: 10,
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  MultiImagePickerSection(
                    images: logoImages,
                    maxImages: 1,
                    uploadEndpoint: '/admin/uploads/image',
                    title: 'Hotel Logo',
                    addButtonLabel: 'Upload Logo',
                    previewWidth: 72,
                    previewHeight: 72,
                    onChanged: (next) =>
                        setDialogState(() => logoImages = next),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  MultiImagePickerSection(
                    images: bannerImages,
                    maxImages: 1,
                    uploadEndpoint: '/admin/uploads/image',
                    title: 'Hotel Banner (Cover Photo)',
                    addButtonLabel: 'Upload Banner',
                    previewWidth: 164,
                    previewHeight: 76,
                    onChanged: (next) =>
                        setDialogState(() => bannerImages = next),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  MultiImagePickerSection(
                    images: selectedImages,
                    uploadEndpoint: '/admin/uploads/image',
                    title: 'Hotel Gallery Photos (up to 5)',
                    onChanged: (next) =>
                        setDialogState(() => selectedImages = next),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  AppTextField(controller: ownerCtrl, label: 'Owner Name *'),
                  const SizedBox(height: AppSpacing.sm),
                  AppTextField(
                    controller: emailCtrl,
                    label: 'Owner Email *',
                    keyboardType: TextInputType.emailAddress,
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  AppTextField(
                    controller: vendorEmailCtrl,
                    label: 'Primary Vendor Login Email',
                    keyboardType: TextInputType.emailAddress,
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  AppTextField(
                    controller: vendorPassCtrl,
                    label: 'Vendor Initial Password (min 8 chars)',
                    isPassword: true,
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
              label: submitting ? 'Registering...' : 'Register',
              fullWidth: false,
              onPressed: submitting
                  ? null
                  : () async {
                      final name = nameCtrl.text.trim();
                      final slug = slugCtrl.text.trim().toLowerCase();
                      final owner = ownerCtrl.text.trim();
                      final ownerEmail = emailCtrl.text.trim();
                      final vendorEmail = vendorEmailCtrl.text.trim();
                      final vendorPass = vendorPassCtrl.text;

                      if (name.length < 2) {
                        setDialogState(
                          () => dialogError = 'Hotel Name must be at least 2 characters.',
                        );
                        return;
                      }
                      if (slug.length < 2 || !RegExp(r'^[a-z0-9-]+$').hasMatch(slug)) {
                        setDialogState(
                          () => dialogError =
                              'Hotel Slug must contain only lowercase letters, numbers, and hyphens.',
                        );
                        return;
                      }
                      if (owner.length < 2) {
                        setDialogState(
                          () => dialogError = 'Owner Name is required.',
                        );
                        return;
                      }
                      if (!AppInputValidators.isValidEmail(ownerEmail)) {
                        setDialogState(
                          () => dialogError = 'Please enter a valid Owner Email.',
                        );
                        return;
                      }
                      if (vendorEmail.isNotEmpty) {
                        if (!AppInputValidators.isValidEmail(vendorEmail)) {
                          setDialogState(
                            () => dialogError = 'Please enter a valid Vendor Login Email.',
                          );
                          return;
                        }
                        if (vendorPass.length < 8) {
                          setDialogState(
                            () => dialogError =
                                'Vendor Password must be at least 8 characters.',
                          );
                          return;
                        }
                      }

                      final address = addressCtrl.text.trim();
                      if (address.length < 4) {
                        setDialogState(
                          () => dialogError = 'Please enter a valid Hotel Address.',
                        );
                        return;
                      }
                      setDialogState(() {
                        submitting = true;
                        dialogError = null;
                      });

                      final ok = await cubit.registerHotel({
                        'name': name,
                        'slug': slug,
                        'address': address,
                        if (phoneCtrl.text.trim().isNotEmpty)
                          'phone': phoneCtrl.text.trim(),
                        if (logoImages.isNotEmpty) 'logoUrl': logoImages.first,
                        if (bannerImages.isNotEmpty)
                          'coverImageUrl': bannerImages.first,
                        if (selectedImages.isNotEmpty) 'images': selectedImages,
                        'ownerName': owner,
                        'ownerEmail': ownerEmail,
                        if (vendorEmail.isNotEmpty)
                          'vendorUser': {
                            'email': vendorEmail,
                            'password': vendorPass,
                            'fullName': owner,
                          },
                      });
                      if (!ctx.mounted) return;
                      if (ok) {
                        Navigator.of(ctx).pop();
                        if (mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text('Hotel "$name" registered successfully.'),
                            ),
                          );
                        }
                      } else {
                        setDialogState(() {
                          submitting = false;
                          dialogError =
                              cubit.state.errorMessage ?? 'Failed to register hotel.';
                        });
                      }
                    },
            ),
          ],
        ),
      ),
    );
    nameCtrl.dispose();
    slugCtrl.dispose();
    addressCtrl.dispose();
    phoneCtrl.dispose();
    ownerCtrl.dispose();
    emailCtrl.dispose();
    vendorEmailCtrl.dispose();
    vendorPassCtrl.dispose();
  }

  Future<void> _showEditHotelDialog(AdminHotelItem hotel) async {
    final nameCtrl = TextEditingController(text: hotel.name);
    final addressCtrl = TextEditingController(text: hotel.address ?? '');
    final phoneCtrl = TextEditingController(text: hotel.phone ?? '');
    final ownerCtrl = TextEditingController(text: hotel.ownerName);
    final emailCtrl = TextEditingController(text: hotel.ownerEmail);
    final cityCtrl = TextEditingController(text: hotel.city ?? '');
    final stateCtrl = TextEditingController(text: hotel.state ?? '');
    final cubit = context.read<AdminDashboardCubit>();
    List<String> logoImages =
        hotel.logoUrl != null && hotel.logoUrl!.isNotEmpty
        ? [hotel.logoUrl!]
        : [];
    List<String> bannerImages =
        hotel.coverImageUrl != null && hotel.coverImageUrl!.isNotEmpty
        ? [hotel.coverImageUrl!]
        : [];
    List<String> selectedImages = List<String>.from(hotel.images);
    String? dialogError;
    bool submitting = false;

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: Text('Edit Hotel — ${hotel.hotelCode}'),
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
                  AppTextField(controller: nameCtrl, label: 'Hotel Name *'),
                  const SizedBox(height: AppSpacing.sm),
                  AppTextField(
                    controller: addressCtrl,
                    label: 'Hotel Address',
                    maxLines: 2,
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  AppTextField(
                    controller: phoneCtrl,
                    label: 'Hotel Contact Phone (10 digits)',
                    keyboardType: TextInputType.phone,
                    inputFormatters: AppInputValidators.phoneFormatters,
                    maxLength: 10,
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  MultiImagePickerSection(
                    images: logoImages,
                    maxImages: 1,
                    uploadEndpoint: '/admin/uploads/image',
                    title: 'Hotel Logo',
                    addButtonLabel: 'Upload Logo',
                    previewWidth: 72,
                    previewHeight: 72,
                    onChanged: (next) =>
                        setDialogState(() => logoImages = next),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  MultiImagePickerSection(
                    images: bannerImages,
                    maxImages: 1,
                    uploadEndpoint: '/admin/uploads/image',
                    title: 'Hotel Banner (Cover Photo)',
                    addButtonLabel: 'Upload Banner',
                    previewWidth: 164,
                    previewHeight: 76,
                    onChanged: (next) =>
                        setDialogState(() => bannerImages = next),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  MultiImagePickerSection(
                    images: selectedImages,
                    uploadEndpoint: '/admin/uploads/image',
                    title: 'Hotel Gallery Photos (up to 5)',
                    onChanged: (next) =>
                        setDialogState(() => selectedImages = next),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  AppTextField(controller: ownerCtrl, label: 'Owner Name *'),
                  const SizedBox(height: AppSpacing.sm),
                  AppTextField(
                    controller: emailCtrl,
                    label: 'Owner Email *',
                    keyboardType: TextInputType.emailAddress,
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  AppTextField(controller: cityCtrl, label: 'City'),
                  const SizedBox(height: AppSpacing.sm),
                  AppTextField(controller: stateCtrl, label: 'State'),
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
              label: submitting ? 'Saving...' : 'Update',
              fullWidth: false,
              onPressed: submitting
                  ? null
                  : () async {
                      if (nameCtrl.text.trim().length < 2) {
                        setDialogState(
                          () => dialogError = 'Hotel Name is required.',
                        );
                        return;
                      }
                      if (!AppInputValidators.isValidEmail(emailCtrl.text)) {
                        setDialogState(
                          () => dialogError = 'Enter a valid Owner Email.',
                        );
                        return;
                      }
                      setDialogState(() {
                        submitting = true;
                        dialogError = null;
                      });
                      final ok = await cubit.updateHotel(hotel.id, {
                        'name': nameCtrl.text.trim(),
                        'address': addressCtrl.text.trim(),
                        'phone': phoneCtrl.text.trim().isEmpty
                            ? null
                            : phoneCtrl.text.trim(),
                        'logoUrl': logoImages.isNotEmpty
                            ? logoImages.first
                            : null,
                        'coverImageUrl': bannerImages.isNotEmpty
                            ? bannerImages.first
                            : null,
                        'images': selectedImages,
                        'ownerName': ownerCtrl.text.trim(),
                        'ownerEmail': emailCtrl.text.trim(),
                        if (cityCtrl.text.trim().isNotEmpty)
                          'city': cityCtrl.text.trim(),
                        if (stateCtrl.text.trim().isNotEmpty)
                          'state': stateCtrl.text.trim(),
                      });
                      if (!ctx.mounted) return;
                      if (ok) {
                        Navigator.of(ctx).pop();
                      } else {
                        setDialogState(() {
                          submitting = false;
                          dialogError =
                              cubit.state.errorMessage ?? 'Update failed.';
                        });
                      }
                    },
            ),
          ],
        ),
      ),
    );
    nameCtrl.dispose();
    addressCtrl.dispose();
    phoneCtrl.dispose();
    ownerCtrl.dispose();
    emailCtrl.dispose();
    cityCtrl.dispose();
    stateCtrl.dispose();
  }

  Future<void> _confirmDeleteHotel(AdminHotelItem hotel) async {
    final cubit = context.read<AdminDashboardCubit>();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Hotel Permanently?'),
        content: Text(
          'This will permanently delete "${hotel.name}" (${hotel.hotelCode}), '
          'all its vendor users, tables, QR codes, menu items, orders, and payments. '
          'This action cannot be undone.',
        ),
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
            child: const Text('Delete Everything'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    final ok = await cubit.deleteHotel(hotel.id);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          ok
              ? 'Deleted "${hotel.name}" and its users.'
              : 'Failed to delete "${hotel.name}".',
        ),
      ),
    );
  }

  Future<void> _showUsersDialog() async {
    final cubit = context.read<AdminDashboardCubit>();
    final searchCtrl = TextEditingController();
    String? roleFilter;
    List<Map<String, dynamic>> users = await cubit.fetchUsers();
    if (!mounted) {
      searchCtrl.dispose();
      return;
    }

    await showDialog<void>(
      context: context,
      builder: (ctx) {
        bool loading = false;
        return StatefulBuilder(
          builder: (ctx, setDialogState) {
            Future<void> reload() async {
              setDialogState(() => loading = true);
              try {
                users = await cubit.fetchUsers(
                  role: roleFilter,
                  search: searchCtrl.text,
                );
              } finally {
                if (ctx.mounted) {
                  setDialogState(() => loading = false);
                }
              }
            }

            return AlertDialog(
              title: const Text('Manage Users'),
              content: SizedBox(
                width: 540,
                height: 440,
                child: Column(
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: AppTextField(
                            controller: searchCtrl,
                            label: 'Search email, name, or phone',
                            prefixIcon: Icons.search,
                            onFieldSubmitted: (_) => reload(),
                          ),
                        ),
                        const SizedBox(width: AppSpacing.sm),
                        DropdownButton<String?>(
                          value: roleFilter,
                          hint: const Text('All Roles'),
                          items: const [
                            DropdownMenuItem(value: null, child: Text('All')),
                            DropdownMenuItem(
                              value: 'VENDOR',
                              child: Text('Vendor'),
                            ),
                            DropdownMenuItem(
                              value: 'CUSTOMER',
                              child: Text('Customer'),
                            ),
                            DropdownMenuItem(
                              value: 'ADMIN',
                              child: Text('Admin'),
                            ),
                          ],
                          onChanged: (val) {
                            roleFilter = val;
                            reload();
                          },
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    Expanded(
                      child: loading
                          ? const AppLoadingIndicator(message: 'Loading users...')
                          : users.isEmpty
                          ? const Center(child: Text('No users found.'))
                          : ListView.separated(
                              itemCount: users.length,
                              separatorBuilder: (_, _) =>
                                  const Divider(height: 1),
                              itemBuilder: (context, index) {
                                final u = users[index];
                                final id = u['id']?.toString() ?? '';
                                final email = u['email']?.toString() ?? '-';
                                final name = u['fullName']?.toString() ?? '';
                                final phone = u['phone']?.toString() ?? '';
                                final role = u['role']?.toString() ?? '';
                                return ListTile(
                                  dense: true,
                                  title: Text(
                                    name.isNotEmpty ? '$name ($role)' : role,
                                  ),
                                  subtitle: Text(
                                    [email, if (phone.isNotEmpty) phone]
                                        .join(' • '),
                                  ),
                                  trailing: AppSvgIconButton(
                                    assetPath: AppSvgAssets.delete,
                                    size: 28,
                                    tooltip: 'Delete User',
                                    onPressed: () async {
                                      final ok = await cubit.deleteUser(id);
                                      if (!ctx.mounted) return;
                                      if (ok) {
                                        await reload();
                                      } else {
                                        ScaffoldMessenger.of(ctx).showSnackBar(
                                          SnackBar(
                                            content: Text(
                                              cubit.state.errorMessage ??
                                                  'Cannot delete user',
                                            ),
                                          ),
                                        );
                                      }
                                    },
                                  ),
                                );
                              },
                            ),
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(ctx).pop(),
                  child: const Text('Close'),
                ),
              ],
            );
          },
        );
      },
    );
    searchCtrl.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return BlocConsumer<AdminDashboardCubit, AdminDashboardState>(
      listenWhen: (prev, curr) =>
          curr.errorMessage != null && prev.errorMessage != curr.errorMessage,
      listener: (context, state) {
        if (state.hotels.isNotEmpty && state.errorMessage != null) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(state.errorMessage!),
              backgroundColor: Theme.of(context).colorScheme.error,
            ),
          );
        }
      },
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
                    label: 'Manage Users',
                    icon: Icons.people_outline,
                    variant: AppButtonVariant.secondary,
                    fullWidth: false,
                    onPressed: _showUsersDialog,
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
                    : LayoutBuilder(
                        builder: (context, constraints) {
                          final width = constraints.maxWidth;
                          final cols = width >= 1260
                              ? 4
                              : width >= 900
                              ? 3
                              : width >= 540
                              ? 2
                              : 1;
                          return GridView.builder(
                            gridDelegate:
                                SliverGridDelegateWithFixedCrossAxisCount(
                                  crossAxisCount: cols,
                                  crossAxisSpacing: AppSpacing.sm,
                                  mainAxisSpacing: AppSpacing.sm,
                                  mainAxisExtent: 318,
                                ),
                            itemCount: state.hotels.length,
                            itemBuilder: (context, index) {
                              final hotel = state.hotels[index];
                              final isSuspended = hotel.status == 'SUSPENDED';
                              final galleryCount = hotel.allGalleryPhotos.length;
                              final coverImg =
                                  (hotel.coverImageUrl != null &&
                                      hotel.coverImageUrl!.isNotEmpty)
                                  ? hotel.coverImageUrl
                                  : (hotel.images.isNotEmpty
                                        ? hotel.images.first
                                        : null);
                              return AppCard(
                                padding: EdgeInsets.zero,
                                onTap: () {
                                  Navigator.of(context).push(
                                    MaterialPageRoute<void>(
                                      builder: (_) =>
                                          AdminHotelOperationsPage(hotel: hotel),
                                    ),
                                  );
                                },
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.stretch,
                                  children: [
                                    Stack(
                                      children: [
                                        ClipRRect(
                                          borderRadius: const BorderRadius.vertical(
                                            top: Radius.circular(16),
                                          ),
                                          child: coverImg != null &&
                                                  coverImg.isNotEmpty
                                              ? Image.network(
                                                  coverImg,
                                                  height: 128,
                                                  width: double.infinity,
                                                  fit: BoxFit.cover,
                                                  errorBuilder: (_, _, _) =>
                                                      Container(
                                                    height: 128,
                                                    color: Colors.blue.shade50,
                                                    child: const Icon(
                                                      Icons.apartment_rounded,
                                                      size: 42,
                                                      color: Colors.blueAccent,
                                                    ),
                                                  ),
                                                )
                                              : Container(
                                                  height: 128,
                                                  color: Colors.blue.shade50,
                                                  child: const Center(
                                                    child: Icon(
                                                      Icons.apartment_rounded,
                                                      size: 42,
                                                      color: Colors.blueAccent,
                                                    ),
                                                  ),
                                                ),
                                        ),
                                        Positioned(
                                          top: 8,
                                          left: 8,
                                          child: AppStatusBadge(
                                            label: hotel.status,
                                            tone: hotel.status == 'ACTIVE'
                                                ? AppStatusTone.success
                                                : isSuspended
                                                ? AppStatusTone.error
                                                : AppStatusTone.warning,
                                          ),
                                        ),
                                        if (hotel.logoUrl != null &&
                                            hotel.logoUrl!.isNotEmpty)
                                          Positioned(
                                            bottom: 8,
                                            left: 8,
                                            child: Container(
                                              width: 38,
                                              height: 38,
                                              decoration: BoxDecoration(
                                                color: Colors.white,
                                                borderRadius:
                                                    BorderRadius.circular(10),
                                                border: Border.all(
                                                  color: Colors.white,
                                                  width: 2,
                                                ),
                                                boxShadow: const [
                                                  BoxShadow(
                                                    color: Colors.black26,
                                                    blurRadius: 6,
                                                  ),
                                                ],
                                              ),
                                              clipBehavior: Clip.antiAlias,
                                              child: Image.network(
                                                hotel.logoUrl!,
                                                fit: BoxFit.cover,
                                                errorBuilder: (_, _, _) =>
                                                    const Icon(
                                                      Icons.hotel_rounded,
                                                      size: 20,
                                                    ),
                                              ),
                                            ),
                                          ),
                                        if (galleryCount > 1)
                                          Positioned(
                                            bottom: 8,
                                            right: 8,
                                            child: Container(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                horizontal: 8,
                                                vertical: 3,
                                              ),
                                              decoration: BoxDecoration(
                                                color: Colors.black87,
                                                borderRadius:
                                                    BorderRadius.circular(12),
                                              ),
                                              child: Text(
                                                '$galleryCount photos',
                                                style: const TextStyle(
                                                  color: Colors.white,
                                                  fontSize: 11,
                                                  fontWeight: FontWeight.w600,
                                                ),
                                              ),
                                            ),
                                          ),
                                      ],
                                    ),
                                    Expanded(
                                      child: Padding(
                                        padding: const EdgeInsets.all(12),
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              '${hotel.name} (${hotel.hotelCode})',
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: textTheme.titleSmall
                                                  ?.copyWith(
                                                fontWeight: FontWeight.w700,
                                              ),
                                            ),
                                            const SizedBox(height: 4),
                                            Text(
                                              hotel.address?.isNotEmpty == true
                                                  ? hotel.address!
                                                  : '${hotel.city ?? 'Address not set'} • ${hotel.slug}',
                                              maxLines: 2,
                                              overflow: TextOverflow.ellipsis,
                                              style: textTheme.bodySmall,
                                            ),
                                            if (hotel.ownerName != null &&
                                                hotel.ownerName!.isNotEmpty) ...[
                                              const SizedBox(height: 4),
                                              Text(
                                                'Owner: ${hotel.ownerName}',
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: textTheme.bodySmall,
                                              ),
                                            ],
                                            const Spacer(),
                                            Align(
                                              alignment: Alignment.centerRight,
                                              child: FittedBox(
                                                fit: BoxFit.scaleDown,
                                                child: Row(
                                                  mainAxisAlignment:
                                                      MainAxisAlignment.end,
                                                  children: [
                                                AppSvgIconButton(
                                                  assetPath: AppSvgAssets.view,
                                                  size: 28,
                                                  tooltip:
                                                      'Inspect Orders, Tables & QR',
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
                                                const SizedBox(width: 4),
                                                AppSvgIconButton(
                                                  assetPath: AppSvgAssets.edit,
                                                  size: 28,
                                                  tooltip: 'Edit Hotel',
                                                  onPressed: () =>
                                                      _showEditHotelDialog(
                                                        hotel,
                                                      ),
                                                ),
                                                const SizedBox(width: 4),
                                                AppSvgIconButton(
                                                  assetPath: AppSvgAssets.delete,
                                                  size: 28,
                                                  tooltip: 'Delete Hotel & Users',
                                                  onPressed: () =>
                                                      _confirmDeleteHotel(
                                                        hotel,
                                                      ),
                                                ),
                                                PopupMenuButton<String>(
                                                  onSelected: (action) async {
                                                    if (action == 'DELETE') {
                                                      _confirmDeleteHotel(
                                                        hotel,
                                                      );
                                                    } else {
                                                      final cubit = context.read<
                                                          AdminDashboardCubit>();
                                                      if (action == 'SUSPENDED' ||
                                                          action == 'INACTIVE') {
                                                        final ok = await AppDialog
                                                            .showConfirmation(
                                                          context,
                                                          title: action ==
                                                                  'SUSPENDED'
                                                              ? 'Suspend Hotel?'
                                                              : 'Deactivate Hotel?',
                                                          message:
                                                              'Change "${hotel.name}" status to $action?',
                                                          confirmLabel:
                                                              action ==
                                                                      'SUSPENDED'
                                                                  ? 'Suspend'
                                                                  : 'Deactivate',
                                                          isDestructive: true,
                                                          icon: Icons
                                                              .warning_amber_rounded,
                                                        );
                                                        if (!ok || !mounted) {
                                                          return;
                                                        }
                                                      }
                                                      cubit.updateHotelStatus(
                                                        hotel.id,
                                                        action,
                                                      );
                                                    }
                                                  },
                                                  itemBuilder: (ctx) => [
                                                    const PopupMenuItem(
                                                      value: 'ACTIVE',
                                                      child: Text('Activate'),
                                                    ),
                                                    const PopupMenuItem(
                                                      value: 'INACTIVE',
                                                      child: Text('Deactivate'),
                                                    ),
                                                    const PopupMenuItem(
                                                      value: 'SUSPENDED',
                                                      child: Text('Suspend'),
                                                    ),
                                                    const PopupMenuDivider(),
                                                    PopupMenuItem(
                                                      value: 'DELETE',
                                                      child: Text(
                                                        'Delete Hotel & Users',
                                                        style: TextStyle(
                                                          color: Theme.of(
                                                            ctx,
                                                          ).colorScheme.error,
                                                        ),
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                              ],
                                            ),
                                            ),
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
