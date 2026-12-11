import 'package:flutter/material.dart';
import 'package:hotel_management/core/theme/app_colors.dart';
import 'package:hotel_management/core/theme/app_spacing.dart';
import 'package:hotel_management/core/widgets/app_status_badge.dart';

/// Fashionable bottom sheet showing full dish details, 2-3+ image carousel,
/// portions/variants, ingredients, ratings, and Add-to-Cart stepper.
class ProductDetailSheet extends StatefulWidget {
  const ProductDetailSheet({
    required this.product,
    required this.currency,
    required this.initialQty,
    required this.onAddToCart,
    super.key,
  });

  final Map<String, dynamic> product;
  final String currency;
  final int initialQty;
  final void Function(int qty, Map<String, dynamic>? selectedVariant) onAddToCart;

  @override
  State<ProductDetailSheet> createState() => _ProductDetailSheetState();
}

class _ProductDetailSheetState extends State<ProductDetailSheet> {
  final PageController _pageController = PageController();
  int _pageIndex = 0;
  late int _qty;
  int _selectedVariantIdx = 0;

  List<String> get _images {
    final raw = (widget.product['images'] as List<dynamic>? ?? [])
        .map((e) => e.toString())
        .where((e) => e.isNotEmpty)
        .toList();
    final single = widget.product['imageUrl']?.toString() ?? '';
    if (raw.isEmpty && single.isNotEmpty) raw.add(single);
    return raw;
  }

  List<Map<String, dynamic>> get _variants =>
      (widget.product['variants'] as List<dynamic>? ?? [])
          .map((e) => Map<String, dynamic>.from(e as Map))
          .toList();

  @override
  void initState() {
    super.initState();
    _qty = widget.initialQty > 0 ? widget.initialQty : 1;
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  double get _unitPrice {
    final base =
        double.tryParse(widget.product['price']?.toString() ?? '0') ?? 0;
    if (_variants.isEmpty) return base;
    final delta =
        double.tryParse(
          _variants[_selectedVariantIdx]['priceDelta']?.toString() ?? '0',
        ) ??
        0;
    return base + delta;
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.product;
    final images = _images;
    final variants = _variants;
    final isVeg =
        p['dietaryType'] == 'VEG' || p['dietaryType'] == 'VEGAN';
    final ingredients = (p['ingredients'] as List<dynamic>? ?? [])
        .map((e) => e.toString())
        .where((e) => e.isNotEmpty)
        .toList();
    final showIngredients = p['showIngredients'] != false;
    final showRatings = p['showRatings'] != false;
    final prepMins = p['preparationTimeMins'];
    final spiceLevel = p['spiceLevel']?.toString();
    final avgRating = p['averageRating']?.toString();
    final ratingCount = (p['ratingCount'] as num?)?.toInt() ?? 0;
    final stock = (p['stockQuantity'] as num?)?.toInt();
    final isDisabled =
        p['isOutOfStock'] == true ||
        p['isAvailable'] == false ||
        (stock != null && stock <= 0);
    final total = _unitPrice * _qty;

    return Container(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * 0.9,
      ),
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Top Image Carousel
          SizedBox(
            height: 250,
            width: double.infinity,
            child: Stack(
              fit: StackFit.expand,
              children: [
                if (images.isNotEmpty)
                  PageView.builder(
                    controller: _pageController,
                    itemCount: images.length,
                    onPageChanged: (i) => setState(() => _pageIndex = i),
                    itemBuilder: (_, i) => Image.network(
                      images[i],
                      fit: BoxFit.cover,
                      errorBuilder: (_, _, _) => _PlaceholderHero(isVeg: isVeg),
                    ),
                  )
                else
                  _PlaceholderHero(isVeg: isVeg),
                // Top gradient overlay
                Positioned(
                  top: 0,
                  left: 0,
                  right: 0,
                  height: 70,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          Colors.black.withValues(alpha: 0.45),
                          Colors.transparent,
                        ],
                      ),
                    ),
                  ),
                ),
                // Close button
                Positioned(
                  top: 12,
                  right: 12,
                  child: CircleAvatar(
                    backgroundColor: Colors.black54,
                    child: IconButton(
                      icon: const Icon(Icons.close, color: Colors.white),
                      onPressed: () => Navigator.of(context).pop(),
                    ),
                  ),
                ),
                // Veg/Non-Veg pill
                Positioned(
                  top: 16,
                  left: 16,
                  child: AppStatusBadge(
                    label: p['dietaryType']?.toString() ?? 'VEG',
                    tone: isVeg ? AppStatusTone.success : AppStatusTone.error,
                  ),
                ),
                // Carousel dots
                if (images.length > 1)
                  Positioned(
                    bottom: 12,
                    left: 0,
                    right: 0,
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: List.generate(images.length, (i) {
                        final active = i == _pageIndex;
                        return AnimatedContainer(
                          duration: const Duration(milliseconds: 200),
                          margin: const EdgeInsets.symmetric(horizontal: 3),
                          width: active ? 22 : 8,
                          height: 8,
                          decoration: BoxDecoration(
                            color: active
                                ? Colors.white
                                : Colors.white.withValues(alpha: 0.55),
                            borderRadius: BorderRadius.circular(8),
                          ),
                        );
                      }),
                    ),
                  ),
              ],
            ),
          ),

          // Scrollable Dish Info
          Flexible(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(AppSpacing.lg),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Text(
                          p['name']?.toString() ?? 'Dish',
                          style: Theme.of(context)
                              .textTheme
                              .headlineSmall
                              ?.copyWith(fontWeight: FontWeight.w800),
                        ),
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      Text(
                        '₹${_unitPrice.toStringAsFixed(2)}',
                        style: Theme.of(context)
                            .textTheme
                            .headlineSmall
                            ?.copyWith(
                              color: AppColors.primary,
                              fontWeight: FontWeight.w800,
                            ),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children: [
                      if (showRatings && avgRating != null && ratingCount > 0)
                        AppStatusBadge(
                          label: '★ $avgRating ($ratingCount)',
                          tone: AppStatusTone.warning,
                        ),
                      if (prepMins != null)
                        AppStatusBadge(
                          label: '$prepMins mins prep',
                          tone: AppStatusTone.info,
                        ),
                      if (spiceLevel != null && spiceLevel.isNotEmpty)
                        AppStatusBadge(
                          label: spiceLevel.replaceAll('_', ' '),
                          tone: AppStatusTone.neutral,
                        ),
                      if (stock != null && stock > 0)
                        AppStatusBadge(
                          label: '$stock plates left',
                          tone: stock <= 3
                              ? AppStatusTone.warning
                              : AppStatusTone.success,
                        ),
                    ],
                  ),
                  if (p['description'] != null &&
                      p['description'].toString().trim().isNotEmpty) ...[
                    const SizedBox(height: AppSpacing.md),
                    Text(
                      p['description'].toString(),
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: AppColors.textSecondary,
                        height: 1.45,
                      ),
                    ),
                  ],
                  if (variants.isNotEmpty) ...[
                    const SizedBox(height: AppSpacing.md),
                    Text(
                      'Choose Portion',
                      style: Theme.of(context).textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: List.generate(variants.length, (i) {
                        final v = variants[i];
                        final delta =
                            double.tryParse(
                              v['priceDelta']?.toString() ?? '0',
                            ) ??
                            0;
                        final label = delta > 0
                            ? '${v['name']} (+₹${delta.toStringAsFixed(0)})'
                            : '${v['name']}';
                        return ChoiceChip(
                          label: Text(label),
                          selected: _selectedVariantIdx == i,
                          onSelected: (_) =>
                              setState(() => _selectedVariantIdx = i),
                        );
                      }),
                    ),
                  ],
                  if (showIngredients && ingredients.isNotEmpty) ...[
                    const SizedBox(height: AppSpacing.md),
                    Text(
                      'Ingredients',
                      style: Theme.of(context).textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: ingredients
                          .map(
                            (ing) => Chip(
                              label: Text(ing),
                              visualDensity: VisualDensity.compact,
                            ),
                          )
                          .toList(),
                    ),
                  ],
                ],
              ),
            ),
          ),

          // Sticky Bottom Stepper + Add to Cart
          Container(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.lg,
              AppSpacing.sm,
              AppSpacing.lg,
              AppSpacing.lg,
            ),
            decoration: BoxDecoration(
              color: Colors.white,
              border: Border(top: BorderSide(color: Colors.grey.shade200)),
            ),
            child: SafeArea(
              top: false,
              child: Row(
                children: [
                  Container(
                    decoration: BoxDecoration(
                      border: Border.all(color: Colors.grey.shade300),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Row(
                      children: [
                        IconButton(
                          icon: const Icon(Icons.remove),
                          onPressed: _qty > 1
                              ? () => setState(() => _qty -= 1)
                              : null,
                        ),
                        Text(
                          '$_qty',
                          style: Theme.of(context)
                              .textTheme
                              .titleMedium
                              ?.copyWith(fontWeight: FontWeight.w700),
                        ),
                        IconButton(
                          icon: const Icon(Icons.add),
                          onPressed: (stock == null || _qty < stock)
                              ? () => setState(() => _qty += 1)
                              : null,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: FilledButton.icon(
                      style: FilledButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      onPressed: isDisabled
                          ? null
                          : () {
                              widget.onAddToCart(
                                _qty,
                                variants.isEmpty
                                    ? null
                                    : variants[_selectedVariantIdx],
                              );
                              Navigator.of(context).pop();
                            },
                      icon: const Icon(Icons.shopping_bag_outlined),
                      label: Text(
                        isDisabled
                            ? 'Sold Out'
                            : 'Add to Cart • ₹${total.toStringAsFixed(2)}',
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 15,
                        ),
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
  }
}

class _PlaceholderHero extends StatelessWidget {
  const _PlaceholderHero({required this.isVeg});
  final bool isVeg;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: isVeg
              ? [const Color(0xFFDCFCE7), const Color(0xFFBBF7D0)]
              : [const Color(0xFFFEE2E2), const Color(0xFFFECACA)],
        ),
      ),
      child: Center(
        child: Icon(
          Icons.dinner_dining_rounded,
          size: 76,
          color: isVeg ? AppColors.success : AppColors.error,
        ),
      ),
    );
  }
}
