import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:hotel_management/app/di/injection_container.dart';
import 'package:hotel_management/app/router/app_routes.dart';
import 'package:hotel_management/core/localization/app_localizations.dart';
import 'package:hotel_management/core/network/api_client.dart';
import 'package:hotel_management/core/theme/app_colors.dart';
import 'package:hotel_management/core/theme/app_spacing.dart';
import 'package:hotel_management/core/utils/external_launcher.dart';
import 'package:hotel_management/core/utils/input_validators.dart';
import 'package:hotel_management/core/widgets/app_brand_icon.dart';
import 'package:hotel_management/core/widgets/app_button.dart';
import 'package:hotel_management/core/widgets/app_card.dart';
import 'package:hotel_management/core/widgets/app_loading_indicator.dart';
import 'package:hotel_management/core/widgets/app_state_view.dart';
import 'package:hotel_management/core/widgets/app_status_badge.dart';
import 'package:hotel_management/core/widgets/app_text_field.dart';
import 'package:hotel_management/core/widgets/language_switcher.dart';
import 'package:hotel_management/core/widgets/order_date_time_badge.dart';
import 'package:hotel_management/features/authentication/presentation/bloc/auth_bloc.dart';
import 'package:hotel_management/features/authentication/presentation/bloc/auth_state.dart';
import 'package:hotel_management/features/customer/hotel_menu/data/models/hotel_menu_models.dart';
import 'package:hotel_management/features/customer/hotel_menu/presentation/bloc/hotel_menu_cubit.dart';
import 'package:hotel_management/features/customer/hotel_menu/presentation/bloc/hotel_menu_state.dart';
import 'package:hotel_management/features/customer/hotel_menu/presentation/widgets/order_progress_card.dart';
import 'package:hotel_management/features/customer/hotel_menu/presentation/widgets/product_detail_sheet.dart';

/// Public QR table menu & checkout page powered by [HotelMenuCubit] and typed
/// domain models. No direct API calls or raw JSON key lookups in the UI.
class HotelMenuPage extends StatelessWidget {
  const HotelMenuPage({
    required this.onNavigate,
    super.key,
    this.qrData,
    this.isGuestMode = false,
  });

  final QrDeepLinkData? qrData;
  final ValueChanged<String> onNavigate;
  final bool isGuestMode;

  @override
  Widget build(BuildContext context) {
    return BlocProvider<HotelMenuCubit>(
      create: (_) => HotelMenuCubit(api: sl<ApiClient>())..loadMenu(qrData),
      child: _HotelMenuView(
        qrData: qrData,
        onNavigate: onNavigate,
        isGuestMode: isGuestMode,
      ),
    );
  }
}

class _HotelMenuView extends StatefulWidget {
  const _HotelMenuView({
    required this.onNavigate,
    required this.isGuestMode,
    this.qrData,
  });

  final QrDeepLinkData? qrData;
  final ValueChanged<String> onNavigate;
  final bool isGuestMode;

  @override
  State<_HotelMenuView> createState() => _HotelMenuViewState();
}

class _HotelMenuViewState extends State<_HotelMenuView> {
  final _nameCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final _notesCtrl = TextEditingController();
  final _couponCtrl = TextEditingController();
  final _bannerPageCtrl = PageController();
  int _bannerIndex = 0;

  @override
  void initState() {
    super.initState();
    _prefillGuest();
  }

  @override
  void didUpdateWidget(covariant _HotelMenuView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.qrData?.hotelId != widget.qrData?.hotelId ||
        oldWidget.qrData?.tableId != widget.qrData?.tableId ||
        oldWidget.qrData?.publicToken != widget.qrData?.publicToken) {
      context.read<HotelMenuCubit>().loadMenu(widget.qrData);
    }
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _phoneCtrl.dispose();
    _notesCtrl.dispose();
    _couponCtrl.dispose();
    _bannerPageCtrl.dispose();
    super.dispose();
  }

  Future<void> _prefillGuest() async {
    final authState = context.read<AuthBloc>().state;
    if (authState is AuthAuthenticated) {
      if (_nameCtrl.text.trim().isEmpty &&
          authState.user.fullName.trim().isNotEmpty) {
        _nameCtrl.text = authState.user.fullName.trim();
      }
      final digits = (authState.user.phone ?? '').replaceAll(RegExp(r'\D'), '');
      if (_phoneCtrl.text.trim().isEmpty && digits.length >= 10) {
        _phoneCtrl.text = digits.substring(digits.length - 10);
      }
    }
    final (savedName, savedPhone) =
        await context.read<HotelMenuCubit>().loadSavedGuestInfo();
    if (!mounted) return;
    if (_nameCtrl.text.trim().isEmpty) _nameCtrl.text = savedName;
    if (_phoneCtrl.text.trim().isEmpty) _phoneCtrl.text = savedPhone;
  }

  void _openProductDetail(MenuProduct product, HotelMenuState state) {
    final hotel = state.hotel;
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => ProductDetailSheet(
        product: product.raw,
        currency: hotel?.currency ?? 'INR',
        initialQty: state.productQtyInCart(product.id),
        onAddToCart: (qty, variantJson) {
          final variant = variantJson != null
              ? ProductVariant.fromJson(variantJson)
              : null;
          context.read<HotelMenuCubit>().addToCart(
            product,
            qty: qty,
            variant: variant,
          );
        },
      ),
    );
  }

  Future<void> _submitOrder(HotelMenuCubit cubit, HotelMenuState state) async {
    if (!state.addingToActiveOrder) {
      if (_nameCtrl.text.trim().length < 2) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Please enter your Name.')),
        );
        return;
      }
      if (!AppInputValidators.isValidPhone10(_phoneCtrl.text.trim())) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Please enter a valid 10-digit Mobile Number.'),
          ),
        );
        return;
      }
    }
    final ok = await cubit.submitOrder(
      guestName: _nameCtrl.text.trim(),
      guestPhone: _phoneCtrl.text.trim(),
      notes: _notesCtrl.text.trim(),
    );
    if (ok && mounted) {
      _couponCtrl.clear();
    }
  }

  Future<void> _payOrder({
    required PublicHotelInfo hotel,
    required String orderId,
    required String orderNumber,
    required String totalAmount,
  }) async {
    final upiId = hotel.upiId?.trim() ?? '';
    if (hotel.paymentMode == 'DIRECT_UPI' && upiId.isNotEmpty) {
      final payee = Uri.encodeComponent(
        (hotel.upiPayeeName?.trim().isNotEmpty == true)
            ? hotel.upiPayeeName!
            : hotel.name,
      );
      final note = Uri.encodeComponent('Order $orderNumber');
      final upiUrl =
          'upi://pay?pa=$upiId&pn=$payee&am=$totalAmount&cu=INR&tn=$note';

      await showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Pay via UPI (0% Fee)'),
          content: SizedBox(
            width: 340,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'Pay ₹$totalAmount directly to ${hotel.name} via Google Pay / PhonePe / Paytm',
                  textAlign: TextAlign.center,
                  style: Theme.of(ctx).textTheme.bodySmall,
                ),
                const SizedBox(height: 12),
                FilledButton.icon(
                  onPressed: () => launchExternalContact(
                    ctx,
                    uriString: upiUrl,
                    displayValue: upiId,
                  ),
                  icon: const Icon(Icons.account_balance_wallet_outlined),
                  label: const Text('Open UPI App to Pay'),
                ),
                const SizedBox(height: 12),
                SelectableText(
                  'UPI ID: $upiId',
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 6),
                Text(
                  'Once paid, show confirmation to the hotel staff so they mark the order Paid.',
                  textAlign: TextAlign.center,
                  style: Theme.of(ctx).textTheme.bodySmall,
                ),
              ],
            ),
          ),
          actions: [
            TextButton.icon(
              onPressed: () {
                Clipboard.setData(ClipboardData(text: upiId));
                ScaffoldMessenger.of(ctx).showSnackBar(
                  const SnackBar(content: Text('UPI ID copied!')),
                );
              },
              icon: const Icon(Icons.copy_outlined, size: 16),
              label: const Text('Copy UPI ID'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('Done'),
            ),
          ],
        ),
      );
      return;
    }

    await context.read<HotelMenuCubit>().payOrderViaRazorpay(
      orderId,
      orderNumber,
    );
  }

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<HotelMenuCubit, HotelMenuState>(
      listenWhen: (prev, curr) => prev.snackId != curr.snackId,
      listener: (context, state) {
        if (state.snackMessage != null && state.snackMessage!.isNotEmpty) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(state.snackMessage!),
              backgroundColor: state.snackIsError
                  ? AppColors.error
                  : AppColors.success,
            ),
          );
        }
      },
      builder: (context, state) {
        final content = _buildContent(context, state);
        if (!widget.isGuestMode) return content;
        return Scaffold(
          appBar: AppBar(
            leading: IconButton(
              icon: const Icon(Icons.arrow_back_rounded),
              tooltip: 'Back to Scanner',
              onPressed: () => widget.onNavigate(AppRoutes.login),
            ),
            title: Text(state.hotel?.name ?? 'Hotel Menu'),
            actions: const [
              LanguageSwitcher(),
              SizedBox(width: AppSpacing.xs),
            ],
          ),
          body: content,
        );
      },
    );
  }

  Widget _buildContent(BuildContext context, HotelMenuState state) {
    if (state.isLoading) {
      return const AppLoadingIndicator(message: 'Loading hotel menu...');
    }
    if (state.error != null || state.hotel == null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.qr_code_2, size: 64, color: AppColors.primary),
              const SizedBox(height: AppSpacing.md),
              Text(
                state.error ?? 'Scan a valid table QR code',
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: AppSpacing.md),
              AppButton(
                label: 'Go to QR Scanner',
                fullWidth: false,
                onPressed: () => widget.onNavigate(
                  widget.isGuestMode
                      ? AppRoutes.login
                      : AppRoutes.customerHome,
                ),
              ),
            ],
          ),
        ),
      );
    }

    final cubit = context.read<HotelMenuCubit>();
    final hotel = state.hotel!;
    final currency = hotel.currency;
    final starters = state.products.where((p) => p.isStarter).toList();
    final mains = state.products.where((p) => !p.isStarter).toList();
    final gallery = hotel.galleryImages;
    final bannerHeight = (MediaQuery.sizeOf(context).height * 0.28).clamp(
      215.0,
      290.0,
    );

    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _buildTopCarouselBanner(
            context: context,
            hotel: hotel,
            table: state.table,
            gallery: gallery,
            bannerHeight: bannerHeight,
            starterCount: starters.length,
            mainCount: mains.length,
          ),
          Padding(
            padding: AppSpacing.pagePaddingMobile,
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 1080),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const SizedBox(height: AppSpacing.md),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        ChoiceChip(
                          avatar: const Icon(
                            Icons.restaurant_menu_rounded,
                            size: 17,
                          ),
                          label: Text('Menu (${state.products.length})'),
                          selected: state.activeSection == HotelMenuSection.menu,
                          onSelected: (_) =>
                              cubit.selectSection(HotelMenuSection.menu),
                        ),
                        if (state.activeOrder != null)
                          ChoiceChip(
                            avatar: const Icon(
                              Icons.receipt_long_rounded,
                              size: 17,
                            ),
                            label: Text(
                              'Current Order (${state.activeOrder!.status})',
                            ),
                            selected:
                                state.activeSection ==
                                HotelMenuSection.currentOrder,
                            onSelected: (_) => cubit.selectSection(
                              HotelMenuSection.currentOrder,
                            ),
                          ),
                        if (state.hotelHistory.isNotEmpty)
                          ChoiceChip(
                            avatar: const Icon(Icons.history_rounded, size: 17),
                            label: Text(
                              'Past Orders (${state.hotelHistory.length})',
                            ),
                            selected:
                                state.activeSection ==
                                HotelMenuSection.pastOrders,
                            onSelected: (_) => cubit.selectSection(
                              HotelMenuSection.pastOrders,
                            ),
                          ),
                      ],
                    ),
                    if (state.addingToActiveOrder &&
                        state.activeOrder != null) ...[
                      const SizedBox(height: AppSpacing.sm),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.primaryContainer,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Row(
                          children: [
                            const Icon(
                              Icons.add_circle_outline,
                              color: AppColors.primary,
                              size: 18,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                'Adding more items to Order #${state.activeOrder!.orderNumber}',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.primary,
                                ),
                              ),
                            ),
                            TextButton(
                              onPressed: cubit.cancelAddingToActiveOrder,
                              child: const Text('View Order'),
                            ),
                          ],
                        ),
                      ),
                    ],
                    if (state.activeSection == HotelMenuSection.currentOrder &&
                        state.activeOrder != null) ...[
                      const SizedBox(height: AppSpacing.md),
                      OrderProgressCard(
                        order: state.activeOrder!,
                        currency: currency,
                        onPayNow: () => _payOrder(
                          hotel: hotel,
                          orderId: state.activeOrder!.id,
                          orderNumber: state.activeOrder!.orderNumber,
                          totalAmount: state.activeOrder!.totalAmount,
                        ),
                        onAddMoreItems: cubit.startAddingToActiveOrder,
                        onUpdateTip: cubit.updateActiveOrderTip,
                      ),
                    ],
                    if (state.activeSection == HotelMenuSection.menu) ...[
                      const SizedBox(height: AppSpacing.md),
                      _buildCategoryFilterRow(context, cubit, state),
                      const SizedBox(height: AppSpacing.md),
                      _buildProductGrid(context, cubit, state, currency),
                      if (state.cartCount > 0) ...[
                        const SizedBox(height: AppSpacing.md),
                        _buildCheckoutCard(
                          context,
                          cubit,
                          state,
                          hotel,
                          currency,
                        ),
                      ],
                    ],
                    if (state.activeSection == HotelMenuSection.pastOrders &&
                        state.hotelHistory.isNotEmpty)
                      _buildPastOrdersSection(context, state, hotel, currency),
                    if (state.faqs.isNotEmpty ||
                        (hotel.termsAndConditions?.trim().isNotEmpty == true) ||
                        (hotel.privacyPolicy?.trim().isNotEmpty == true))
                      _buildPoliciesSection(context, hotel, state.faqs),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTopCarouselBanner({
    required BuildContext context,
    required PublicHotelInfo hotel,
    required PublicTableInfo? table,
    required List<String> gallery,
    required double bannerHeight,
    required int starterCount,
    required int mainCount,
  }) {
    final phone = hotel.effectivePhone;
    return ClipRRect(
      borderRadius: const BorderRadius.only(
        bottomLeft: Radius.circular(36),
        bottomRight: Radius.circular(36),
      ),
      child: SizedBox(
        height: bannerHeight,
        width: double.infinity,
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (gallery.isNotEmpty)
              PageView.builder(
                controller: _bannerPageCtrl,
                itemCount: gallery.length,
                onPageChanged: (idx) => setState(() => _bannerIndex = idx),
                itemBuilder: (_, idx) => Image.network(
                  gallery[idx],
                  fit: BoxFit.cover,
                  errorBuilder: (_, _, _) => Container(
                    decoration: const BoxDecoration(
                      gradient: AppColors.primaryGradient,
                    ),
                  ),
                ),
              )
            else
              Container(
                decoration: const BoxDecoration(
                  gradient: AppColors.primaryGradient,
                ),
              ),
            IgnorePointer(
              child: Container(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: gallery.isNotEmpty
                        ? const [Color(0x550F172A), Color(0xCC0F172A)]
                        : const [Colors.transparent, Color(0x220F172A)],
                  ),
                ),
              ),
            ),
            if (gallery.length > 1) ...[
              Positioned(
                left: 10,
                top: bannerHeight / 2 - 20,
                child: IconButton.filled(
                  style: IconButton.styleFrom(
                    backgroundColor: Colors.black45,
                    foregroundColor: Colors.white,
                  ),
                  icon: const Icon(Icons.chevron_left_rounded),
                  onPressed: () {
                    final prev = (_bannerIndex - 1).clamp(0, gallery.length - 1);
                    _bannerPageCtrl.animateToPage(
                      prev,
                      duration: const Duration(milliseconds: 250),
                      curve: Curves.easeOut,
                    );
                  },
                ),
              ),
              Positioned(
                right: 10,
                top: bannerHeight / 2 - 20,
                child: IconButton.filled(
                  style: IconButton.styleFrom(
                    backgroundColor: Colors.black45,
                    foregroundColor: Colors.white,
                  ),
                  icon: const Icon(Icons.chevron_right_rounded),
                  onPressed: () {
                    final next = (_bannerIndex + 1) % gallery.length;
                    _bannerPageCtrl.animateToPage(
                      next,
                      duration: const Duration(milliseconds: 250),
                      curve: Curves.easeOut,
                    );
                  },
                ),
              ),
            ],
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.lg,
                AppSpacing.md,
                AppSpacing.lg,
                AppSpacing.md,
              ),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 1080),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.end,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            width: 64,
                            height: 64,
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(18),
                              boxShadow: const [
                                BoxShadow(
                                  color: Color(0x240F172A),
                                  blurRadius: 12,
                                  offset: Offset(0, 4),
                                ),
                              ],
                            ),
                            clipBehavior: Clip.antiAlias,
                            child: hotel.logoUrl != null &&
                                    hotel.logoUrl!.isNotEmpty
                                ? Image.network(
                                    hotel.logoUrl!,
                                    fit: BoxFit.cover,
                                    errorBuilder: (_, _, _) => const Center(
                                      child: AppBrandIcon(size: 44),
                                    ),
                                  )
                                : const Center(child: AppBrandIcon(size: 44)),
                          ),
                          const SizedBox(width: AppSpacing.md),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  hotel.name,
                                  style: Theme.of(context)
                                      .textTheme
                                      .headlineSmall
                                      ?.copyWith(
                                        color: Colors.white,
                                        fontWeight: FontWeight.w700,
                                      ),
                                ),
                                if (hotel.address != null &&
                                    hotel.address!.isNotEmpty)
                                  Text(
                                    hotel.address!,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 12.5,
                                    ),
                                  ),
                                if (hotel.ownerName != null &&
                                    hotel.ownerName!.isNotEmpty)
                                  Text(
                                    'Owner: ${hotel.ownerName}',
                                    style: const TextStyle(
                                      color: Colors.white70,
                                      fontSize: 12.5,
                                    ),
                                  ),
                                if (phone != null && phone.isNotEmpty)
                                  Text(
                                    'Contact: $phone',
                                    style: const TextStyle(
                                      color: Colors.white70,
                                      fontSize: 12.5,
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      Wrap(
                        spacing: AppSpacing.xs,
                        runSpacing: AppSpacing.xs,
                        children: [
                          _BannerPill(
                            icon: Icons.table_restaurant_outlined,
                            label:
                                'Table ${table?.tableNumber ?? widget.qrData?.tableId ?? '-'}',
                          ),
                          _BannerPill(
                            icon: Icons.restaurant_menu,
                            label:
                                '$starterCount ${context.tr('starter')} • $mainCount ${context.tr('lunch_main')}',
                          ),
                          _BannerPill(
                            icon: Icons.verified_outlined,
                            label: context.tr('no_login_needed'),
                          ),
                        ],
                      ),
                      if (gallery.length > 1) ...[
                        const SizedBox(height: 8),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: List.generate(
                            gallery.length,
                            (i) => Container(
                              width: i == _bannerIndex ? 18 : 7,
                              height: 7,
                              margin: const EdgeInsets.symmetric(horizontal: 3),
                              decoration: BoxDecoration(
                                color: i == _bannerIndex
                                    ? Colors.white
                                    : Colors.white54,
                                borderRadius: BorderRadius.circular(6),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCategoryFilterRow(
    BuildContext context,
    HotelMenuCubit cubit,
    HotelMenuState state,
  ) {
    return Wrap(
      spacing: AppSpacing.xs,
      children: [
        ChoiceChip(
          label: Text(
            '${context.tr('all')} (${state.products.length})',
          ),
          selected: state.selectedCategoryId == 'ALL',
          onSelected: (_) => cubit.selectCategory('ALL'),
        ),
        ...state.categories.map((cat) {
          final count =
              state.products.where((p) => p.categoryId == cat.id).length;
          return ChoiceChip(
            label: Text('${cat.name} ($count)'),
            selected: state.selectedCategoryId == cat.id,
            onSelected: (_) => cubit.selectCategory(cat.id),
          );
        }),
      ],
    );
  }

  Widget _buildProductGrid(
    BuildContext context,
    HotelMenuCubit cubit,
    HotelMenuState state,
    String currency,
  ) {
    final visible = state.visibleProducts;
    if (visible.isEmpty) {
      return AppEmptyState(
        icon: Icons.no_food_outlined,
        title: context.tr('no_dishes'),
        message: 'Ask the hotel vendor to add products to this category.',
      );
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final cols = width >= 860
            ? 3
            : width >= 420
            ? 2
            : 1;
        return GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: cols,
            crossAxisSpacing: AppSpacing.sm,
            mainAxisSpacing: AppSpacing.sm,
            mainAxisExtent: 274,
          ),
          itemCount: visible.length,
          itemBuilder: (context, index) {
            final p = visible[index];
            final qty = state.productQtyInCart(p.id);
            final canAddMore =
                p.stockQuantity == null || qty < p.stockQuantity!;
            final thumbUrl = p.thumbnailUrl;

            return AppCard(
              padding: EdgeInsets.zero,
              onTap: () => _openProductDetail(p, state),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SizedBox(
                    height: 122,
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        if (thumbUrl != null && thumbUrl.isNotEmpty)
                          ClipRRect(
                            borderRadius: const BorderRadius.vertical(
                              top: Radius.circular(14),
                            ),
                            child: Image.network(
                              thumbUrl,
                              fit: BoxFit.cover,
                              errorBuilder: (_, _, _) => Container(
                                color: p.isVeg
                                    ? AppColors.successContainer
                                    : AppColors.errorContainer,
                                child: Icon(
                                  p.isStarter
                                      ? Icons.tapas_rounded
                                      : Icons.dinner_dining_rounded,
                                  color: p.isVeg
                                      ? AppColors.success
                                      : AppColors.error,
                                  size: 38,
                                ),
                              ),
                            ),
                          )
                        else
                          Container(
                            decoration: BoxDecoration(
                              color: p.isVeg
                                  ? AppColors.successContainer
                                  : AppColors.errorContainer,
                              borderRadius: const BorderRadius.vertical(
                                top: Radius.circular(14),
                              ),
                            ),
                            child: Icon(
                              p.isStarter
                                  ? Icons.tapas_rounded
                                  : Icons.dinner_dining_rounded,
                              color: p.isVeg
                                  ? AppColors.success
                                  : AppColors.error,
                              size: 38,
                            ),
                          ),
                        Positioned(
                          top: 8,
                          left: 8,
                          child: AppStatusBadge(
                            label: p.dietaryType,
                            tone: p.isVeg
                                ? AppStatusTone.success
                                : AppStatusTone.error,
                          ),
                        ),
                        if (p.images.length > 1)
                          Positioned(
                            bottom: 6,
                            right: 6,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 7,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.black87,
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Text(
                                '+${p.images.length}',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 10.5,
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
                      padding: const EdgeInsets.all(10),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            p.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context).textTheme.titleSmall
                                ?.copyWith(fontWeight: FontWeight.w700),
                          ),
                          if (p.description != null &&
                              p.description!.trim().isNotEmpty) ...[
                            const SizedBox(height: 2),
                            Text(
                              p.description!,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                          ],
                          const Spacer(),
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  '$currency ${p.price.toStringAsFixed(2)}',
                                  style: Theme.of(context).textTheme.titleSmall
                                      ?.copyWith(
                                        color: AppColors.priceAccent,
                                        fontWeight: FontWeight.w800,
                                      ),
                                ),
                              ),
                              if (p.isDisabled)
                                const AppStatusBadge(
                                  label: 'Sold Out',
                                  tone: AppStatusTone.error,
                                )
                              else if (qty == 0)
                                FilledButton(
                                  style: FilledButton.styleFrom(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 14,
                                      vertical: 6,
                                    ),
                                    minimumSize: Size.zero,
                                  ),
                                  onPressed: () {
                                    if (p.variants.isNotEmpty) {
                                      _openProductDetail(p, state);
                                    } else {
                                      cubit.addToCart(p);
                                    }
                                  },
                                  child: Text(
                                    p.variants.isNotEmpty
                                        ? 'Select'
                                        : context.tr('add'),
                                  ),
                                )
                              else
                                Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    IconButton(
                                      icon: const Icon(
                                        Icons.remove_circle_outline,
                                        size: 20,
                                      ),
                                      padding: EdgeInsets.zero,
                                      constraints: const BoxConstraints(),
                                      onPressed: () =>
                                          cubit.decrementProductInCart(p.id),
                                    ),
                                    Padding(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 6,
                                      ),
                                      child: Text(
                                        '$qty',
                                        style: Theme.of(
                                          context,
                                        ).textTheme.titleSmall,
                                      ),
                                    ),
                                    IconButton(
                                      icon: const Icon(
                                        Icons.add_circle_outline,
                                        size: 20,
                                      ),
                                      padding: EdgeInsets.zero,
                                      constraints: const BoxConstraints(),
                                      onPressed: canAddMore
                                          ? () {
                                              if (p.variants.isNotEmpty) {
                                                _openProductDetail(p, state);
                                              } else {
                                                cubit.addToCart(p);
                                              }
                                            }
                                          : null,
                                    ),
                                  ],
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
    );
  }

  Widget _buildCheckoutCard(
    BuildContext context,
    HotelMenuCubit cubit,
    HotelMenuState state,
    PublicHotelInfo hotel,
    String currency,
  ) {
    final taxable = (state.cartTotal - state.couponDiscount).clamp(
      0.0,
      double.infinity,
    );
    final gstPct = hotel.gstEnabled ? hotel.gstPercentage : 0.0;
    final gstAmt = (taxable * gstPct) / 100;
    final platformFee =
        hotel.platformFeeEnabled ? hotel.platformFeeAmount : 0.0;
    final grandTotal = taxable + gstAmt + platformFee + state.tipAmount;

    return AppCard(
      borderColor: AppColors.primary,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Your Order (${state.cartCount} items • $currency ${state.cartTotal.toStringAsFixed(2)})',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          if (!state.addingToActiveOrder) ...[
            const SizedBox(height: AppSpacing.sm),
            AppTextField(
              controller: _nameCtrl,
              label: context.tr('your_name'),
              prefixIcon: Icons.person_outline,
            ),
            const SizedBox(height: AppSpacing.sm),
            AppTextField(
              controller: _phoneCtrl,
              label: context.tr('mobile_number'),
              prefixIcon: Icons.phone_outlined,
              keyboardType: TextInputType.phone,
              inputFormatters: AppInputValidators.phoneFormatters,
              maxLength: 10,
            ),
            const SizedBox(height: AppSpacing.sm),
            AppTextField(
              controller: _notesCtrl,
              label: context.tr('kitchen_notes'),
              prefixIcon: Icons.note_outlined,
            ),
            const SizedBox(height: AppSpacing.sm),
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Expanded(
                  child: AppTextField(
                    controller: _couponCtrl,
                    label: 'Coupon Code (optional)',
                    prefixIcon: Icons.local_offer_outlined,
                    enabled: state.appliedCoupon == null,
                  ),
                ),
                const SizedBox(width: AppSpacing.xs),
                if (state.appliedCoupon == null)
                  AppButton(
                    label: state.applyingCoupon ? '...' : 'Apply',
                    fullWidth: false,
                    onPressed: state.applyingCoupon
                        ? null
                        : () => cubit.applyCoupon(_couponCtrl.text),
                  )
                else
                  OutlinedButton(
                    onPressed: () {
                      _couponCtrl.clear();
                      cubit.removeCoupon();
                    },
                    child: const Text('Remove'),
                  ),
              ],
            ),
            if (state.couponError != null) ...[
              const SizedBox(height: 4),
              Text(
                state.couponError!,
                style: TextStyle(
                  color: Theme.of(context).colorScheme.error,
                  fontSize: 12,
                ),
              ),
            ],
          ],
          const SizedBox(height: AppSpacing.sm),
          Text(
            'Tip for Hotel (Optional)',
            style: Theme.of(
              context,
            ).textTheme.labelMedium?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              for (final amt in [0.0, 10.0, 20.0, 50.0, 100.0])
                ChoiceChip(
                  label: Text(amt == 0 ? 'No Tip' : '₹${amt.toInt()}'),
                  selected: state.tipAmount == amt,
                  onSelected: (_) => cubit.setTipAmount(amt),
                ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          Container(
            padding: const EdgeInsets.all(AppSpacing.sm),
            decoration: BoxDecoration(
              color: Colors.grey.shade50,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.grey.shade200),
            ),
            child: Column(
              children: [
                _CheckoutBillRow(
                  'Item Subtotal',
                  '₹${state.cartTotal.toStringAsFixed(2)}',
                ),
                if (state.couponDiscount > 0 && state.appliedCoupon != null)
                  _CheckoutBillRow(
                    'Coupon (${state.appliedCoupon!.code})',
                    '- ₹${state.couponDiscount.toStringAsFixed(2)}',
                    color: AppColors.success,
                  ),
                if (hotel.gstEnabled && gstAmt > 0) ...[
                  _CheckoutBillRow(
                    'CGST (${(gstPct / 2).toStringAsFixed(1)}%)',
                    '₹${(gstAmt / 2).toStringAsFixed(2)}',
                  ),
                  _CheckoutBillRow(
                    'SGST (${(gstPct / 2).toStringAsFixed(1)}%)',
                    '₹${(gstAmt / 2).toStringAsFixed(2)}',
                  ),
                ],
                if (hotel.platformFeeEnabled && platformFee > 0)
                  _CheckoutBillRow(
                    'Platform Fee',
                    '₹${platformFee.toStringAsFixed(2)}',
                  ),
                if (state.tipAmount > 0)
                  _CheckoutBillRow(
                    'Tip for Hotel',
                    '₹${state.tipAmount.toStringAsFixed(2)}',
                    color: AppColors.success,
                  ),
                const Divider(height: 12),
                _CheckoutBillRow(
                  'Grand Total',
                  '₹${grandTotal.toStringAsFixed(2)}',
                  bold: true,
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          AppButton(
            label: state.submittingOrder
                ? 'Sending...'
                : state.addingToActiveOrder && state.activeOrder != null
                ? 'Add to Order #${state.activeOrder!.orderNumber}'
                : context.tr('place_order'),
            icon: Icons.check_circle_outline,
            onPressed: state.submittingOrder
                ? null
                : () => _submitOrder(cubit, state),
          ),
        ],
      ),
    );
  }

  Widget _buildPastOrdersSection(
    BuildContext context,
    HotelMenuState state,
    PublicHotelInfo hotel,
    String currency,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: AppSpacing.lg),
        Text(
          'Past Orders at ${hotel.name}',
          style: Theme.of(context).textTheme.titleMedium,
        ),
        const SizedBox(height: AppSpacing.sm),
        ...state.hotelHistory.map(
          (h) => Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.xs),
            child: AppCard(
              child: ListTile(
                title: Text('#${h.orderNumber} • ${h.tableLabel}'),
                subtitle: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('$currency ${h.totalAmount}'),
                    if (h.createdAt != null && h.createdAt!.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      OrderDateTimeBadge(timestamp: h.createdAt, compact: true),
                    ],
                  ],
                ),
                trailing: h.isPaid
                    ? const AppStatusBadge(
                        label: 'PAID',
                        tone: AppStatusTone.success,
                      )
                    : AppButton(
                        label: 'Pay Now',
                        fullWidth: false,
                        onPressed: () => _payOrder(
                          hotel: hotel,
                          orderId: h.orderId,
                          orderNumber: h.orderNumber,
                          totalAmount: h.totalAmount,
                        ),
                      ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildPoliciesSection(
    BuildContext context,
    PublicHotelInfo hotel,
    List<HotelFaqItem> faqs,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: AppSpacing.lg),
        Text(
          '${hotel.name} • FAQs, Terms & Privacy',
          style: Theme.of(context).textTheme.titleMedium,
        ),
        const SizedBox(height: AppSpacing.sm),
        if (faqs.isNotEmpty)
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Frequently Asked Questions',
                  style: Theme.of(
                    context,
                  ).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 6),
                ...faqs.map(
                  (f) => ExpansionTile(
                    tilePadding: EdgeInsets.zero,
                    title: Text(
                      f.question,
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    children: [
                      Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: Align(
                          alignment: Alignment.centerLeft,
                          child: Text(
                            f.answer,
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        if (hotel.termsAndConditions?.trim().isNotEmpty == true) ...[
          const SizedBox(height: AppSpacing.xs),
          AppCard(
            child: ExpansionTile(
              tilePadding: EdgeInsets.zero,
              leading: const Icon(
                Icons.description_outlined,
                color: AppColors.primary,
              ),
              title: const Text(
                'Terms & Conditions',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
              children: [
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      hotel.termsAndConditions!,
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
        if (hotel.privacyPolicy?.trim().isNotEmpty == true) ...[
          const SizedBox(height: AppSpacing.xs),
          AppCard(
            child: ExpansionTile(
              tilePadding: EdgeInsets.zero,
              leading: const Icon(
                Icons.privacy_tip_outlined,
                color: AppColors.primary,
              ),
              title: const Text(
                'Privacy Policy',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
              children: [
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      hotel.privacyPolicy!,
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

class _BannerPill extends StatelessWidget {
  const _BannerPill({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(AppSpacing.radiusFull),
        border: Border.all(color: Colors.white.withValues(alpha: 0.25)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: Colors.white),
          const SizedBox(width: 6),
          Text(
            label,
            style: Theme.of(context).textTheme.labelMedium?.copyWith(
              color: Colors.white,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

class _CheckoutBillRow extends StatelessWidget {
  const _CheckoutBillRow(
    this.label,
    this.value, {
    this.bold = false,
    this.color,
  });

  final String label;
  final String value;
  final bool bold;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final style = Theme.of(context).textTheme.bodySmall?.copyWith(
      fontWeight: bold ? FontWeight.w800 : FontWeight.w500,
      fontSize: bold ? 14 : 12.5,
      color: color ?? (bold ? AppColors.primary : null),
    );
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: style),
          Text(value, style: style),
        ],
      ),
    );
  }
}
