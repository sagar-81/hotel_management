import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:hotel_management/app/di/injection_container.dart';
import 'package:hotel_management/core/errors/exceptions.dart';
import 'package:hotel_management/core/network/api_client.dart';
import 'package:hotel_management/core/network/api_endpoints.dart';
import 'package:hotel_management/core/theme/app_colors.dart';
import 'package:hotel_management/core/theme/app_spacing.dart';
import 'package:hotel_management/core/utils/input_validators.dart';
import 'package:hotel_management/core/widgets/app_button.dart';
import 'package:hotel_management/core/widgets/app_card.dart';
import 'package:hotel_management/core/widgets/app_text_field.dart';

class VendorProductEditorPage extends StatefulWidget {
  const VendorProductEditorPage({
    required this.categories,
    this.product,
    super.key,
  });

  final List<Map<String, dynamic>> categories;
  final Map<String, dynamic>? product;

  @override
  State<VendorProductEditorPage> createState() =>
      _VendorProductEditorPageState();
}

class _VendorProductEditorPageState extends State<VendorProductEditorPage> {
  final ApiClient _api = sl<ApiClient>();

  late String _selectedCategoryId;
  late String _dietaryType;
  String? _spiceLevel;
  late bool _isAvailable;
  late bool _showIngredients;
  late bool _showVideo;
  late bool _showRatings;

  late final TextEditingController _nameCtrl;
  late final TextEditingController _priceCtrl;
  late final TextEditingController _stockCtrl;
  late final TextEditingController _prepTimeCtrl;
  late final TextEditingController _descCtrl;
  late final TextEditingController _ingredientsCtrl;
  late final TextEditingController _videoUrlCtrl;
  final ImagePicker _imagePicker = ImagePicker();

  late final List<String> _images;
  late final List<Map<String, dynamic>> _variants;

  bool _saving = false;
  bool _uploadingImages = false;
  String? _error;

  bool get _isEdit => widget.product != null;

  @override
  void initState() {
    super.initState();
    final p = widget.product;
    final defaultCatId = widget.categories.isNotEmpty
        ? widget.categories.first['id'].toString()
        : '';
    _selectedCategoryId = p?['categoryId']?.toString() ?? defaultCatId;
    if (widget.categories.isNotEmpty &&
        !widget.categories
            .any((c) => c['id'].toString() == _selectedCategoryId)) {
      _selectedCategoryId = defaultCatId;
    }

    _dietaryType = p?['dietaryType']?.toString() ?? 'VEG';
    _spiceLevel = p?['spiceLevel']?.toString();
    _isAvailable = p?['isAvailable'] != false;
    _showIngredients = p?['showIngredients'] != false;
    _showVideo = p?['showVideo'] != false;
    _showRatings = p?['showRatings'] != false;

    _nameCtrl = TextEditingController(text: p?['name']?.toString() ?? '');
    _priceCtrl = TextEditingController(text: p?['price']?.toString() ?? '');
    _stockCtrl = TextEditingController(
      text: p?['stockQuantity']?.toString() ?? '',
    );
    _prepTimeCtrl = TextEditingController(
      text: p?['preparationTimeMins']?.toString() ?? '',
    );
    _descCtrl = TextEditingController(
      text: p?['description']?.toString() ?? '',
    );

    final rawIngredients = (p?['ingredients'] as List<dynamic>? ?? [])
        .map((e) => e.toString())
        .toList();
    _ingredientsCtrl = TextEditingController(text: rawIngredients.join(', '));
    _videoUrlCtrl = TextEditingController(
      text: p?['preparationVideoUrl']?.toString() ?? '',
    );

    final rawImages = (p?['images'] as List<dynamic>? ?? [])
        .map((e) => e.toString())
        .where((e) => e.isNotEmpty)
        .toList();
    final singleImg = p?['imageUrl']?.toString() ?? '';
    if (rawImages.isEmpty && singleImg.isNotEmpty) {
      rawImages.add(singleImg);
    }
    _images = rawImages;

    _variants = (p?['variants'] as List<dynamic>? ?? [])
        .map((e) => Map<String, dynamic>.from(e as Map))
        .toList();
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _priceCtrl.dispose();
    _stockCtrl.dispose();
    _prepTimeCtrl.dispose();
    _descCtrl.dispose();
    _ingredientsCtrl.dispose();
    _videoUrlCtrl.dispose();
    super.dispose();
  }

  String _inferMimeType(XFile file) {
    final mime = file.mimeType?.toLowerCase();
    if (mime != null && mime.startsWith('image/')) return mime;
    final lower = file.name.toLowerCase();
    if (lower.endsWith('.png')) return 'image/png';
    if (lower.endsWith('.webp')) return 'image/webp';
    if (lower.endsWith('.gif')) return 'image/gif';
    return 'image/jpeg';
  }

  Future<void> _uploadPickedFiles(List<XFile> files) async {
    if (files.isEmpty) return;
    final remaining = 5 - _images.length;
    if (remaining <= 0) {
      setState(() => _error = 'Maximum 5 photos allowed per dish.');
      return;
    }

    setState(() {
      _uploadingImages = true;
      _error = null;
    });

    try {
      for (final file in files.take(remaining)) {
        final bytes = await file.readAsBytes();
        final res = await _api.post<Map<String, dynamic>>(
          '/vendor/uploads/image',
          data: {
            'fileName': file.name,
            'mimeType': _inferMimeType(file),
            'dataBase64': base64Encode(bytes),
          },
        );
        final url = res.data?['data']?['url']?.toString();
        if (url != null && url.isNotEmpty && !_images.contains(url)) {
          _images.add(url);
        }
      }
      if (mounted) setState(() {});
    } catch (e) {
      if (mounted) {
        setState(() => _error = formatErrorMessage(e));
      }
    } finally {
      if (mounted) setState(() => _uploadingImages = false);
    }
  }

  Future<void> _pickPhotosFromDevice() async {
    try {
      final remaining = 5 - _images.length;
      if (remaining <= 0) {
        setState(() => _error = 'Maximum 5 photos allowed per dish.');
        return;
      }
      final files = await _imagePicker.pickMultiImage(
        limit: remaining,
        imageQuality: 85,
      );
      await _uploadPickedFiles(files);
    } catch (e) {
      if (mounted) setState(() => _error = formatErrorMessage(e));
    }
  }

  Future<void> _capturePhotoFromCamera() async {
    try {
      if (_images.length >= 5) {
        setState(() => _error = 'Maximum 5 photos allowed per dish.');
        return;
      }
      final file = await _imagePicker.pickImage(
        source: ImageSource.camera,
        imageQuality: 85,
      );
      if (file != null) {
        await _uploadPickedFiles([file]);
      }
    } catch (e) {
      if (mounted) setState(() => _error = formatErrorMessage(e));
    }
  }

  Future<void> _showAddVariantDialog() async {
    final nameCtrl = TextEditingController();
    final deltaCtrl = TextEditingController(text: '0.00');
    String? dialogErr;

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: const Text('Add Portion / Variant'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (dialogErr != null) ...[
                Text(
                  dialogErr!,
                  style: TextStyle(color: Theme.of(ctx).colorScheme.error),
                ),
                const SizedBox(height: AppSpacing.xs),
              ],
              AppTextField(
                controller: nameCtrl,
                label: 'Portion Name (e.g. Half, Full, Family)',
              ),
              const SizedBox(height: AppSpacing.sm),
              AppTextField(
                controller: deltaCtrl,
                label: 'Extra Price (₹) above base price',
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                inputFormatters: AppInputValidators.priceFormatters,
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () {
                final vName = nameCtrl.text.trim();
                final delta = deltaCtrl.text.trim();
                if (vName.isEmpty) {
                  setDialogState(() => dialogErr = 'Portion name is required.');
                  return;
                }
                if (!AppInputValidators.isValidPrice(delta, allowZero: true)) {
                  setDialogState(
                    () => dialogErr = 'Enter a valid numeric extra price.',
                  );
                  return;
                }
                setState(() {
                  _variants.add({
                    'name': vName,
                    'priceDelta': delta.contains('.') ? delta : '$delta.00',
                    'isDefault': _variants.isEmpty,
                  });
                });
                Navigator.of(ctx).pop();
              },
              child: const Text('Add'),
            ),
          ],
        ),
      ),
    );
    nameCtrl.dispose();
    deltaCtrl.dispose();
  }

  Future<void> _save() async {
    final name = _nameCtrl.text.trim();
    final price = _priceCtrl.text.trim();
    final videoUrl = _videoUrlCtrl.text.trim();

    if (_selectedCategoryId.isEmpty) {
      setState(() => _error = 'Please create or select a category first.');
      return;
    }
    if (name.isEmpty) {
      setState(() => _error = 'Dish name is required.');
      return;
    }
    if (!AppInputValidators.isValidPrice(price)) {
      setState(
        () => _error = 'Enter a valid numeric price greater than 0 (e.g. 120.00).',
      );
      return;
    }
    if (videoUrl.isNotEmpty) {
      final uri = Uri.tryParse(videoUrl);
      if (uri == null || !uri.hasScheme || !uri.hasAuthority) {
        setState(
          () => _error = 'Preparation Video URL must start with https:// or http://.',
        );
        return;
      }
    }

    setState(() {
      _saving = true;
      _error = null;
    });

    final selectedCat = widget.categories
        .where((c) => c['id'].toString() == _selectedCategoryId)
        .firstOrNull;
    final catName = (selectedCat?['name']?.toString() ?? '').toLowerCase();
    final autoMealCourse =
        (catName.contains('starter') ||
            catName.contains('soup') ||
            catName.contains('appetizer') ||
            catName.contains('snack') ||
            catName.contains('chaat'))
        ? 'STARTER'
        : 'MAIN_COURSE';

    final ingredients = _ingredientsCtrl.text
        .split(',')
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toList();

    final payload = <String, dynamic>{
      'categoryId': _selectedCategoryId,
      'name': name,
      'mealCourse': autoMealCourse,
      'dietaryType': _dietaryType,
      'spiceLevel': _spiceLevel,
      'price': price.contains('.') ? price : '$price.00',
      'description': _descCtrl.text.trim().isNotEmpty
          ? _descCtrl.text.trim()
          : null,
      'images': _images,
      'imageUrl': _images.isNotEmpty ? _images.first : null,
      'preparationVideoUrl': videoUrl.isNotEmpty ? videoUrl : null,
      'ingredients': ingredients,
      'preparationTimeMins': int.tryParse(_prepTimeCtrl.text.trim()),
      'stockQuantity': _stockCtrl.text.trim().isEmpty
          ? null
          : int.tryParse(_stockCtrl.text.trim()),
      'variants': _variants,
      'isAvailable': _isAvailable,
      'showIngredients': _showIngredients,
      'showVideo': _showVideo,
      'showRatings': _showRatings,
    };

    try {
      if (_isEdit) {
        await _api.put<Map<String, dynamic>>(
          '${ApiEndpoints.vendorMenuProducts}/${widget.product!['id']}',
          data: payload,
        );
      } else {
        await _api.post<Map<String, dynamic>>(
          ApiEndpoints.vendorMenuProducts,
          data: payload,
        );
      }
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = formatErrorMessage(e);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(
        title: Text(_isEdit ? 'Edit Dish Details' : 'Add New Dish'),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 780),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (_error != null) ...[
                  Container(
                    padding: const EdgeInsets.all(AppSpacing.sm),
                    decoration: BoxDecoration(
                      color: Theme.of(context).colorScheme.errorContainer,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          Icons.error_outline,
                          color: Theme.of(context).colorScheme.error,
                        ),
                        const SizedBox(width: AppSpacing.xs),
                        Expanded(
                          child: Text(
                            _error!,
                            style: TextStyle(
                              color:
                                  Theme.of(context).colorScheme.onErrorContainer,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                ],

                // 1. Multi-Image Gallery Section
                AppCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Dish Photos (${_images.length}/5)',
                        style: textTheme.titleMedium,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Select 2–3+ photos directly from your PC, Mac, or Phone Gallery. Each photo can be deleted anytime.',
                        style: textTheme.bodySmall,
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      Wrap(
                        spacing: AppSpacing.sm,
                        runSpacing: AppSpacing.sm,
                        children: [
                          AppButton(
                            label: _uploadingImages
                                ? 'Uploading...'
                                : 'Choose Photos (PC / Gallery)',
                            icon: Icons.add_photo_alternate_outlined,
                            fullWidth: false,
                            onPressed:
                                _uploadingImages ? null : _pickPhotosFromDevice,
                          ),
                          if (!kIsWeb &&
                              (defaultTargetPlatform == TargetPlatform.android ||
                                  defaultTargetPlatform == TargetPlatform.iOS))
                            OutlinedButton.icon(
                              onPressed: _uploadingImages
                                  ? null
                                  : _capturePhotoFromCamera,
                              icon: const Icon(Icons.camera_alt_outlined),
                              label: const Text('Take Photo'),
                            ),
                        ],
                      ),
                      if (_images.isNotEmpty) ...[
                        const SizedBox(height: AppSpacing.md),
                        Wrap(
                          spacing: AppSpacing.sm,
                          runSpacing: AppSpacing.sm,
                          children: List.generate(_images.length, (i) {
                            final url = _images[i];
                            return Stack(
                              clipBehavior: Clip.none,
                              children: [
                                Container(
                                  width: 112,
                                  height: 112,
                                  decoration: BoxDecoration(
                                    borderRadius: BorderRadius.circular(12),
                                    border: Border.all(
                                      color: i == 0
                                          ? AppColors.primary
                                          : AppColors.border,
                                      width: i == 0 ? 2 : 1,
                                    ),
                                  ),
                                  clipBehavior: Clip.antiAlias,
                                  child: Image.network(
                                    url,
                                    fit: BoxFit.cover,
                                    errorBuilder: (_, _, _) => Container(
                                      color: Colors.grey.shade100,
                                      alignment: Alignment.center,
                                      padding: const EdgeInsets.all(6),
                                      child: const Icon(
                                        Icons.broken_image_outlined,
                                        color: Colors.grey,
                                      ),
                                    ),
                                  ),
                                ),
                                if (i == 0)
                                  Positioned(
                                    left: 6,
                                    bottom: 6,
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 6,
                                        vertical: 2,
                                      ),
                                      decoration: BoxDecoration(
                                        color: AppColors.primary,
                                        borderRadius: BorderRadius.circular(6),
                                      ),
                                      child: const Text(
                                        'Primary',
                                        style: TextStyle(
                                          color: Colors.white,
                                          fontSize: 10,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ),
                                  ),
                                Positioned(
                                  top: -8,
                                  right: -8,
                                  child: InkWell(
                                    onTap: () =>
                                        setState(() => _images.removeAt(i)),
                                    child: CircleAvatar(
                                      radius: 13,
                                      backgroundColor:
                                          Theme.of(context).colorScheme.error,
                                      child: const Icon(
                                        Icons.close,
                                        size: 15,
                                        color: Colors.white,
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            );
                          }),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.md),

                // 2. Basic Info
                AppCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Basic Information', style: textTheme.titleMedium),
                      const SizedBox(height: AppSpacing.sm),
                      DropdownButtonFormField<String>(
                        initialValue: _selectedCategoryId,
                        decoration:
                            const InputDecoration(labelText: 'Category *'),
                        items: widget.categories
                            .map(
                              (c) => DropdownMenuItem(
                                value: c['id'].toString(),
                                child: Text(c['name']?.toString() ?? 'Category'),
                              ),
                            )
                            .toList(),
                        onChanged: (v) {
                          if (v != null) {
                            setState(() => _selectedCategoryId = v);
                          }
                        },
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      AppTextField(
                        controller: _nameCtrl,
                        label: 'Dish Name *',
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      Row(
                        children: [
                          Expanded(
                            child: AppTextField(
                              controller: _priceCtrl,
                              label: 'Base Price (₹) *',
                              keyboardType:
                                  const TextInputType.numberWithOptions(
                                decimal: true,
                              ),
                              inputFormatters:
                                  AppInputValidators.priceFormatters,
                            ),
                          ),
                          const SizedBox(width: AppSpacing.sm),
                          Expanded(
                            child: DropdownButtonFormField<String>(
                              initialValue: _dietaryType,
                              decoration: const InputDecoration(
                                labelText: 'Dietary Type *',
                              ),
                              items: const [
                                DropdownMenuItem(
                                  value: 'VEG',
                                  child: Text('VEG'),
                                ),
                                DropdownMenuItem(
                                  value: 'NON_VEG',
                                  child: Text('NON_VEG'),
                                ),
                                DropdownMenuItem(
                                  value: 'EGG',
                                  child: Text('EGG'),
                                ),
                                DropdownMenuItem(
                                  value: 'VEGAN',
                                  child: Text('VEGAN'),
                                ),
                              ],
                              onChanged: (v) {
                                if (v != null) {
                                  setState(() => _dietaryType = v);
                                }
                              },
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      Row(
                        children: [
                          Expanded(
                            child: DropdownButtonFormField<String?>(
                              initialValue: _spiceLevel,
                              decoration: const InputDecoration(
                                labelText: 'Spice Level',
                              ),
                              items: const [
                                DropdownMenuItem(
                                  value: null,
                                  child: Text('Not Specified'),
                                ),
                                DropdownMenuItem(
                                  value: 'MILD',
                                  child: Text('Mild'),
                                ),
                                DropdownMenuItem(
                                  value: 'MEDIUM',
                                  child: Text('Medium'),
                                ),
                                DropdownMenuItem(
                                  value: 'SPICY',
                                  child: Text('Spicy'),
                                ),
                                DropdownMenuItem(
                                  value: 'EXTRA_SPICY',
                                  child: Text('Extra Spicy'),
                                ),
                              ],
                              onChanged: (v) =>
                                  setState(() => _spiceLevel = v),
                            ),
                          ),
                          const SizedBox(width: AppSpacing.sm),
                          Expanded(
                            child: AppTextField(
                              controller: _prepTimeCtrl,
                              label: 'Prep Time (mins)',
                              keyboardType: TextInputType.number,
                              inputFormatters: AppInputValidators.digitsOnly,
                            ),
                          ),
                          const SizedBox(width: AppSpacing.sm),
                          Expanded(
                            child: AppTextField(
                              controller: _stockCtrl,
                              label: 'Daily Stock Qty',
                              hintText: 'Blank = unlimited',
                              keyboardType: TextInputType.number,
                              inputFormatters: AppInputValidators.digitsOnly,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.md),

                // 3. Rich Details
                AppCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Description & Ingredients',
                          style: textTheme.titleMedium),
                      const SizedBox(height: AppSpacing.sm),
                      AppTextField(
                        controller: _descCtrl,
                        label: 'Description',
                        maxLines: 3,
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      AppTextField(
                        controller: _ingredientsCtrl,
                        label: 'Ingredients (comma-separated)',
                        hintText: 'Paneer, Butter, Tomatoes, Cashews',
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      AppTextField(
                        controller: _videoUrlCtrl,
                        label: 'Preparation Video URL (optional)',
                        hintText: 'https://youtube.com/...',
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.md),

                // 4. Portions / Variants
                AppCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              'Portions / Units (Half, Full, Ltr, Piece)',
                              style: textTheme.titleMedium,
                            ),
                          ),
                          OutlinedButton.icon(
                            onPressed: _showAddVariantDialog,
                            icon: const Icon(Icons.add, size: 18),
                            label: const Text('Add Portion'),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          ActionChip(
                            label: const Text('+ Half / Full'),
                            onPressed: () {
                              setState(() {
                                if (!_variants.any((v) => v['name'] == 'Half')) {
                                  _variants.add({
                                    'name': 'Half',
                                    'priceDelta': '0.00',
                                    'isDefault': _variants.isEmpty,
                                  });
                                }
                                if (!_variants.any((v) => v['name'] == 'Full')) {
                                  _variants.add({
                                    'name': 'Full',
                                    'priceDelta': '60.00',
                                    'isDefault': false,
                                  });
                                }
                              });
                            },
                          ),
                          ActionChip(
                            label: const Text('+ 500 ml / 1 Ltr'),
                            onPressed: () {
                              setState(() {
                                if (!_variants.any((v) => v['name'] == '500 ml')) {
                                  _variants.add({
                                    'name': '500 ml',
                                    'priceDelta': '0.00',
                                    'isDefault': _variants.isEmpty,
                                  });
                                }
                                if (!_variants.any((v) => v['name'] == '1 Ltr')) {
                                  _variants.add({
                                    'name': '1 Ltr',
                                    'priceDelta': '10.00',
                                    'isDefault': false,
                                  });
                                }
                              });
                            },
                          ),
                          ActionChip(
                            label: const Text('+ 250 gm / 500 gm'),
                            onPressed: () {
                              setState(() {
                                if (!_variants.any((v) => v['name'] == '250 gm')) {
                                  _variants.add({
                                    'name': '250 gm',
                                    'priceDelta': '0.00',
                                    'isDefault': _variants.isEmpty,
                                  });
                                }
                                if (!_variants.any((v) => v['name'] == '500 gm')) {
                                  _variants.add({
                                    'name': '500 gm',
                                    'priceDelta': '30.00',
                                    'isDefault': false,
                                  });
                                }
                              });
                            },
                          ),
                          ActionChip(
                            label: const Text('+ Per Piece / Plate'),
                            onPressed: () {
                              setState(() {
                                if (!_variants.any(
                                  (v) => v['name'] == 'Per Piece',
                                )) {
                                  _variants.add({
                                    'name': 'Per Piece',
                                    'priceDelta': '0.00',
                                    'isDefault': _variants.isEmpty,
                                  });
                                }
                              });
                            },
                          ),
                        ],
                      ),
                      if (_variants.isEmpty)
                        Padding(
                          padding: const EdgeInsets.only(top: AppSpacing.xs),
                          child: Text(
                            'No extra portions added. Base price applies.',
                            style: textTheme.bodySmall,
                          ),
                        )
                      else
                        ...List.generate(_variants.length, (i) {
                          final v = _variants[i];
                          return ListTile(
                            dense: true,
                            contentPadding: EdgeInsets.zero,
                            title: Text('${v['name']}'),
                            subtitle: Text('+ ₹${v['priceDelta']}'),
                            trailing: IconButton(
                              icon: Icon(
                                Icons.delete_outline,
                                color: Theme.of(context).colorScheme.error,
                              ),
                              onPressed: () =>
                                  setState(() => _variants.removeAt(i)),
                            ),
                          );
                        }),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.md),

                // 5. Visibility & Availability
                AppCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Customer Visibility & Availability',
                          style: textTheme.titleMedium),
                      SwitchListTile(
                        title: const Text('Available Now'),
                        value: _isAvailable,
                        onChanged: (v) => setState(() => _isAvailable = v),
                      ),
                      SwitchListTile(
                        title: const Text('Show Ingredients to Customers'),
                        value: _showIngredients,
                        onChanged: (v) =>
                            setState(() => _showIngredients = v),
                      ),
                      SwitchListTile(
                        title: const Text('Show Preparation Video'),
                        value: _showVideo,
                        onChanged: (v) => setState(() => _showVideo = v),
                      ),
                      SwitchListTile(
                        title: const Text('Show Customer Ratings'),
                        value: _showRatings,
                        onChanged: (v) => setState(() => _showRatings = v),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.lg),

                AppButton(
                  label: _saving
                      ? 'Saving...'
                      : (_isEdit ? 'Update Dish' : 'Save Dish'),
                  icon: Icons.check_circle_outline,
                  onPressed: _saving ? null : _save,
                ),
                const SizedBox(height: AppSpacing.lg),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
