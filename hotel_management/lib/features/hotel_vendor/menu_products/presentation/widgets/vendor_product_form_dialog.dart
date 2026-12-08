import 'package:flutter/material.dart';
import 'package:hotel_management/core/theme/app_spacing.dart';
import 'package:hotel_management/core/widgets/app_button.dart';
import 'package:hotel_management/core/widgets/app_text_field.dart';

class VendorProductFormDialog extends StatefulWidget {
  const VendorProductFormDialog({
    required this.categoryId,
    required this.onSubmit,
    super.key,
  });

  final String categoryId;
  final Future<void> Function(Map<String, dynamic> payload) onSubmit;

  @override
  State<VendorProductFormDialog> createState() =>
      _VendorProductFormDialogState();
}

class _VendorProductFormDialogState extends State<VendorProductFormDialog> {
  final _nameCtrl = TextEditingController();
  final _priceCtrl = TextEditingController();
  final _descCtrl = TextEditingController();
  final _ingredientsCtrl = TextEditingController();
  final _videoUrlCtrl = TextEditingController();

  String _dietaryType = 'VEG';
  String? _spiceLevel;
  bool _showIngredients = true;
  bool _showVideo = true;
  bool _showRatings = true;
  bool _includeHalfFull = false;
  final _halfPriceDeltaCtrl = TextEditingController(text: '0.00');
  final _fullPriceDeltaCtrl = TextEditingController(text: '80.00');

  @override
  void dispose() {
    _nameCtrl.dispose();
    _priceCtrl.dispose();
    _descCtrl.dispose();
    _ingredientsCtrl.dispose();
    _videoUrlCtrl.dispose();
    _halfPriceDeltaCtrl.dispose();
    _fullPriceDeltaCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Add Menu Dish'),
      content: SizedBox(
        width: 460,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              AppTextField(controller: _nameCtrl, label: 'Dish Name *'),
              const SizedBox(height: AppSpacing.sm),
              AppTextField(
                controller: _priceCtrl,
                label: 'Base Price * (e.g. 120.00)',
              ),
              const SizedBox(height: AppSpacing.sm),
              DropdownButtonFormField<String>(
                initialValue: _dietaryType,
                decoration: const InputDecoration(
                  labelText: 'Dietary Type *',
                  border: OutlineInputBorder(),
                ),
                items: const [
                  DropdownMenuItem(value: 'VEG', child: Text('Veg')),
                  DropdownMenuItem(value: 'NON_VEG', child: Text('Non-Veg')),
                  DropdownMenuItem(value: 'EGG', child: Text('Egg')),
                  DropdownMenuItem(value: 'VEGAN', child: Text('Vegan')),
                ],
                onChanged: (v) => setState(() => _dietaryType = v ?? 'VEG'),
              ),
              const SizedBox(height: AppSpacing.sm),
              DropdownButtonFormField<String?>(
                initialValue: _spiceLevel,
                decoration: const InputDecoration(
                  labelText: 'Spice Level (Optional)',
                  border: OutlineInputBorder(),
                ),
                items: const [
                  DropdownMenuItem(value: null, child: Text('Not specified')),
                  DropdownMenuItem(value: 'MILD', child: Text('Mild')),
                  DropdownMenuItem(value: 'MEDIUM', child: Text('Medium')),
                  DropdownMenuItem(value: 'SPICY', child: Text('Spicy')),
                ],
                onChanged: (v) => setState(() => _spiceLevel = v),
              ),
              const SizedBox(height: AppSpacing.sm),
              AppTextField(
                controller: _descCtrl,
                label: 'Description (Optional)',
                maxLines: 2,
              ),
              const SizedBox(height: AppSpacing.sm),
              AppTextField(
                controller: _ingredientsCtrl,
                label: 'Ingredients (Optional, comma-separated)',
              ),
              const SizedBox(height: AppSpacing.sm),
              AppTextField(
                controller: _videoUrlCtrl,
                label: 'Making Video URL (Optional, e.g. Pav Bhaji recipe)',
              ),
              const SizedBox(height: AppSpacing.sm),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Add Half / Full Portions (e.g. Rice/Biryani)'),
                value: _includeHalfFull,
                onChanged: (v) => setState(() => _includeHalfFull = v),
              ),
              if (_includeHalfFull) ...[
                Row(
                  children: [
                    Expanded(
                      child: AppTextField(
                        controller: _halfPriceDeltaCtrl,
                        label: 'Half Extra (+)',
                      ),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: AppTextField(
                        controller: _fullPriceDeltaCtrl,
                        label: 'Full Extra (+)',
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.sm),
              ],
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Show Ingredients to Customers'),
                value: _showIngredients,
                onChanged: (v) => setState(() => _showIngredients = v),
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Show Making Video to Customers'),
                value: _showVideo,
                onChanged: (v) => setState(() => _showVideo = v),
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Show Product Ratings (Hide / Unhide)'),
                value: _showRatings,
                onChanged: (v) => setState(() => _showRatings = v),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        AppButton(
          label: 'Save Dish',
          fullWidth: false,
          onPressed: () async {
            final ingredients = _ingredientsCtrl.text
                .split(',')
                .map((e) => e.trim())
                .where((e) => e.isNotEmpty)
                .toList();

            await widget.onSubmit({
              'categoryId': widget.categoryId,
              'name': _nameCtrl.text.trim(),
              'price': _priceCtrl.text.trim(),
              'dietaryType': _dietaryType,
              if (_spiceLevel != null) 'spiceLevel': _spiceLevel,
              if (_descCtrl.text.trim().isNotEmpty)
                'description': _descCtrl.text.trim(),
              if (_videoUrlCtrl.text.trim().isNotEmpty)
                'preparationVideoUrl': _videoUrlCtrl.text.trim(),
              'ingredients': ingredients,
              'showIngredients': _showIngredients,
              'showVideo': _showVideo,
              'showRatings': _showRatings,
              if (_includeHalfFull)
                'variants': [
                  {
                    'name': 'Half',
                    'priceDelta': _halfPriceDeltaCtrl.text.trim(),
                    'isDefault': true,
                  },
                  {
                    'name': 'Full',
                    'priceDelta': _fullPriceDeltaCtrl.text.trim(),
                    'isDefault': false,
                  },
                ],
            });
            if (context.mounted) Navigator.of(context).pop();
          },
        ),
      ],
    );
  }
}
