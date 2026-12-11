import 'dart:async';
import 'package:flutter/material.dart';
import 'package:hotel_management/app/di/injection_container.dart';
import 'package:hotel_management/core/errors/exceptions.dart';
import 'package:hotel_management/core/network/api_client.dart';
import 'package:hotel_management/core/network/api_endpoints.dart';
import 'package:hotel_management/core/services/realtime_socket_service.dart';
import 'package:hotel_management/core/theme/app_spacing.dart';
import 'package:hotel_management/core/widgets/app_button.dart';
import 'package:hotel_management/core/widgets/app_card.dart';
import 'package:hotel_management/core/widgets/app_loading_indicator.dart';
import 'package:hotel_management/core/widgets/app_state_view.dart';
import 'package:hotel_management/core/widgets/app_status_badge.dart';
import 'package:hotel_management/core/widgets/app_text_field.dart';
import 'package:hotel_management/features/hotel_vendor/menu_products/presentation/pages/vendor_product_editor_page.dart';

/// Hotel Vendor Menu & Products management with Starter vs Lunch/Main Course selection.
class VendorMenuProductsPage extends StatefulWidget {
  const VendorMenuProductsPage({super.key});

  @override
  State<VendorMenuProductsPage> createState() => _VendorMenuProductsPageState();
}

class _VendorMenuProductsPageState extends State<VendorMenuProductsPage> {
  final ApiClient _api = sl<ApiClient>();

  bool _isLoading = true;
  String? _error;
  List<Map<String, dynamic>> _categories = [];
  List<Map<String, dynamic>> _products = [];
  String _courseFilter = 'ALL';
  StreamSubscription<Map<String, dynamic>>? _stockSub;

  @override
  void initState() {
    super.initState();
    RealtimeSocketService.connect();
    _stockSub = RealtimeSocketService.stockUpdates.listen((event) {
      final pid = event['productId']?.toString();
      if (pid == null || !mounted) return;
      final idx = _products.indexWhere((p) => p['id']?.toString() == pid);
      if (idx < 0) return;
      setState(() {
        final next = Map<String, dynamic>.from(_products[idx]);
        next['stockQuantity'] = event['stockQuantity'];
        next['isOutOfStock'] = event['isOutOfStock'] == true;
        next['isAvailable'] = event['isAvailable'] != false;
        _products[idx] = next;
      });
    });
    _loadData();
  }

  @override
  void dispose() {
    _stockSub?.cancel();
    super.dispose();
  }

  Future<void> _loadData() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final results = await Future.wait([
        _api.get<Map<String, dynamic>>(ApiEndpoints.vendorCategories),
        _api.get<Map<String, dynamic>>(ApiEndpoints.vendorMenuProducts),
      ]);
      if (!mounted) return;
      setState(() {
        _categories =
            (results[0].data?['data'] as List<dynamic>? ?? [])
                .cast<Map<String, dynamic>>();
        _products =
            (results[1].data?['data'] as List<dynamic>? ?? [])
                .cast<Map<String, dynamic>>();
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = formatErrorMessage(e);
        _isLoading = false;
      });
    }
  }

  Future<void> _showCreateCategoryDialog() async {
    final nameCtrl = TextEditingController();
    String? dialogError;
    bool submitting = false;
    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: const Text('Add Menu Category'),
          content: Column(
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
              AppTextField(
                controller: nameCtrl,
                label: 'Category Name (e.g. Starters, Lunch Specials)',
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: submitting ? null : () => Navigator.of(ctx).pop(),
              child: const Text('Cancel'),
            ),
            AppButton(
              label: submitting ? 'Creating...' : 'Create',
              fullWidth: false,
              onPressed: submitting
                  ? null
                  : () async {
                      final name = nameCtrl.text.trim();
                      if (name.isEmpty) {
                        setDialogState(
                          () => dialogError = 'Category name is required.',
                        );
                        return;
                      }
                      setDialogState(() {
                        submitting = true;
                        dialogError = null;
                      });
                      try {
                        await _api.post<Map<String, dynamic>>(
                          ApiEndpoints.vendorCategories,
                          data: {'name': name},
                        );
                        if (ctx.mounted) Navigator.of(ctx).pop();
                        await _loadData();
                      } catch (e) {
                        if (ctx.mounted) {
                          setDialogState(() {
                            submitting = false;
                            dialogError = formatErrorMessage(e);
                          });
                        }
                      }
                    },
            ),
          ],
        ),
      ),
    );
    nameCtrl.dispose();
  }

  Future<void> _openProductEditor({Map<String, dynamic>? product}) async {
    if (_categories.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Create a category first.')),
      );
      return;
    }

    final saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (_) => VendorProductEditorPage(
          categories: _categories,
          product: product,
        ),
      ),
    );
    if (saved == true) {
      await _loadData();
    }
  }

  Future<void> _confirmDeleteProduct(Map<String, dynamic> product) async {
    final name = product['name']?.toString() ?? 'Dish';
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Dish?'),
        content: Text('Are you sure you want to delete "$name"?'),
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
    if (confirmed != true || !mounted) return;
    try {
      await _api.delete<Map<String, dynamic>>(
        '${ApiEndpoints.vendorMenuProducts}/${product['id']}',
      );
      await _loadData();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Deleted "$name".')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(formatErrorMessage(e))),
        );
      }
    }
  }

  Future<void> _showAddProductDialog() => _openProductEditor();

  Future<void> _showManageCategoriesDialog() async {
    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: const Text('Manage Categories'),
          content: SizedBox(
            width: 420,
            height: 320,
            child: _categories.isEmpty
                ? const Center(child: Text('No categories yet.'))
                : ListView.separated(
                    itemCount: _categories.length,
                    separatorBuilder: (_, _) => const Divider(height: 1),
                    itemBuilder: (context, i) {
                      final cat = _categories[i];
                      final id = cat['id'].toString();
                      final name = cat['name']?.toString() ?? 'Category';
                      return ListTile(
                        dense: true,
                        title: Text(name),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            IconButton(
                              icon: const Icon(Icons.edit_outlined, size: 20),
                              tooltip: 'Rename Category',
                              onPressed: () async {
                                final ctrl = TextEditingController(text: name);
                                final saved = await showDialog<String>(
                                  context: ctx,
                                  builder: (c2) => AlertDialog(
                                    title: const Text('Edit Category'),
                                    content: AppTextField(
                                      controller: ctrl,
                                      label: 'Category Name *',
                                    ),
                                    actions: [
                                      TextButton(
                                        onPressed: () =>
                                            Navigator.of(c2).pop(),
                                        child: const Text('Cancel'),
                                      ),
                                      FilledButton(
                                        onPressed: () => Navigator.of(c2)
                                            .pop(ctrl.text.trim()),
                                        child: const Text('Save'),
                                      ),
                                    ],
                                  ),
                                );
                                ctrl.dispose();
                                if (saved != null && saved.isNotEmpty) {
                                  await _api.put<Map<String, dynamic>>(
                                    '${ApiEndpoints.vendorCategories}/$id',
                                    data: {'name': saved},
                                  );
                                  await _loadData();
                                  if (ctx.mounted) setDialogState(() {});
                                }
                              },
                            ),
                            IconButton(
                              icon: Icon(
                                Icons.delete_outline,
                                size: 20,
                                color: Theme.of(ctx).colorScheme.error,
                              ),
                              tooltip: 'Delete Category',
                              onPressed: () async {
                                try {
                                  await _api.delete<Map<String, dynamic>>(
                                    '${ApiEndpoints.vendorCategories}/$id',
                                  );
                                  await _loadData();
                                  if (ctx.mounted) setDialogState(() {});
                                } catch (e) {
                                  if (ctx.mounted) {
                                    ScaffoldMessenger.of(ctx).showSnackBar(
                                      SnackBar(
                                        content: Text(formatErrorMessage(e)),
                                      ),
                                    );
                                  }
                                }
                              },
                            ),
                          ],
                        ),
                      );
                    },
                  ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('Close'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _showUpdateStockDialog(Map<String, dynamic> product) async {
    final stockCtrl = TextEditingController(
      text: product['stockQuantity']?.toString() ?? '',
    );
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Daily Stock — ${product['name']}'),
        content: AppTextField(
          controller: stockCtrl,
          label: 'Remaining Plates Today (blank = unlimited, 0 = Sold Out)',
          keyboardType: TextInputType.number,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cancel'),
          ),
          AppButton(
            label: 'Update Live Stock',
            fullWidth: false,
            onPressed: () async {
              final raw = stockCtrl.text.trim();
              final parsed = raw.isEmpty ? null : int.tryParse(raw);
              Navigator.of(ctx).pop();
              await _api.patch<Map<String, dynamic>>(
                '${ApiEndpoints.vendorMenuProducts}/${product['id']}/availability',
                data: {
                  'stockQuantity': parsed,
                  if (parsed != null) 'isOutOfStock': parsed <= 0,
                },
              );
              await _loadData();
            },
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final visible = _courseFilter == 'ALL'
        ? _products
        : _products
            .where((p) => p['categoryId']?.toString() == _courseFilter)
            .toList();

    return Padding(
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.sm,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              AppButton(
                label: 'Add Dish',
                icon: Icons.add,
                fullWidth: false,
                onPressed: _showAddProductDialog,
              ),
              AppButton(
                label: 'Add Category',
                icon: Icons.category_outlined,
                variant: AppButtonVariant.secondary,
                fullWidth: false,
                onPressed: _showCreateCategoryDialog,
              ),
              OutlinedButton.icon(
                icon: const Icon(Icons.edit_note_outlined, size: 18),
                label: const Text('Manage Categories'),
                onPressed: _showManageCategoriesDialog,
              ),
              ChoiceChip(
                label: Text('All (${_products.length})'),
                selected: _courseFilter == 'ALL',
                onSelected: (_) => setState(() => _courseFilter = 'ALL'),
              ),
              for (final cat in _categories)
                ChoiceChip(
                  label: Text(
                    '${cat['name'] ?? 'Category'} (${_products.where((p) => p['categoryId']?.toString() == cat['id'].toString()).length})',
                  ),
                  selected: _courseFilter == cat['id'].toString(),
                  onSelected: (_) => setState(
                    () => _courseFilter = cat['id'].toString(),
                  ),
                ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          Expanded(
            child: _isLoading
                ? const AppLoadingIndicator(message: 'Loading menu items...')
                : _error != null
                ? AppEmptyState(
                    icon: Icons.error_outline,
                    title: 'Failed to load menu',
                    message: _error!,
                    actionLabel: 'Retry',
                    onAction: _loadData,
                  )
                : visible.isEmpty
                ? const AppEmptyState(
                    icon: Icons.restaurant_menu_outlined,
                    title: 'No dishes yet',
                    message:
                        'Add Starter and Lunch / Main Course dishes so guests can order from QR.',
                  )
                : RefreshIndicator(
                    onRefresh: _loadData,
                    child: ListView.separated(
                      itemCount: visible.length,
                      separatorBuilder: (_, _) =>
                          const SizedBox(height: AppSpacing.sm),
                      itemBuilder: (context, index) {
                        final p = visible[index];
                        final isStarter = p['mealCourse'] == 'STARTER';
                        final images = (p['images'] as List<dynamic>? ?? [])
                            .map((e) => e.toString())
                            .where((e) => e.isNotEmpty)
                            .toList();
                        final thumbUrl = images.isNotEmpty
                            ? images.first
                            : p['imageUrl']?.toString();
                        return AppCard(
                          onTap: () => _openProductEditor(product: p),
                          child: ListTile(
                            leading: thumbUrl != null && thumbUrl.isNotEmpty
                                ? Stack(
                                    children: [
                                      ClipRRect(
                                        borderRadius: BorderRadius.circular(8),
                                        child: Image.network(
                                          thumbUrl,
                                          width: 52,
                                          height: 52,
                                          fit: BoxFit.cover,
                                          errorBuilder: (_, _, _) => Container(
                                            width: 52,
                                            height: 52,
                                            color: Colors.grey.shade200,
                                            child: const Icon(
                                              Icons.restaurant_menu,
                                              size: 22,
                                            ),
                                          ),
                                        ),
                                      ),
                                      if (images.length > 1)
                                        Positioned(
                                          right: 2,
                                          bottom: 2,
                                          child: Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 4,
                                              vertical: 1,
                                            ),
                                            decoration: BoxDecoration(
                                              color: Colors.black87,
                                              borderRadius:
                                                  BorderRadius.circular(4),
                                            ),
                                            child: Text(
                                              '+${images.length - 1}',
                                              style: const TextStyle(
                                                color: Colors.white,
                                                fontSize: 10,
                                              ),
                                            ),
                                          ),
                                        ),
                                    ],
                                  )
                                : null,
                            title: Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    p['name']?.toString() ?? 'Dish',
                                    style:
                                        Theme.of(context).textTheme.titleSmall,
                                  ),
                                ),
                                AppStatusBadge(
                                  label: isStarter ? 'Starter' : 'Lunch / Main',
                                  tone: isStarter
                                      ? AppStatusTone.warning
                                      : AppStatusTone.info,
                                ),
                              ],
                            ),
                            subtitle: Text(
                              '${p['dietaryType'] ?? 'VEG'} • ₹${p['price'] ?? '0.00'}'
                              ' • Stock: ${p['stockQuantity'] ?? 'Unlimited'}'
                              '${p['description'] != null ? ' • ${p['description']}' : ''}',
                            ),
                            trailing: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                IconButton(
                                  icon: const Icon(Icons.edit_outlined),
                                  tooltip: 'Edit Dish',
                                  onPressed: () =>
                                      _openProductEditor(product: p),
                                ),
                                IconButton(
                                  icon: Icon(
                                    Icons.delete_outline,
                                    color: Theme.of(context).colorScheme.error,
                                  ),
                                  tooltip: 'Delete Dish',
                                  onPressed: () => _confirmDeleteProduct(p),
                                ),
                                IconButton(
                                  icon: const Icon(Icons.inventory_2_outlined),
                                  tooltip: 'Update Daily Stock',
                                  onPressed: () => _showUpdateStockDialog(p),
                                ),
                                Switch(
                                  value: p['isAvailable'] != false,
                                  onChanged: (val) async {
                                    await _api.patch<Map<String, dynamic>>(
                                      '${ApiEndpoints.vendorMenuProducts}/${p['id']}/availability',
                                      data: {'isAvailable': val},
                                    );
                                    await _loadData();
                                  },
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}
