import 'dart:async';
import 'package:flutter/material.dart';
import 'package:hotel_management/app/di/injection_container.dart';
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
        _error = e.toString();
        _isLoading = false;
      });
    }
  }

  Future<void> _showCreateCategoryDialog() async {
    final nameCtrl = TextEditingController();
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Add Menu Category'),
        content: AppTextField(
          controller: nameCtrl,
          label: 'Category Name (e.g. Starters, Lunch Specials)',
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
              final name = nameCtrl.text.trim();
              if (name.isEmpty) return;
              Navigator.of(ctx).pop();
              await _api.post<Map<String, dynamic>>(
                ApiEndpoints.vendorCategories,
                data: {'name': name},
              );
              await _loadData();
            },
          ),
        ],
      ),
    );
  }

  Future<void> _showAddProductDialog() async {
    if (_categories.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Create a category first.')),
      );
      return;
    }

    var selectedCategoryId = _categories.first['id'].toString();
    var dietaryType = 'VEG';
    var mealCourse = 'STARTER';
    final nameCtrl = TextEditingController();
    final priceCtrl = TextEditingController();
    final stockCtrl = TextEditingController();
    final descCtrl = TextEditingController();
    final ingredientsCtrl = TextEditingController();

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: const Text('Add Dish (Starter / Lunch)'),
          content: SizedBox(
            width: 440,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  DropdownButtonFormField<String>(
                    initialValue: selectedCategoryId,
                    decoration: const InputDecoration(labelText: 'Category'),
                    items: _categories
                        .map(
                          (c) => DropdownMenuItem(
                            value: c['id'].toString(),
                            child: Text(c['name']?.toString() ?? 'Category'),
                          ),
                        )
                        .toList(),
                    onChanged: (v) {
                      if (v != null) setDialogState(() => selectedCategoryId = v);
                    },
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  DropdownButtonFormField<String>(
                    initialValue: mealCourse,
                    decoration: const InputDecoration(
                      labelText: 'Meal Section (Starter or Lunch / Main)',
                    ),
                    items: const [
                      DropdownMenuItem(
                        value: 'STARTER',
                        child: Text('Starter'),
                      ),
                      DropdownMenuItem(
                        value: 'MAIN_COURSE',
                        child: Text('Lunch / Main Course'),
                      ),
                    ],
                    onChanged: (v) {
                      if (v != null) setDialogState(() => mealCourse = v);
                    },
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  DropdownButtonFormField<String>(
                    initialValue: dietaryType,
                    decoration: const InputDecoration(labelText: 'Dietary Type'),
                    items: const [
                      DropdownMenuItem(value: 'VEG', child: Text('VEG')),
                      DropdownMenuItem(value: 'NON_VEG', child: Text('NON_VEG')),
                      DropdownMenuItem(value: 'EGG', child: Text('EGG')),
                      DropdownMenuItem(value: 'VEGAN', child: Text('VEGAN')),
                    ],
                    onChanged: (v) {
                      if (v != null) setDialogState(() => dietaryType = v);
                    },
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  AppTextField(controller: nameCtrl, label: 'Dish Name'),
                  const SizedBox(height: AppSpacing.sm),
                  AppTextField(
                    controller: priceCtrl,
                    label: 'Price (e.g. 240.00)',
                    keyboardType: TextInputType.number,
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  AppTextField(
                    controller: stockCtrl,
                    label: 'Daily Stock Qty (leave blank for unlimited)',
                    keyboardType: TextInputType.number,
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  AppTextField(
                    controller: descCtrl,
                    label: 'Description',
                    maxLines: 2,
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  AppTextField(
                    controller: ingredientsCtrl,
                    label: 'Ingredients (comma-separated)',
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
              label: 'Save Dish',
              fullWidth: false,
              onPressed: () async {
                final name = nameCtrl.text.trim();
                final price = priceCtrl.text.trim();
                if (name.isEmpty || price.isEmpty) return;
                Navigator.of(ctx).pop();
                final ingredients = ingredientsCtrl.text
                    .split(',')
                    .map((e) => e.trim())
                    .where((e) => e.isNotEmpty)
                    .toList();
                await _api.post<Map<String, dynamic>>(
                  ApiEndpoints.vendorMenuProducts,
                  data: {
                    'categoryId': selectedCategoryId,
                    'name': name,
                    'mealCourse': mealCourse,
                    'dietaryType': dietaryType,
                    'price': price.contains('.') ? price : '$price.00',
                    if (int.tryParse(stockCtrl.text.trim()) != null)
                      'stockQuantity': int.parse(stockCtrl.text.trim()),
                    if (descCtrl.text.trim().isNotEmpty)
                      'description': descCtrl.text.trim(),
                    'ingredients': ingredients,
                  },
                );
                await _loadData();
              },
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
    final visible = switch (_courseFilter) {
      'STARTER' =>
        _products.where((p) => p['mealCourse'] == 'STARTER').toList(),
      'MAIN_COURSE' =>
        _products.where((p) => p['mealCourse'] != 'STARTER').toList(),
      _ => _products,
    };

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
              ChoiceChip(
                label: Text('All (${_products.length})'),
                selected: _courseFilter == 'ALL',
                onSelected: (_) => setState(() => _courseFilter = 'ALL'),
              ),
              ChoiceChip(
                label: const Text('Starter'),
                selected: _courseFilter == 'STARTER',
                onSelected: (_) => setState(() => _courseFilter = 'STARTER'),
              ),
              ChoiceChip(
                label: const Text('Lunch / Main'),
                selected: _courseFilter == 'MAIN_COURSE',
                onSelected: (_) =>
                    setState(() => _courseFilter = 'MAIN_COURSE'),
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
                        return AppCard(
                          child: ListTile(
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
                              '${p['dietaryType'] ?? 'VEG'} • ${p['price'] ?? '0.00'}'
                              ' • Stock: ${p['stockQuantity'] ?? 'Unlimited'}'
                              '${p['description'] != null ? ' • ${p['description']}' : ''}',
                            ),
                            trailing: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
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
