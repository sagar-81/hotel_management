import 'package:flutter/material.dart';
import 'package:hotel_management/core/theme/app_colors.dart';
import 'package:hotel_management/core/theme/app_spacing.dart';
import 'package:hotel_management/core/utils/external_launcher.dart';
import 'package:hotel_management/core/widgets/app_card.dart';
import 'package:hotel_management/core/widgets/app_status_badge.dart';

/// Full-screen Product Detail page showing image gallery + zoom lightbox,
/// Veg/Non-Veg green/orange tags, all product metadata, expandable View More /
/// View Less description & ingredients, portion selector, and sticky Add-to-Cart bar.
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
  final void Function(
    int qty,
    Map<String, dynamic>? selectedVariant,
    List<Map<String, dynamic>> selectedAddons,
    String? cookingNote,
  ) onAddToCart;

  @override
  State<ProductDetailSheet> createState() => _ProductDetailSheetState();
}

class _ProductDetailSheetState extends State<ProductDetailSheet> {
  final PageController _pageController = PageController();
  final TextEditingController _noteCtrl = TextEditingController();
  int _pageIndex = 0;
  late int _qty;
  int _selectedVariantIdx = 0;
  final Set<String> _selectedAddonNames = {};
  bool _descExpanded = false;
  bool _ingredientsExpanded = false;

  static const List<String> _quickNoteTags = [
    'Jain (No Onion-Garlic)',
    'Less Spicy',
    'Extra Spicy',
    'No Sugar / Less Sweet',
    'Extra Butter / Cheese',
  ];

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

  List<Map<String, dynamic>> get _addons =>
      (widget.product['addons'] as List<dynamic>? ?? [])
          .whereType<Map<String, dynamic>>()
          .map((e) => Map<String, dynamic>.from(e))
          .toList();

  @override
  void initState() {
    super.initState();
    _qty = widget.initialQty > 0 ? widget.initialQty : 1;
    final defaultIdx = _variants.indexWhere((v) => v['isDefault'] == true);
    if (defaultIdx >= 0) {
      _selectedVariantIdx = defaultIdx;
    }
  }

  @override
  void dispose() {
    _pageController.dispose();
    _noteCtrl.dispose();
    super.dispose();
  }

  double get _addonsTotal {
    var sum = 0.0;
    for (final a in _addons) {
      final name = a['name']?.toString() ?? '';
      if (_selectedAddonNames.contains(name)) {
        sum += double.tryParse(a['price']?.toString() ?? '0') ?? 0;
      }
    }
    return sum;
  }

  double get _unitPrice {
    final base =
        double.tryParse(widget.product['price']?.toString() ?? '0') ?? 0;
    final variantPrice = _variants.isEmpty
        ? base
        : (base +
              (double.tryParse(
                    _variants[_selectedVariantIdx]['priceDelta']?.toString() ??
                        '0',
                  ) ??
                  0))
            .clamp(0.0, 99999999.0);
    return (variantPrice + _addonsTotal).clamp(0.0, 99999999.0);
  }

  String _formatAmount(double amount) =>
      amount == amount.roundToDouble()
          ? amount.toStringAsFixed(0)
          : amount.toStringAsFixed(2);

  String get _currencySymbol =>
      widget.currency.toUpperCase() == 'INR' ? '₹' : '${widget.currency} ';

  void _openFullImageViewer(List<String> images, int initialIndex) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        fullscreenDialog: true,
        builder: (_) => _ImageZoomViewer(
          images: images,
          initialIndex: initialIndex,
          title: widget.product['name']?.toString() ?? 'Dish Photos',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.product;
    final images = _images;
    final variants = _variants;
    final addons = _addons;
    final dietaryType = (p['dietaryType']?.toString() ?? 'VEG').toUpperCase();
    final isVeg = dietaryType == 'VEG' || dietaryType == 'VEGAN';
    final mealCourse = (p['mealCourse']?.toString() ?? 'MAIN_COURSE').toUpperCase();
    final mealLabel =
        mealCourse == 'STARTER' ? 'Starter' : 'Lunch / Main Course';

    final description = p['description']?.toString().trim() ?? '';
    final ingredients = (p['ingredients'] as List<dynamic>? ?? [])
        .map((e) => e.toString().trim())
        .where((e) => e.isNotEmpty)
        .toList();
    final showIngredients = p['showIngredients'] != false;
    final showRatings = p['showRatings'] != false;
    final showVideo = p['showVideo'] == true;
    final videoUrl = p['preparationVideoUrl']?.toString().trim() ?? '';
    final prepMins = p['preparationTimeMins'];
    final spiceLevel = p['spiceLevel']?.toString().trim() ?? '';
    final avgRating = p['averageRating']?.toString();
    final ratingCount = (p['ratingCount'] as num?)?.toInt() ?? 0;
    final stock = (p['stockQuantity'] as num?)?.toInt();
    final isDisabled =
        p['isOutOfStock'] == true ||
        p['isAvailable'] == false ||
        (stock != null && stock <= 0);

    final total = _unitPrice * _qty;
    final accent = isVeg ? const Color(0xFF10B981) : const Color(0xFFF97316);
    final isLongDescription = description.length > 130 ||
        '\n'.allMatches(description).length >= 2;
    final hasManyIngredients = ingredients.length > 6;
    final visibleIngredients = _ingredientsExpanded || !hasManyIngredients
        ? ingredients
        : ingredients.take(6).toList();

    return Scaffold(
      backgroundColor: AppColors.background,
      body: Column(
        children: [
          Expanded(
            child: CustomScrollView(
              slivers: [
                // Full-width Hero AppBar with Image Carousel + Veg Tag
                SliverAppBar(
                  expandedHeight: 300,
                  pinned: true,
                  stretch: true,
                  backgroundColor: const Color(0xFF0F172A),
                  foregroundColor: Colors.white,
                  leading: Padding(
                    padding: const EdgeInsets.all(8),
                    child: CircleAvatar(
                      backgroundColor: Colors.black54,
                      child: IconButton(
                        icon: const Icon(
                          Icons.arrow_back_rounded,
                          color: Colors.white,
                        ),
                        tooltip: 'Back to Menu',
                        onPressed: () => Navigator.of(context).pop(),
                      ),
                    ),
                  ),
                  actions: [
                    if (images.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(right: 12),
                        child: Center(
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 5,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.black54,
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Text(
                              '${_pageIndex + 1} / ${images.length}',
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                  flexibleSpace: FlexibleSpaceBar(
                    background: Stack(
                      fit: StackFit.expand,
                      children: [
                        if (images.isNotEmpty)
                          PageView.builder(
                            controller: _pageController,
                            itemCount: images.length,
                            onPageChanged: (i) =>
                                setState(() => _pageIndex = i),
                            itemBuilder: (_, i) => GestureDetector(
                              onTap: () => _openFullImageViewer(images, i),
                              child: Image.network(
                                images[i],
                                fit: BoxFit.cover,
                                errorBuilder: (_, _, _) =>
                                    _PlaceholderHero(isVeg: isVeg),
                              ),
                            ),
                          )
                        else
                          _PlaceholderHero(isVeg: isVeg),
                        // Top/bottom readability scrim
                        IgnorePointer(
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                begin: Alignment.topCenter,
                                end: Alignment.bottomCenter,
                                colors: [
                                  Colors.black.withValues(alpha: 0.42),
                                  Colors.transparent,
                                  Colors.black.withValues(alpha: 0.55),
                                ],
                              ),
                            ),
                          ),
                        ),
                        // Prev/Next buttons for multi-image desktop/mobile convenience
                        if (images.length > 1) ...[
                          Positioned(
                            left: 10,
                            top: 130,
                            child: IconButton.filled(
                              style: IconButton.styleFrom(
                                backgroundColor: Colors.black45,
                                foregroundColor: Colors.white,
                              ),
                              icon: const Icon(Icons.chevron_left_rounded),
                              onPressed: () {
                                final prev =
                                    (_pageIndex - 1).clamp(0, images.length - 1);
                                _pageController.animateToPage(
                                  prev,
                                  duration: const Duration(milliseconds: 240),
                                  curve: Curves.easeOut,
                                );
                              },
                            ),
                          ),
                          Positioned(
                            right: 10,
                            top: 130,
                            child: IconButton.filled(
                              style: IconButton.styleFrom(
                                backgroundColor: Colors.black45,
                                foregroundColor: Colors.white,
                              ),
                              icon: const Icon(Icons.chevron_right_rounded),
                              onPressed: () {
                                final next = (_pageIndex + 1) % images.length;
                                _pageController.animateToPage(
                                  next,
                                  duration: const Duration(milliseconds: 240),
                                  curve: Curves.easeOut,
                                );
                              },
                            ),
                          ),
                        ],
                        // Bottom badges + zoom hint
                        Positioned(
                          left: 16,
                          right: 16,
                          bottom: 14,
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Row(
                                children: [
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 5,
                                    ),
                                    decoration: BoxDecoration(
                                      color: isVeg
                                          ? const Color(0xFF16A34A)
                                          : const Color(0xFFEA580C),
                                      borderRadius: BorderRadius.circular(20),
                                      boxShadow: [
                                        BoxShadow(
                                          color: Colors.black.withValues(
                                            alpha: 0.25,
                                          ),
                                          blurRadius: 8,
                                        ),
                                      ],
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        const Icon(
                                          Icons.circle,
                                          size: 9,
                                          color: Colors.white,
                                        ),
                                        const SizedBox(width: 6),
                                        Text(
                                          dietaryType,
                                          style: const TextStyle(
                                            color: Colors.white,
                                            fontSize: 11.5,
                                            fontWeight: FontWeight.w800,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 5,
                                    ),
                                    decoration: BoxDecoration(
                                      color: Colors.black54,
                                      borderRadius: BorderRadius.circular(20),
                                    ),
                                    child: Text(
                                      mealLabel,
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              if (images.isNotEmpty)
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 9,
                                    vertical: 5,
                                  ),
                                  decoration: BoxDecoration(
                                    color: Colors.black54,
                                    borderRadius: BorderRadius.circular(20),
                                  ),
                                  child: const Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(
                                        Icons.zoom_out_map_rounded,
                                        color: Colors.white,
                                        size: 14,
                                      ),
                                      SizedBox(width: 4),
                                      Text(
                                        'Tap to zoom',
                                        style: TextStyle(
                                          color: Colors.white,
                                          fontSize: 11,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

                // Thumbnail strip + Full Dish Details
                SliverToBoxAdapter(
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 820),
                      child: Padding(
                        padding: const EdgeInsets.all(AppSpacing.md),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            // Image Thumbnails Row
                            if (images.length > 1) ...[
                              SizedBox(
                                height: 68,
                                child: ListView.separated(
                                  scrollDirection: Axis.horizontal,
                                  itemCount: images.length,
                                  separatorBuilder: (_, _) =>
                                      const SizedBox(width: 10),
                                  itemBuilder: (_, idx) {
                                    final selected = idx == _pageIndex;
                                    return GestureDetector(
                                      onTap: () {
                                        _pageController.animateToPage(
                                          idx,
                                          duration: const Duration(
                                            milliseconds: 240,
                                          ),
                                          curve: Curves.easeOut,
                                        );
                                      },
                                      child: AnimatedContainer(
                                        duration: const Duration(
                                          milliseconds: 180,
                                        ),
                                        width: 68,
                                        decoration: BoxDecoration(
                                          borderRadius:
                                              BorderRadius.circular(12),
                                          border: Border.all(
                                            color: selected
                                                ? AppColors.primary
                                                : Colors.grey.shade300,
                                            width: selected ? 2.5 : 1.2,
                                          ),
                                        ),
                                        clipBehavior: Clip.antiAlias,
                                        child: Image.network(
                                          images[idx],
                                          fit: BoxFit.cover,
                                        ),
                                      ),
                                    );
                                  },
                                ),
                              ),
                              const SizedBox(height: AppSpacing.md),
                            ],

                            // Main Dish Title, Green/Orange Tag & Price Card
                            AppCard(
                              gradient: LinearGradient(
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                                colors: [
                                  Colors.white,
                                  Color.lerp(Colors.white, accent, 0.08)!,
                                ],
                              ),
                              borderColor: accent.withValues(alpha: 0.28),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Row(
                                              children: [
                                                Container(
                                                  padding:
                                                      const EdgeInsets.symmetric(
                                                        horizontal: 8,
                                                        vertical: 3,
                                                      ),
                                                  decoration: BoxDecoration(
                                                    color: accent.withValues(
                                                      alpha: 0.14,
                                                    ),
                                                    borderRadius:
                                                        BorderRadius.circular(
                                                          20,
                                                        ),
                                                    border: Border.all(
                                                      color: accent.withValues(
                                                        alpha: 0.35,
                                                      ),
                                                    ),
                                                  ),
                                                  child: Row(
                                                    mainAxisSize:
                                                        MainAxisSize.min,
                                                    children: [
                                                      Icon(
                                                        Icons.circle,
                                                        size: 8,
                                                        color: accent,
                                                      ),
                                                      const SizedBox(width: 5),
                                                      Text(
                                                        isVeg
                                                            ? 'PURE VEG ($dietaryType)'
                                                            : dietaryType,
                                                        style: TextStyle(
                                                          fontSize: 10.5,
                                                          fontWeight:
                                                              FontWeight.w800,
                                                          color: isVeg
                                                              ? const Color(
                                                                  0xFF047857,
                                                                )
                                                              : const Color(
                                                                  0xFFC2410C,
                                                                ),
                                                        ),
                                                      ),
                                                    ],
                                                  ),
                                                ),
                                              ],
                                            ),
                                            const SizedBox(height: 8),
                                            Text(
                                              p['name']?.toString() ?? 'Dish',
                                              style: Theme.of(context)
                                                  .textTheme
                                                  .headlineSmall
                                                  ?.copyWith(
                                                    fontWeight: FontWeight.w800,
                                                    color: AppColors.textPrimary,
                                                  ),
                                            ),
                                            if ((p['nameLocal']
                                                        ?.toString()
                                                        .trim() ??
                                                    '')
                                                .isNotEmpty) ...[
                                              const SizedBox(height: 2),
                                              Text(
                                                p['nameLocal'].toString().trim(),
                                                style: Theme.of(context)
                                                    .textTheme
                                                    .titleSmall
                                                    ?.copyWith(
                                                      color: AppColors
                                                          .textSecondary,
                                                      fontWeight:
                                                          FontWeight.w600,
                                                    ),
                                              ),
                                            ],
                                          ],
                                        ),
                                      ),
                                      const SizedBox(width: AppSpacing.md),
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 14,
                                          vertical: 8,
                                        ),
                                        decoration: BoxDecoration(
                                          gradient: AppColors.primaryGradient,
                                          borderRadius: BorderRadius.circular(
                                            14,
                                          ),
                                        ),
                                        child: Text(
                                          '$_currencySymbol${_formatAmount(_unitPrice)}',
                                          style: const TextStyle(
                                            color: Colors.white,
                                            fontSize: 18,
                                            fontWeight: FontWeight.w900,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: AppSpacing.sm),
                                  Wrap(
                                    spacing: 8,
                                    runSpacing: 6,
                                    children: [
                                      AppStatusBadge(
                                        label: mealLabel,
                                        tone: AppStatusTone.info,
                                      ),
                                      if (showRatings &&
                                          avgRating != null &&
                                          ratingCount > 0)
                                        AppStatusBadge(
                                          label: '★ $avgRating ($ratingCount)',
                                          tone: AppStatusTone.warning,
                                        ),
                                      if (prepMins != null)
                                        AppStatusBadge(
                                          label: '$prepMins mins prep',
                                          tone: AppStatusTone.info,
                                        ),
                                      if (spiceLevel.isNotEmpty)
                                        AppStatusBadge(
                                          label: spiceLevel.replaceAll(
                                            '_',
                                            ' ',
                                          ),
                                          tone: AppStatusTone.neutral,
                                        ),
                                      if (stock != null && stock > 0)
                                        AppStatusBadge(
                                          label: '$stock plates left',
                                          tone: stock <= 3
                                              ? AppStatusTone.warning
                                              : AppStatusTone.success,
                                        ),
                                      if (isDisabled)
                                        const AppStatusBadge(
                                          label: 'Currently Sold Out',
                                          tone: AppStatusTone.error,
                                        ),
                                    ],
                                  ),
                                ],
                              ),
                            ),

                            // Description with View More / View Less
                            if (description.isNotEmpty) ...[
                              const SizedBox(height: AppSpacing.md),
                              AppCard(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        const Icon(
                                          Icons.description_outlined,
                                          size: 18,
                                          color: AppColors.primary,
                                        ),
                                        const SizedBox(width: 6),
                                        Text(
                                          'About This Dish',
                                          style: Theme.of(context)
                                              .textTheme
                                              .titleSmall
                                              ?.copyWith(
                                                fontWeight: FontWeight.w800,
                                              ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 8),
                                    AnimatedSize(
                                      duration: const Duration(
                                        milliseconds: 220,
                                      ),
                                      alignment: Alignment.topLeft,
                                      child: Text(
                                        description,
                                        maxLines:
                                            (_descExpanded || !isLongDescription)
                                            ? null
                                            : 3,
                                        overflow:
                                            (_descExpanded || !isLongDescription)
                                            ? TextOverflow.visible
                                            : TextOverflow.ellipsis,
                                        style: Theme.of(context)
                                            .textTheme
                                            .bodyMedium
                                            ?.copyWith(
                                              color: AppColors.textSecondary,
                                              height: 1.5,
                                            ),
                                      ),
                                    ),
                                    if (isLongDescription) ...[
                                      const SizedBox(height: 4),
                                      InkWell(
                                        onTap: () => setState(
                                          () => _descExpanded = !_descExpanded,
                                        ),
                                        child: Padding(
                                          padding: const EdgeInsets.symmetric(
                                            vertical: 4,
                                          ),
                                          child: Row(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              Text(
                                                _descExpanded
                                                    ? 'View less'
                                                    : 'View more',
                                                style: const TextStyle(
                                                  color: AppColors.primary,
                                                  fontWeight: FontWeight.w800,
                                                ),
                                              ),
                                              const SizedBox(width: 2),
                                              Icon(
                                                _descExpanded
                                                    ? Icons.keyboard_arrow_up
                                                    : Icons.keyboard_arrow_down,
                                                size: 18,
                                                color: AppColors.primary,
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                            ],

                            // Portion / Variants Selection
                            if (variants.isNotEmpty) ...[
                              const SizedBox(height: AppSpacing.md),
                              AppCard(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        const Icon(
                                          Icons.tune_rounded,
                                          size: 18,
                                          color: AppColors.primary,
                                        ),
                                        const SizedBox(width: 6),
                                        Text(
                                          'Choose Portion / Size',
                                          style: Theme.of(context)
                                              .textTheme
                                              .titleSmall
                                              ?.copyWith(
                                                fontWeight: FontWeight.w800,
                                              ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: AppSpacing.sm),
                                    Wrap(
                                      spacing: 10,
                                      runSpacing: 10,
                                      children: List.generate(variants.length, (
                                        i,
                                      ) {
                                        final v = variants[i];
                                        final base =
                                            double.tryParse(
                                              p['price']?.toString() ?? '0',
                                            ) ??
                                            0;
                                        final delta =
                                            double.tryParse(
                                              v['priceDelta']?.toString() ?? '0',
                                            ) ??
                                            0;
                                        final portionPrice = base + delta;
                                        final selected =
                                            _selectedVariantIdx == i;
                                        return InkWell(
                                          borderRadius: BorderRadius.circular(
                                            12,
                                          ),
                                          onTap: () => setState(
                                            () => _selectedVariantIdx = i,
                                          ),
                                          child: Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 14,
                                              vertical: 10,
                                            ),
                                            decoration: BoxDecoration(
                                              gradient: selected
                                                  ? AppColors.primaryGradient
                                                  : null,
                                              color: selected
                                                  ? null
                                                  : Colors.grey.shade50,
                                              borderRadius:
                                                  BorderRadius.circular(12),
                                              border: Border.all(
                                                color: selected
                                                    ? Colors.transparent
                                                    : Colors.grey.shade300,
                                              ),
                                            ),
                                            child: Text(
                                              '${v['name']} • $_currencySymbol${_formatAmount(portionPrice)}',
                                              style: TextStyle(
                                                color: selected
                                                    ? Colors.white
                                                    : AppColors.textPrimary,
                                                fontWeight: FontWeight.w700,
                                              ),
                                            ),
                                          ),
                                        );
                                      }),
                                    ),
                                  ],
                                ),
                              ),
                            ],

                            // Ingredients with View More / View Less
                            if (showIngredients && ingredients.isNotEmpty) ...[
                              const SizedBox(height: AppSpacing.md),
                              AppCard(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.spaceBetween,
                                      children: [
                                        Row(
                                          children: [
                                            const Icon(
                                              Icons.eco_outlined,
                                              size: 18,
                                              color: Color(0xFF10B981),
                                            ),
                                            const SizedBox(width: 6),
                                            Text(
                                              'Ingredients (${ingredients.length})',
                                              style: Theme.of(context)
                                                  .textTheme
                                                  .titleSmall
                                                  ?.copyWith(
                                                    fontWeight: FontWeight.w800,
                                                  ),
                                            ),
                                          ],
                                        ),
                                        if (hasManyIngredients)
                                          TextButton(
                                            onPressed: () => setState(
                                              () => _ingredientsExpanded =
                                                  !_ingredientsExpanded,
                                            ),
                                            child: Text(
                                              _ingredientsExpanded
                                                  ? 'View less'
                                                  : 'View more (+${ingredients.length - 6})',
                                            ),
                                          ),
                                      ],
                                    ),
                                    const SizedBox(height: AppSpacing.xs),
                                    Wrap(
                                      spacing: 8,
                                      runSpacing: 8,
                                      children: visibleIngredients
                                          .map(
                                            (ing) => Container(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                    horizontal: 10,
                                                    vertical: 5,
                                                  ),
                                              decoration: BoxDecoration(
                                                color: const Color(0xFFECFDF5),
                                                borderRadius:
                                                    BorderRadius.circular(20),
                                                border: Border.all(
                                                  color: const Color(
                                                    0xFFA7F3D0,
                                                  ),
                                                ),
                                              ),
                                              child: Text(
                                                ing,
                                                style: const TextStyle(
                                                  fontSize: 12,
                                                  fontWeight: FontWeight.w600,
                                                  color: Color(0xFF065F46),
                                                ),
                                              ),
                                            ),
                                          )
                                          .toList(),
                                    ),
                                  ],
                                ),
                              ),
                            ],

                            // Add-ons Preview if present
                            if (addons.isNotEmpty) ...[
                              const SizedBox(height: AppSpacing.md),
                              AppCard(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'Optional Add-ons (Tap to include)',
                                      style: Theme.of(context)
                                          .textTheme
                                          .titleSmall
                                          ?.copyWith(
                                            fontWeight: FontWeight.w800,
                                          ),
                                    ),
                                    const SizedBox(height: AppSpacing.xs),
                                    Wrap(
                                      spacing: 8,
                                      runSpacing: 8,
                                      children: addons.map((a) {
                                        final aName =
                                            a['name']?.toString() ?? 'Extra';
                                        final aPrice =
                                            double.tryParse(
                                              a['price']?.toString() ?? '0',
                                            ) ??
                                            0;
                                        final isSelected = _selectedAddonNames
                                            .contains(aName);
                                        return FilterChip(
                                          selected: isSelected,
                                          label: Text(
                                            '$aName (+$_currencySymbol${_formatAmount(aPrice)})',
                                            style: TextStyle(
                                              fontWeight: FontWeight.w700,
                                              color: isSelected
                                                  ? AppColors.primary
                                                  : AppColors.textPrimary,
                                            ),
                                          ),
                                          onSelected: (checked) {
                                            setState(() {
                                              if (checked) {
                                                _selectedAddonNames.add(aName);
                                              } else {
                                                _selectedAddonNames
                                                    .remove(aName);
                                              }
                                            });
                                          },
                                        );
                                      }).toList(),
                                    ),
                                  ],
                                ),
                              ),
                            ],

                            // Cooking Instructions / Taste Preference
                            const SizedBox(height: AppSpacing.md),
                            AppCard(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Cooking Preference / Note (Optional)',
                                    style: Theme.of(context)
                                        .textTheme
                                        .titleSmall
                                        ?.copyWith(fontWeight: FontWeight.w800),
                                  ),
                                  const SizedBox(height: 6),
                                  Wrap(
                                    spacing: 6,
                                    runSpacing: 6,
                                    children: _quickNoteTags.map((tag) {
                                      final active = _noteCtrl.text
                                          .toLowerCase()
                                          .contains(tag.toLowerCase());
                                      return FilterChip(
                                        selected: active,
                                        label: Text(
                                          tag,
                                          style: const TextStyle(
                                            fontSize: 11.5,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                        onSelected: (on) {
                                          setState(() {
                                            final parts = _noteCtrl.text
                                                .split(',')
                                                .map((s) => s.trim())
                                                .where((s) => s.isNotEmpty)
                                                .toList();
                                            if (on) {
                                              if (!parts.any(
                                                (x) =>
                                                    x.toLowerCase() ==
                                                    tag.toLowerCase(),
                                              )) {
                                                parts.add(tag);
                                              }
                                            } else {
                                              parts.removeWhere(
                                                (x) =>
                                                    x.toLowerCase() ==
                                                    tag.toLowerCase(),
                                              );
                                            }
                                            _noteCtrl.text = parts.join(', ');
                                          });
                                        },
                                      );
                                    }).toList(),
                                  ),
                                  const SizedBox(height: 8),
                                  TextField(
                                    controller: _noteCtrl,
                                    decoration: const InputDecoration(
                                      labelText:
                                          'Custom note (e.g. No Onion-Garlic, Extra Spicy)',
                                      prefixIcon: Icon(
                                        Icons.edit_note_rounded,
                                      ),
                                      isDense: true,
                                    ),
                                    onChanged: (_) => setState(() {}),
                                  ),
                                ],
                              ),
                            ),

                            // Preparation Video Link if enabled
                            if (showVideo && videoUrl.isNotEmpty) ...[
                              const SizedBox(height: AppSpacing.md),
                              AppCard(
                                child: ListTile(
                                  contentPadding: EdgeInsets.zero,
                                  leading: CircleAvatar(
                                    backgroundColor:
                                        AppColors.primaryContainer,
                                    child: const Icon(
                                      Icons.play_circle_fill_rounded,
                                      color: AppColors.primary,
                                    ),
                                  ),
                                  title: const Text(
                                    'Preparation Video',
                                    style: TextStyle(
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  subtitle: const Text(
                                    'Watch how our chef prepares this dish',
                                  ),
                                  trailing: const Icon(Icons.open_in_new),
                                  onTap: () => launchExternalContact(
                                    context,
                                    uriString: videoUrl,
                                    displayValue: videoUrl,
                                  ),
                                ),
                              ),
                            ],
                            const SizedBox(height: AppSpacing.lg),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),

          // Sticky Bottom Stepper + Gradient Add to Cart CTA
          Container(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.md,
              AppSpacing.sm,
              AppSpacing.md,
              AppSpacing.md,
            ),
            decoration: BoxDecoration(
              color: Colors.white,
              border: Border(top: BorderSide(color: Colors.grey.shade200)),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.06),
                  blurRadius: 12,
                  offset: const Offset(0, -4),
                ),
              ],
            ),
            child: SafeArea(
              top: false,
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 820),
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
                              icon: const Icon(Icons.remove_rounded),
                              onPressed: _qty > 1
                                  ? () => setState(() => _qty -= 1)
                                  : null,
                            ),
                            Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 4,
                              ),
                              child: Text(
                                '$_qty',
                                style: Theme.of(context)
                                    .textTheme
                                    .titleMedium
                                    ?.copyWith(fontWeight: FontWeight.w800),
                              ),
                            ),
                            IconButton(
                              icon: const Icon(Icons.add_rounded),
                              onPressed: (stock == null || _qty < stock)
                                  ? () => setState(() => _qty += 1)
                                  : null,
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: AppSpacing.md),
                      Expanded(
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            gradient: isDisabled
                                ? null
                                : AppColors.primaryGradient,
                            color: isDisabled ? Colors.grey.shade400 : null,
                            borderRadius: BorderRadius.circular(14),
                            boxShadow: isDisabled
                                ? null
                                : [
                                    BoxShadow(
                                      color: AppColors.primary.withValues(
                                        alpha: 0.3,
                                      ),
                                      blurRadius: 12,
                                      offset: const Offset(0, 4),
                                    ),
                                  ],
                          ),
                          child: FilledButton.icon(
                            style: FilledButton.styleFrom(
                              backgroundColor: Colors.transparent,
                              shadowColor: Colors.transparent,
                              padding: const EdgeInsets.symmetric(vertical: 16),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14),
                              ),
                            ),
                            onPressed: isDisabled
                                ? null
                                : () {
                                    final pickedAddons = addons
                                        .where(
                                          (a) => _selectedAddonNames.contains(
                                            a['name']?.toString() ?? '',
                                          ),
                                        )
                                        .toList();
                                    widget.onAddToCart(
                                      _qty,
                                      variants.isEmpty
                                          ? null
                                          : variants[_selectedVariantIdx],
                                      pickedAddons,
                                      _noteCtrl.text.trim(),
                                    );
                                    Navigator.of(context).pop();
                                  },
                            icon: const Icon(Icons.shopping_bag_outlined),
                            label: Text(
                              isDisabled
                                  ? 'Sold Out'
                                  : 'Add to Cart • $_currencySymbol${_formatAmount(total)}',
                              style: const TextStyle(
                                fontWeight: FontWeight.w800,
                                fontSize: 15,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ImageZoomViewer extends StatelessWidget {
  const _ImageZoomViewer({
    required this.images,
    required this.initialIndex,
    required this.title,
  });

  final List<String> images;
  final int initialIndex;
  final String title;

  @override
  Widget build(BuildContext context) {
    final controller = PageController(initialPage: initialIndex);
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        title: Text(title),
      ),
      body: PageView.builder(
        controller: controller,
        itemCount: images.length,
        itemBuilder: (_, i) => InteractiveViewer(
          minScale: 0.8,
          maxScale: 4.0,
          child: Center(
            child: Image.network(images[i], fit: BoxFit.contain),
          ),
        ),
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
              ? const [Color(0xFF065F46), Color(0xFF10B981)]
              : const [Color(0xFF9A3412), Color(0xFFF97316)],
        ),
      ),
      child: Center(
        child: Icon(
          Icons.dinner_dining_rounded,
          size: 84,
          color: Colors.white.withValues(alpha: 0.9),
        ),
      ),
    );
  }
}
