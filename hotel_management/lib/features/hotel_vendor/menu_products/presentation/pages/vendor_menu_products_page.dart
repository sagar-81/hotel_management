import 'dart:async';
import 'package:flutter/material.dart';
import 'package:hotel_management/app/di/injection_container.dart';
import 'package:hotel_management/core/errors/exceptions.dart';
import 'package:hotel_management/core/network/api_client.dart';
import 'package:hotel_management/core/network/api_endpoints.dart';
import 'package:hotel_management/core/services/realtime_socket_service.dart';
import 'package:hotel_management/core/theme/app_colors.dart';
import 'package:hotel_management/core/theme/app_spacing.dart';
import 'package:hotel_management/core/utils/media_url.dart';
import 'package:hotel_management/core/widgets/app_button.dart';
import 'package:hotel_management/core/widgets/app_card.dart';
import 'package:hotel_management/core/widgets/app_dialog.dart';
import 'package:hotel_management/core/widgets/app_loading_indicator.dart';
import 'package:hotel_management/core/widgets/app_state_view.dart';
import 'package:hotel_management/core/widgets/app_status_badge.dart';
import 'package:hotel_management/core/widgets/app_svg_icon.dart';
import 'package:hotel_management/core/widgets/app_text_field.dart';
import 'package:hotel_management/features/hotel_vendor/menu_products/presentation/pages/vendor_product_editor_page.dart';

/// Hotel Vendor Menu & Products management with Starter vs Lunch/Main Course selection.
class VendorMenuProductsPage extends StatefulWidget {
  const VendorMenuProductsPage({
    this.canAdd = true,
    this.canEdit = true,
    this.canDelete = true,
    super.key,
  });

  final bool canAdd;
  final bool canEdit;
  final bool canDelete;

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
      final categoriesFuture = _api.get<Map<String, dynamic>>(
        ApiEndpoints.vendorCategories,
      );
      final List<Map<String, dynamic>> allProducts = [];
      var page = 1;
      var hasMore = true;
      while (hasMore && page <= 20) {
        final prodRes = await _api.get<Map<String, dynamic>>(
          ApiEndpoints.vendorMenuProducts,
          queryParameters: {'page': page, 'limit': 100},
        );
        final pageItems = (prodRes.data?['data'] as List<dynamic>? ?? [])
            .cast<Map<String, dynamic>>();
        allProducts.addAll(pageItems);
        final meta = prodRes.data?['meta'] as Map<String, dynamic>? ??
            prodRes.data?['pagination'] as Map<String, dynamic>? ??
            const {};
        final totalPages = (meta['totalPages'] as num?)?.toInt() ?? 1;
        hasMore = page < totalPages && pageItems.isNotEmpty;
        page++;
      }
      final catRes = await categoriesFuture;
      if (!mounted) return;
      setState(() {
        _categories = (catRes.data?['data'] as List<dynamic>? ?? [])
            .cast<Map<String, dynamic>>();
        _products = allProducts;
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
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Create a category first.')));
      return;
    }

    final saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (_) =>
            VendorProductEditorPage(categories: _categories, product: product),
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
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Deleted "$name".')));
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(formatErrorMessage(e))));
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
                            AppSvgIconButton(
                              assetPath: AppSvgAssets.edit,
                              size: 28,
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
                                        onPressed: () => Navigator.of(c2).pop(),
                                        child: const Text('Cancel'),
                                      ),
                                      FilledButton(
                                        onPressed: () => Navigator.of(
                                          c2,
                                        ).pop(ctrl.text.trim()),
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
                            const SizedBox(width: 4),
                            AppSvgIconButton(
                              assetPath: AppSvgAssets.delete,
                              size: 28,
                              tooltip: 'Delete Category',
                              onPressed: () async {
                                final confirmed =
                                    await AppDialog.showConfirmation(
                                  ctx,
                                  title: 'Delete Category?',
                                  message:
                                      'Delete category "$name"? Make sure no dishes remain in it.',
                                  confirmLabel: 'Delete',
                                  isDestructive: true,
                                );
                                if (!confirmed) return;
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
              if (widget.canAdd) ...[
                AppButton(
                  label: 'Add Dish',
                  svgAsset: AppSvgAssets.add,
                  fullWidth: false,
                  onPressed: _showAddProductDialog,
                ),
                AppButton(
                  label: 'Add Category',
                  svgAsset: AppSvgAssets.navMenu,
                  variant: AppButtonVariant.secondary,
                  fullWidth: false,
                  onPressed: _showCreateCategoryDialog,
                ),
              ],
              if (widget.canEdit || widget.canDelete)
                AppButton(
                  label: 'Manage Categories',
                  svgAsset: AppSvgAssets.edit,
                  variant: AppButtonVariant.secondary,
                  fullWidth: false,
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
                  onSelected: (_) =>
                      setState(() => _courseFilter = cat['id'].toString()),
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
                    child: LayoutBuilder(
                      builder: (context, constraints) {
                        final w = constraints.maxWidth;
                        final cols = w >= 1260
                            ? 6
                            : w >= 900
                            ? 3
                            : w >= 540
                            ? 2
                            : 1;
                        return GridView.builder(
                          itemCount: visible.length,
                          gridDelegate:
                              SliverGridDelegateWithFixedCrossAxisCount(
                                crossAxisCount: cols,
                                crossAxisSpacing: AppSpacing.md,
                                mainAxisSpacing: AppSpacing.md,
                                mainAxisExtent: 312,
                              ),
                          itemBuilder: (context, index) {
                            final p = visible[index];
                            final isStarter = p['mealCourse'] == 'STARTER';
                            final isVeg =
                                p['dietaryType'] == 'VEG' ||
                                p['dietaryType'] == 'VEGAN';
                            final images = (p['images'] as List<dynamic>? ?? [])
                                .map((e) => e.toString())
                                .where((e) => e.isNotEmpty)
                                .toList();
                            final rawThumb = images.isNotEmpty
                                ? images.first
                                : p['imageUrl']?.toString();
                            final thumbUrl = resolveMediaUrl(rawThumb);
                            final cardAccent = isVeg
                                ? const Color(0xFF10B981)
                                : const Color(0xFFF97316);
                            return AppCard(
                              padding: EdgeInsets.zero,
                              borderColor: cardAccent.withValues(alpha: 0.28),
                              gradient: LinearGradient(
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                                colors: [
                                  Colors.white,
                                  cardAccent.withValues(alpha: 0.05),
                                  cardAccent.withValues(alpha: 0.11),
                                ],
                              ),
                              onTap: () => _openProductEditor(product: p),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  SizedBox(
                                    height: 128,
                                    child: Stack(
                                      fit: StackFit.expand,
                                      children: [
                                        if (thumbUrl.isNotEmpty)
                                          ClipRRect(
                                            borderRadius:
                                                const BorderRadius.vertical(
                                                  top: Radius.circular(14),
                                                ),
                                            child: Image.network(
                                              thumbUrl,
                                              fit: BoxFit.cover,
                                              errorBuilder: (_, _, _) =>
                                                  Container(
                                                    color: Colors.grey.shade100,
                                                    child: const Icon(
                                                      Icons.restaurant_menu,
                                                      size: 36,
                                                      color: Colors.grey,
                                                    ),
                                                  ),
                                            ),
                                          )
                                        else
                                          Container(
                                            decoration: BoxDecoration(
                                              color: isVeg
                                                  ? Colors.green.shade50
                                                  : Colors.red.shade50,
                                              borderRadius:
                                                  const BorderRadius.vertical(
                                                    top: Radius.circular(14),
                                                  ),
                                            ),
                                            child: Icon(
                                              isStarter
                                                  ? Icons.tapas_rounded
                                                  : Icons.dinner_dining_rounded,
                                              size: 42,
                                              color: isVeg
                                                  ? Colors.green
                                                  : Colors.red,
                                            ),
                                          ),
                                        Positioned(
                                          top: 8,
                                          left: 8,
                                          child: AppStatusBadge(
                                            label:
                                                p['dietaryType']?.toString() ??
                                                'VEG',
                                            tone: isVeg
                                                ? AppStatusTone.success
                                                : AppStatusTone.error,
                                          ),
                                        ),
                                        if (p['isAvailable'] == false ||
                                            p['isOutOfStock'] == true ||
                                            (p['stockQuantity'] is num &&
                                                (p['stockQuantity'] as num) <=
                                                    0))
                                          Positioned(
                                            top: 8,
                                            right: 8,
                                            child: Container(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                    horizontal: 8,
                                                    vertical: 3,
                                                  ),
                                              decoration: BoxDecoration(
                                                color: AppColors.error,
                                                borderRadius:
                                                    BorderRadius.circular(8),
                                              ),
                                              child: const Text(
                                                'SOLD OUT',
                                                style: TextStyle(
                                                  color: Colors.white,
                                                  fontSize: 10,
                                                  fontWeight: FontWeight.w800,
                                                ),
                                              ),
                                            ),
                                          ),
                                        if (images.length > 1)
                                          Positioned(
                                            right: 8,
                                            bottom: 8,
                                            child: Container(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                    horizontal: 7,
                                                    vertical: 2,
                                                  ),
                                              decoration: BoxDecoration(
                                                color: Colors.black87,
                                                borderRadius:
                                                    BorderRadius.circular(8),
                                              ),
                                              child: Text(
                                                '+${images.length - 1} photos',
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
                                  ),
                                  Expanded(
                                    child: Padding(
                                      padding: const EdgeInsets.all(
                                        AppSpacing.sm,
                                      ),
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Row(
                                            children: [
                                              Expanded(
                                                child: Text(
                                                  p['name']?.toString() ??
                                                      'Dish',
                                                  maxLines: 1,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                  style: Theme.of(context)
                                                      .textTheme
                                                      .titleSmall
                                                      ?.copyWith(
                                                        fontWeight:
                                                            FontWeight.w700,
                                                      ),
                                                ),
                                              ),
                                              Text(
                                                '₹${p['price'] ?? '0.00'}',
                                                style: Theme.of(context)
                                                    .textTheme
                                                    .titleSmall
                                                    ?.copyWith(
                                                      color: Theme.of(
                                                        context,
                                                      ).colorScheme.primary,
                                                      fontWeight:
                                                          FontWeight.w800,
                                                    ),
                                              ),
                                            ],
                                          ),
                                          const SizedBox(height: 4),
                                          Text(
                                            p['description']?.toString() ??
                                                'Stock: ${p['stockQuantity'] ?? 'Unlimited'}',
                                            maxLines: 2,
                                            overflow: TextOverflow.ellipsis,
                                            style: Theme.of(
                                              context,
                                            ).textTheme.bodySmall,
                                          ),
                                          const Spacer(),
                                          Row(
                                            children: [
                                              if (widget.canEdit) ...[
                                                AppSvgIconButton(
                                                  assetPath: AppSvgAssets.edit,
                                                  size: 26,
                                                  tooltip: 'Edit Dish',
                                                  onPressed: () =>
                                                      _openProductEditor(
                                                        product: p,
                                                      ),
                                                ),
                                                const SizedBox(width: 2),
                                              ],
                                              if (widget.canDelete) ...[
                                                AppSvgIconButton(
                                                  assetPath:
                                                      AppSvgAssets.delete,
                                                  size: 26,
                                                  tooltip: 'Delete Dish',
                                                  onPressed: () =>
                                                      _confirmDeleteProduct(p),
                                                ),
                                                const SizedBox(width: 2),
                                              ],
                                              if (widget.canEdit)
                                                AppSvgIconButton(
                                                  assetPath: AppSvgAssets.stock,
                                                  size: 26,
                                                  tooltip: 'Update Daily Stock',
                                                  onPressed: () =>
                                                      _showUpdateStockDialog(p),
                                                ),
                                              const Spacer(),
                                              Flexible(
                                                child: Text(
                                                  (p['isAvailable'] != false &&
                                                          p['isOutOfStock'] !=
                                                              true)
                                                      ? 'In Stock'
                                                      : 'Sold Out',
                                                  maxLines: 1,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                  style: TextStyle(
                                                    fontSize: 10.5,
                                                    fontWeight: FontWeight.w700,
                                                    color:
                                                        (p['isAvailable'] !=
                                                                false &&
                                                            p['isOutOfStock'] !=
                                                                true)
                                                        ? AppColors.success
                                                        : AppColors.error,
                                                  ),
                                                ),
                                              ),
                                              const SizedBox(width: 2),
                                              SizedBox(
                                                height: 28,
                                                width: 44,
                                                child: FittedBox(
                                                  fit: BoxFit.contain,
                                                  child: Switch(
                                                    materialTapTargetSize:
                                                        MaterialTapTargetSize
                                                            .shrinkWrap,
                                                    value:
                                                        p['isAvailable'] !=
                                                            false &&
                                                        p['isOutOfStock'] !=
                                                            true,
                                                    onChanged: (val) async {
                                                      await _api.patch<
                                                        Map<String, dynamic>
                                                      >(
                                                        '${ApiEndpoints.vendorMenuProducts}/${p['id']}/availability',
                                                        data: {
                                                          'isAvailable': val,
                                                          'isOutOfStock': !val,
                                                        },
                                                      );
                                                      await _loadData();
                                                    },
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
                            );
                          },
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
