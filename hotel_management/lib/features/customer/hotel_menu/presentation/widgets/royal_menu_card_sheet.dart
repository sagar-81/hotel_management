import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:hotel_management/core/theme/app_colors.dart';
import 'package:hotel_management/core/theme/app_spacing.dart';
import 'package:hotel_management/features/customer/hotel_menu/data/models/hotel_menu_models.dart';
import 'package:hotel_management/features/customer/hotel_menu/presentation/bloc/hotel_menu_cubit.dart';
import 'package:hotel_management/features/customer/hotel_menu/presentation/bloc/hotel_menu_state.dart';

/// Interactive "Old Raja Type" Royal Menu Card with 20 products per page,
/// hotel logo & name header, outlined dish rows with prices & +Add buttons,
/// and 3D animated page turns.
class RoyalMenuCardDialog extends StatefulWidget {
  const RoyalMenuCardDialog({
    required this.hotel,
    required this.currencySymbol,
    required this.onTapProduct,
    required this.onAddWithVariants,
    super.key,
  });

  final PublicHotelInfo hotel;
  final String currencySymbol;
  final ValueChanged<MenuProduct> onTapProduct;
  final ValueChanged<MenuProduct> onAddWithVariants;

  @override
  State<RoyalMenuCardDialog> createState() => _RoyalMenuCardDialogState();
}

class _RoyalMenuCardDialogState extends State<RoyalMenuCardDialog> {
  static const int _itemsPerPage = 20;
  static const Color _royalBurgundy = Color(0xFF6B1D2F);
  static const Color _royalNavy = Color(0xFF172554);
  static const Color _royalGold = Color(0xFFB45309);
  static const Color _royalGoldLight = Color(0xFFF59E0B);

  final PageController _pageController = PageController();
  int _currentPage = 0;
  double _pageOffset = 0.0;
  bool _loadingAll = true;

  @override
  void initState() {
    super.initState();
    _pageController.addListener(() {
      if (!mounted) return;
      setState(() {
        _pageOffset = _pageController.page ?? _currentPage.toDouble();
      });
    });
    _ensureAllProductsLoaded();
  }

  Future<void> _ensureAllProductsLoaded() async {
    await context.read<HotelMenuCubit>().fetchAllProductsForMenuCard();
    if (mounted) setState(() => _loadingAll = false);
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  void _goToPage(int page) {
    _pageController.animateToPage(
      page,
      duration: const Duration(milliseconds: 480),
      curve: Curves.easeInOutCubic,
    );
  }

  String _priceDisplay(MenuProduct p) {
    final sym = widget.currencySymbol;
    if (p.variants.isNotEmpty) {
      final prices = p.variants
          .map((v) => (p.price + v.priceDelta).clamp(0.0, 999999.0))
          .toList()
        ..sort();
      final low = prices.first.toStringAsFixed(0);
      final high = prices.last.toStringAsFixed(0);
      return low == high ? '$sym$low' : '$sym$low – $sym$high';
    }
    return '$sym${p.price.toStringAsFixed(0)}';
  }

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<HotelMenuCubit, HotelMenuState>(
      builder: (context, state) {
        final cubit = context.read<HotelMenuCubit>();
        final products = state.products;
        final totalPages =
            products.isEmpty ? 1 : (products.length / _itemsPerPage).ceil();
        final safePage = _currentPage.clamp(0, totalPages - 1);

        final startIdx = products.isEmpty ? 0 : (safePage * _itemsPerPage) + 1;
        final endIdx = ((safePage + 1) * _itemsPerPage).clamp(0, products.length);

        return Dialog(
          backgroundColor: Colors.transparent,
          insetPadding: const EdgeInsets.symmetric(horizontal: 6, vertical: 10),
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: 1120,
              maxHeight: MediaQuery.sizeOf(context).height * 0.94,
            ),
            child: Container(
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Color(0xFFFFFDF7), Color(0xFFFCF3DC)],
                ),
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: _royalBurgundy, width: 3.5),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.35),
                    blurRadius: 28,
                    offset: const Offset(0, 14),
                  ),
                ],
              ),
              child: Container(
                margin: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: _royalGold, width: 1.5),
                ),
                child: Column(
                  children: [
                    // Royal Top Header: Logo + Hotel Name ONLY
                    Container(
                      padding: const EdgeInsets.fromLTRB(14, 12, 10, 12),
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          colors: [_royalNavy, _royalBurgundy],
                        ),
                        borderRadius: const BorderRadius.vertical(
                          top: Radius.circular(10),
                        ),
                        border: const Border(
                          bottom: BorderSide(color: _royalGoldLight, width: 1.5),
                        ),
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 48,
                            height: 48,
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(
                                color: _royalGoldLight,
                                width: 1.6,
                              ),
                            ),
                            clipBehavior: Clip.antiAlias,
                            child: widget.hotel.logoUrl != null &&
                                    widget.hotel.logoUrl!.isNotEmpty
                                ? Image.network(
                                    widget.hotel.logoUrl!,
                                    fit: BoxFit.cover,
                                    errorBuilder: (_, _, _) => const Icon(
                                      Icons.workspace_premium_rounded,
                                      color: _royalBurgundy,
                                    ),
                                  )
                                : const Icon(
                                    Icons.workspace_premium_rounded,
                                    color: _royalBurgundy,
                                  ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  widget.hotel.name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontFamily: 'Georgia',
                                    color: Color(0xFFFEF3C7),
                                    fontSize: 18,
                                    fontWeight: FontWeight.w900,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                const Text(
                                  '⚜ ROYAL MENU CARD ⚜',
                                  style: TextStyle(
                                    color: Color(0xFFFCD34D),
                                    fontSize: 11,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: 1.3,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          IconButton(
                            onPressed: () => Navigator.of(context).pop(),
                            icon: const Icon(
                              Icons.close_rounded,
                              color: Color(0xFFFEF3C7),
                            ),
                          ),
                        ],
                      ),
                    ),

                    if (_loadingAll)
                      const LinearProgressIndicator(
                        minHeight: 2.5,
                        color: _royalGoldLight,
                        backgroundColor: Color(0xFFFEF3C7),
                      ),

                    // Animated 3D PageView (20 products per page)
                    Expanded(
                      child: products.isEmpty
                          ? const Center(
                              child: Padding(
                                padding: EdgeInsets.all(24),
                                child: Text(
                                  'No dishes found in this menu yet.',
                                  style: TextStyle(fontWeight: FontWeight.w700),
                                ),
                              ),
                            )
                          : PageView.builder(
                              controller: _pageController,
                              itemCount: totalPages,
                              onPageChanged: (p) =>
                                  setState(() => _currentPage = p),
                              itemBuilder: (ctx, pageIdx) {
                                final delta = pageIdx - _pageOffset;
                                final clamped = delta.clamp(-1.0, 1.0);
                                final pageItems = products
                                    .skip(pageIdx * _itemsPerPage)
                                    .take(_itemsPerPage)
                                    .toList();

                                final catMap = {
                                  for (final c in state.categories) c.id: c.name,
                                };

                                return Transform(
                                  alignment: clamped >= 0
                                      ? Alignment.centerLeft
                                      : Alignment.centerRight,
                                  transform: Matrix4.identity()
                                    ..setEntry(3, 2, 0.0012)
                                    ..rotateY(clamped * 0.42),
                                  child: Opacity(
                                    opacity: (1 - clamped.abs() * 0.35)
                                        .clamp(0.4, 1.0),
                                    child: ListView.separated(
                                      padding: const EdgeInsets.all(12),
                                      itemCount: pageItems.length,
                                      separatorBuilder: (_, _) =>
                                          const SizedBox(height: 6),
                                      itemBuilder: (_, idx) {
                                        final p = pageItems[idx];
                                        final globalNo =
                                            pageIdx * _itemsPerPage + idx + 1;
                                        final qty = state.productQtyInCart(p.id);
                                        final catName = catMap[p.categoryId];
                                        final imgUrl = p.thumbnailUrl;

                                        return InkWell(
                                          borderRadius:
                                              BorderRadius.circular(12),
                                          onTap: () => widget.onTapProduct(p),
                                          child: Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 10,
                                              vertical: 8,
                                            ),
                                            decoration: BoxDecoration(
                                              color: Colors.white
                                                  .withValues(alpha: 0.94),
                                              borderRadius:
                                                  BorderRadius.circular(12),
                                              border: Border.all(
                                                color: const Color(0xFFD6C59C),
                                                width: 1.2,
                                              ),
                                              boxShadow: [
                                                BoxShadow(
                                                  color: const Color(0xFFB45309)
                                                      .withValues(alpha: 0.08),
                                                  blurRadius: 8,
                                                  offset: const Offset(0, 2),
                                                ),
                                              ],
                                            ),
                                            child: Row(
                                              children: [
                                                Stack(
                                                  children: [
                                                    Container(
                                                      width: 58,
                                                      height: 58,
                                                      decoration: BoxDecoration(
                                                        color: const Color(
                                                          0xFFFEF3C7,
                                                        ),
                                                        borderRadius:
                                                            BorderRadius.circular(
                                                              10,
                                                            ),
                                                        border: Border.all(
                                                          color: const Color(
                                                            0xFFD6C59C,
                                                          ),
                                                        ),
                                                      ),
                                                      clipBehavior:
                                                          Clip.antiAlias,
                                                      child: imgUrl != null &&
                                                              imgUrl.isNotEmpty
                                                          ? Image.network(
                                                              imgUrl,
                                                              fit: BoxFit.cover,
                                                              errorBuilder:
                                                                  (_, _, _) =>
                                                                      const Icon(
                                                                Icons
                                                                    .restaurant_menu_rounded,
                                                                color:
                                                                    _royalGold,
                                                                size: 26,
                                                              ),
                                                            )
                                                          : const Icon(
                                                              Icons
                                                                  .restaurant_menu_rounded,
                                                              color: _royalGold,
                                                              size: 26,
                                                            ),
                                                    ),
                                                    Positioned(
                                                      top: 3,
                                                      left: 3,
                                                      child: Container(
                                                        padding:
                                                            const EdgeInsets
                                                                .symmetric(
                                                          horizontal: 5,
                                                          vertical: 1.5,
                                                        ),
                                                        decoration: BoxDecoration(
                                                          color: _royalBurgundy
                                                              .withValues(
                                                            alpha: 0.9,
                                                          ),
                                                          borderRadius:
                                                              BorderRadius
                                                                  .circular(5),
                                                        ),
                                                        child: Text(
                                                          '$globalNo',
                                                          style:
                                                              const TextStyle(
                                                            color: Colors.white,
                                                            fontSize: 9.5,
                                                            fontWeight:
                                                                FontWeight.w800,
                                                          ),
                                                        ),
                                                      ),
                                                    ),
                                                    Positioned(
                                                      bottom: 3,
                                                      right: 3,
                                                      child: Container(
                                                        width: 13,
                                                        height: 13,
                                                        decoration: BoxDecoration(
                                                          color: Colors.white,
                                                          borderRadius:
                                                              BorderRadius
                                                                  .circular(3),
                                                          border: Border.all(
                                                            color: p.isVeg
                                                                ? const Color(
                                                                    0xFF15803D,
                                                                  )
                                                                : const Color(
                                                                    0xFFC2410C,
                                                                  ),
                                                            width: 1.3,
                                                          ),
                                                        ),
                                                        child: Center(
                                                          child: CircleAvatar(
                                                            radius: 3,
                                                            backgroundColor:
                                                                p.isVeg
                                                                    ? const Color(
                                                                        0xFF15803D,
                                                                      )
                                                                    : const Color(
                                                                        0xFFC2410C,
                                                                      ),
                                                          ),
                                                        ),
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                                const SizedBox(width: 10),
                                                Expanded(
                                                  child: Column(
                                                    crossAxisAlignment:
                                                        CrossAxisAlignment
                                                            .start,
                                                    children: [
                                                      Text(
                                                        p.name,
                                                        maxLines: 2,
                                                        overflow: TextOverflow
                                                            .ellipsis,
                                                        style: const TextStyle(
                                                          fontFamily: 'Georgia',
                                                          fontWeight:
                                                              FontWeight.w800,
                                                          fontSize: 14,
                                                          height: 1.2,
                                                          color:
                                                              Color(0xFF1F2937),
                                                        ),
                                                      ),
                                                      if ((p.nameLocal !=
                                                                  null &&
                                                              p.nameLocal!
                                                                  .trim()
                                                                  .isNotEmpty) ||
                                                          catName != null)
                                                        Padding(
                                                          padding:
                                                              const EdgeInsets
                                                                  .only(
                                                            top: 2,
                                                          ),
                                                          child: Text(
                                                            [
                                                              if (p.nameLocal !=
                                                                      null &&
                                                                  p.nameLocal!
                                                                      .trim()
                                                                      .isNotEmpty)
                                                                p.nameLocal!
                                                                    .trim(),
                                                              ?catName,
                                                            ].join(' • '),
                                                            maxLines: 1,
                                                            overflow:
                                                                TextOverflow
                                                                    .ellipsis,
                                                            style: TextStyle(
                                                              fontSize: 11,
                                                              color: Colors.grey
                                                                  .shade700,
                                                              fontWeight:
                                                                  FontWeight
                                                                      .w600,
                                                            ),
                                                          ),
                                                        ),
                                                      const SizedBox(height: 3),
                                                      Wrap(
                                                        spacing: 6,
                                                        runSpacing: 4,
                                                        crossAxisAlignment:
                                                            WrapCrossAlignment
                                                                .center,
                                                        children: [
                                                          Text(
                                                            _priceDisplay(p),
                                                            style:
                                                                const TextStyle(
                                                              fontWeight:
                                                                  FontWeight
                                                                      .w900,
                                                              fontSize: 13,
                                                              color: _royalNavy,
                                                            ),
                                                          ),
                                                          if (p.variants
                                                              .isNotEmpty)
                                                            Container(
                                                              padding:
                                                                  const EdgeInsets
                                                                      .symmetric(
                                                                horizontal: 6,
                                                                vertical: 1.5,
                                                              ),
                                                              decoration:
                                                                  BoxDecoration(
                                                                color: const Color(
                                                                  0xFFFEF3C7,
                                                                ),
                                                                borderRadius:
                                                                    BorderRadius
                                                                        .circular(
                                                                  6,
                                                                ),
                                                                border: Border
                                                                    .all(
                                                                  color: const Color(
                                                                    0xFFF59E0B,
                                                                  ),
                                                                ),
                                                              ),
                                                              child: Text(
                                                                p.variants
                                                                    .map(
                                                                      (v) =>
                                                                          v.name,
                                                                    )
                                                                    .take(2)
                                                                    .join(
                                                                      ' / ',
                                                                    ),
                                                                style:
                                                                    const TextStyle(
                                                                  fontSize: 10,
                                                                  fontWeight:
                                                                      FontWeight
                                                                          .w800,
                                                                  color:
                                                                      _royalGold,
                                                                ),
                                                              ),
                                                            ),
                                                        ],
                                                      ),
                                                    ],
                                                  ),
                                                ),
                                                const SizedBox(width: 8),
                                                if (p.isDisabled)
                                                  const Text(
                                                    'Out',
                                                    style: TextStyle(
                                                      fontSize: 11,
                                                      fontWeight:
                                                          FontWeight.w800,
                                                      color: AppColors.error,
                                                    ),
                                                  )
                                                else if (qty == 0)
                                                  OutlinedButton(
                                                    style: OutlinedButton
                                                        .styleFrom(
                                                      foregroundColor:
                                                          _royalBurgundy,
                                                      side: const BorderSide(
                                                        color: _royalGold,
                                                      ),
                                                      padding: const EdgeInsets
                                                          .symmetric(
                                                        horizontal: 10,
                                                        vertical: 5,
                                                      ),
                                                      minimumSize: Size.zero,
                                                      tapTargetSize:
                                                          MaterialTapTargetSize
                                                              .shrinkWrap,
                                                    ),
                                                    onPressed: () {
                                                      if (p.variants
                                                          .isNotEmpty) {
                                                        widget
                                                            .onAddWithVariants(
                                                          p,
                                                        );
                                                      } else {
                                                        cubit
                                                            .incrementProductInCart(
                                                          p,
                                                        );
                                                      }
                                                    },
                                                    child: const Text(
                                                      '+ Add',
                                                      style: TextStyle(
                                                        fontWeight:
                                                            FontWeight.w800,
                                                        fontSize: 12,
                                                      ),
                                                    ),
                                                  )
                                                else
                                                  Container(
                                                    decoration: BoxDecoration(
                                                      color: _royalBurgundy,
                                                      borderRadius:
                                                          BorderRadius.circular(
                                                            8,
                                                          ),
                                                    ),
                                                    child: Row(
                                                      mainAxisSize:
                                                          MainAxisSize.min,
                                                      children: [
                                                        InkWell(
                                                          onTap: () => cubit
                                                              .decrementProductInCart(
                                                            p.id,
                                                          ),
                                                          child: const Padding(
                                                            padding: EdgeInsets
                                                                .symmetric(
                                                              horizontal: 6,
                                                              vertical: 4,
                                                            ),
                                                            child: Icon(
                                                              Icons
                                                                  .remove_rounded,
                                                              size: 15,
                                                              color:
                                                                  Colors.white,
                                                            ),
                                                          ),
                                                        ),
                                                        Text(
                                                          '$qty',
                                                          style:
                                                              const TextStyle(
                                                            color: Colors.white,
                                                            fontWeight:
                                                                FontWeight.w900,
                                                            fontSize: 12,
                                                          ),
                                                        ),
                                                        InkWell(
                                                          onTap: () {
                                                            if (p.variants
                                                                .isNotEmpty) {
                                                              widget
                                                                  .onAddWithVariants(
                                                                p,
                                                              );
                                                            } else {
                                                              cubit
                                                                  .incrementProductInCart(
                                                                p,
                                                              );
                                                            }
                                                          },
                                                          child: const Padding(
                                                            padding: EdgeInsets
                                                                .symmetric(
                                                              horizontal: 6,
                                                              vertical: 4,
                                                            ),
                                                            child: Icon(
                                                              Icons.add_rounded,
                                                              size: 15,
                                                              color:
                                                                  Colors.white,
                                                            ),
                                                          ),
                                                        ),
                                                      ],
                                                    ),
                                                  ),
                                              ],
                                            ),
                                          ),
                                        );
                                      },
                                    ),
                                  ),
                                );
                              },
                            ),
                    ),

                    // Bottom Animated Page Turn Footer
                    Container(
                      padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFFFDF7),
                        borderRadius: const BorderRadius.vertical(
                          bottom: Radius.circular(10),
                        ),
                        border: Border(
                          top: BorderSide(
                            color: _royalGold.withValues(alpha: 0.45),
                          ),
                        ),
                      ),
                      child: Row(
                        children: [
                          OutlinedButton.icon(
                            style: OutlinedButton.styleFrom(
                              foregroundColor: _royalBurgundy,
                              side: const BorderSide(color: _royalGold),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 8,
                              ),
                            ),
                            onPressed: safePage > 0
                                ? () => _goToPage(safePage - 1)
                                : null,
                            icon: const Icon(
                              Icons.arrow_back_ios_new_rounded,
                              size: 14,
                            ),
                            label: const Text('Prev'),
                          ),
                          Expanded(
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  'Page ${safePage + 1} of $totalPages',
                                  style: const TextStyle(
                                    fontFamily: 'Georgia',
                                    fontWeight: FontWeight.w900,
                                    fontSize: 13,
                                    color: _royalBurgundy,
                                  ),
                                ),
                                if (products.isNotEmpty)
                                  Text(
                                    'Dishes $startIdx–$endIdx of ${products.length}',
                                    style: TextStyle(
                                      fontSize: 10.5,
                                      color: Colors.grey.shade700,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                              ],
                            ),
                          ),
                          FilledButton.icon(
                            style: FilledButton.styleFrom(
                              backgroundColor: _royalBurgundy,
                              foregroundColor: const Color(0xFFFEF3C7),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 8,
                              ),
                            ),
                            onPressed: safePage < totalPages - 1
                                ? () => _goToPage(safePage + 1)
                                : null,
                            icon: const Text('Next'),
                            label: const Icon(
                              Icons.arrow_forward_ios_rounded,
                              size: 14,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (state.cartCount > 0)
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(
                          horizontal: AppSpacing.md,
                          vertical: 8,
                        ),
                        decoration: const BoxDecoration(
                          color: _royalNavy,
                          borderRadius: BorderRadius.vertical(
                            bottom: Radius.circular(10),
                          ),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              'Cart: ${state.cartCount} item(s) • ${widget.currencySymbol}${state.cartTotal.toStringAsFixed(0)}',
                              style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            TextButton(
                              style: TextButton.styleFrom(
                                foregroundColor: const Color(0xFFFCD34D),
                              ),
                              onPressed: () => Navigator.of(context).pop(),
                              child: const Text(
                                'Done / Checkout →',
                                style: TextStyle(fontWeight: FontWeight.w900),
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
