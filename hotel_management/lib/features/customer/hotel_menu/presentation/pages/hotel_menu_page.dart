import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:hotel_management/app/di/injection_container.dart';
import 'package:hotel_management/app/router/app_routes.dart';
import 'package:hotel_management/core/localization/app_localizations.dart';
import 'package:hotel_management/core/network/api_client.dart';
import 'package:hotel_management/core/network/api_endpoints.dart';
import 'package:hotel_management/core/services/royal_bill_service.dart';
import 'package:hotel_management/core/services/voice_order_service.dart';
import 'package:hotel_management/core/theme/app_colors.dart';
import 'package:hotel_management/core/theme/app_spacing.dart';
import 'package:hotel_management/core/utils/external_launcher.dart';
import 'package:hotel_management/core/utils/input_validators.dart';
import 'package:hotel_management/core/widgets/app_brand_icon.dart';
import 'package:hotel_management/core/widgets/app_button.dart';
import 'package:hotel_management/core/widgets/app_card.dart';
import 'package:hotel_management/core/widgets/app_dialog.dart';
import 'package:hotel_management/core/widgets/app_loading_indicator.dart';
import 'package:hotel_management/core/widgets/app_state_view.dart';
import 'package:hotel_management/core/widgets/app_status_badge.dart';
import 'package:hotel_management/core/widgets/app_svg_icon.dart';
import 'package:hotel_management/core/widgets/app_text_field.dart';
import 'package:hotel_management/core/widgets/language_switcher.dart';
import 'package:hotel_management/core/widgets/order_date_time_badge.dart';
import 'package:hotel_management/features/authentication/presentation/bloc/auth_bloc.dart';
import 'package:hotel_management/features/authentication/presentation/bloc/auth_state.dart';
import 'package:hotel_management/features/customer/hotel_menu/data/models/hotel_menu_models.dart';
import 'package:hotel_management/features/customer/hotel_menu/presentation/bloc/hotel_menu_cubit.dart';
import 'package:hotel_management/features/customer/hotel_menu/presentation/bloc/hotel_menu_state.dart';
import 'package:hotel_management/features/customer/hotel_menu/presentation/pages/hotel_detail_page.dart';
import 'package:hotel_management/features/customer/hotel_menu/presentation/widgets/order_progress_card.dart';
import 'package:hotel_management/features/customer/hotel_menu/presentation/widgets/product_detail_sheet.dart';
import 'package:hotel_management/features/customer/hotel_menu/presentation/widgets/royal_menu_card_sheet.dart';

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
  final _searchCtrl = TextEditingController();
  final _scrollCtrl = ScrollController();
  final _bannerPageCtrl = PageController();
  int _bannerIndex = 0;
  String? _checkoutValidationError;
  String? _shownTimingPopupKey;

  @override
  void initState() {
    super.initState();
    _prefillGuest();
    _scrollCtrl.addListener(_onMenuScroll);
  }

  void _onMenuScroll() {
    if (!_scrollCtrl.hasClients) return;
    final pos = _scrollCtrl.position;
    if (pos.pixels >= pos.maxScrollExtent - 280) {
      context.read<HotelMenuCubit>().loadMoreProducts();
    }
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
    _searchCtrl.dispose();
    _scrollCtrl.removeListener(_onMenuScroll);
    _scrollCtrl.dispose();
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
    final (savedName, savedPhone) = await context
        .read<HotelMenuCubit>()
        .loadSavedGuestInfo();
    if (!mounted) return;
    if (_nameCtrl.text.trim().isEmpty) _nameCtrl.text = savedName;
    if (_phoneCtrl.text.trim().isEmpty) _phoneCtrl.text = savedPhone;
  }

  Future<void> _showPortionPickerSheet(
    MenuProduct product,
    HotelMenuCubit cubit,
    String currencySymbol,
  ) async {
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Container(
        padding: const EdgeInsets.all(AppSpacing.lg),
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
        child: SafeArea(
          top: false,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Select Portion • ${product.name}',
                      style: Theme.of(ctx).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close),
                    onPressed: () => Navigator.of(ctx).pop(),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.xs),
              ...product.variants.map((v) {
                final vPrice = (product.price + v.priceDelta).clamp(
                  0.0,
                  99999999.0,
                );
                final formatted = vPrice == vPrice.roundToDouble()
                    ? vPrice.toStringAsFixed(0)
                    : vPrice.toStringAsFixed(2);
                return Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(14),
                    onTap: () {
                      cubit.incrementProductInCart(product, variant: v);
                      Navigator.of(ctx).pop();
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 12,
                      ),
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          colors: [Color(0xFFFFFFFF), Color(0xFFF1F6FF)],
                        ),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: AppColors.primary.withValues(alpha: 0.25),
                        ),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              v.name,
                              style: const TextStyle(
                                fontWeight: FontWeight.w800,
                                fontSize: 15,
                              ),
                            ),
                          ),
                          Text(
                            '$currencySymbol$formatted',
                            style: const TextStyle(
                              fontWeight: FontWeight.w900,
                              fontSize: 15,
                              color: AppColors.primary,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 5,
                            ),
                            decoration: BoxDecoration(
                              gradient: AppColors.primaryGradient,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: const Text(
                              '+ ADD',
                              style: TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w800,
                                fontSize: 12,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              }),
            ],
          ),
        ),
      ),
    );
  }

  void _openHotelDetail(
    PublicHotelInfo hotel,
    PublicTableInfo? table,
    List<HotelFaqItem> faqs,
  ) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        fullscreenDialog: true,
        builder: (_) => HotelDetailPage(hotel: hotel, table: table, faqs: faqs),
      ),
    );
  }

  Future<void> _handleBackNavigation(
    BuildContext context,
    HotelMenuCubit cubit,
    HotelMenuState state,
  ) async {
    if (state.activeSection != HotelMenuSection.menu) {
      cubit.selectSection(HotelMenuSection.menu);
      return;
    }
    if (state.searchQuery.trim().isNotEmpty || state.activeFilterCount > 0) {
      _searchCtrl.clear();
      cubit.clearSearchAndFilters();
      return;
    }
    final hotelName = state.hotel?.name ?? 'Hotel Menu';
    final msg = state.cartCount > 0
        ? 'You have ${state.cartCount} item(s) in your cart. Do you want to exit?'
        : 'Do you want to exit $hotelName?';
    final shouldExit = await AppDialog.showConfirmation(
      context,
      title: 'Exit $hotelName?',
      message: msg,
      confirmLabel: 'Exit',
      cancelLabel: 'Stay',
      isDestructive: true,
      icon: Icons.exit_to_app_rounded,
    );
    if (!shouldExit || !context.mounted) return;
    if (widget.isGuestMode) {
      widget.onNavigate(AppRoutes.login);
    } else {
      widget.onNavigate(AppRoutes.customerHome);
    }
  }

  void _openRoyalMenuCard(
    BuildContext context,
    HotelMenuCubit cubit,
    HotelMenuState state,
    PublicHotelInfo hotel,
    String currency,
  ) {
    final currencySymbol = currency.toUpperCase() == 'INR' ? '₹' : '$currency ';
    showDialog<void>(
      context: context,
      builder: (_) => BlocProvider<HotelMenuCubit>.value(
        value: cubit,
        child: RoyalMenuCardDialog(
          hotel: hotel,
          currencySymbol: currencySymbol,
          onTapProduct: (p) => _openProductDetail(p, cubit.state),
          onAddWithVariants: (p) =>
              _showPortionPickerSheet(p, cubit, currencySymbol),
        ),
      ),
    );
  }

  void _openProductDetail(MenuProduct product, HotelMenuState state) {
    final hotel = state.hotel;
    final cubit = context.read<HotelMenuCubit>();
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        fullscreenDialog: true,
        builder: (_) => ProductDetailSheet(
          product: product.raw,
          currency: hotel?.currency ?? 'INR',
          initialQty: state.productQtyInCart(product.id),
          onAddToCart: (qty, variantJson, addonJsons, cookingNote) {
            final variant = variantJson != null
                ? ProductVariant.fromJson(variantJson)
                : null;
            final addons = addonJsons.map(ProductAddon.fromJson).toList();
            cubit.addToCart(
              product,
              qty: qty,
              variant: variant,
              addons: addons,
              cookingNote: cookingNote,
            );
          },
        ),
      ),
    );
  }

  Future<void> _submitOrder(
    HotelMenuCubit cubit,
    HotelMenuState state, {
    VoidCallback? onOrderSubmitted,
    void Function(String? err)? onValidationChanged,
  }) async {
    setState(() => _checkoutValidationError = null);
    onValidationChanged?.call(null);

    if (!state.addingToActiveOrder) {
      if (_nameCtrl.text.trim().length < 2) {
        const msg = 'Please enter your Name.';
        setState(() => _checkoutValidationError = msg);
        onValidationChanged?.call(msg);
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text(msg)));
        return;
      }
      if (!AppInputValidators.isValidPhone10(_phoneCtrl.text.trim())) {
        const msg = 'Please enter a valid 10-digit Mobile Number.';
        setState(() => _checkoutValidationError = msg);
        onValidationChanged?.call(msg);
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text(msg)));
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
      setState(() => _checkoutValidationError = null);
      onOrderSubmitted?.call();
      if (_scrollCtrl.hasClients) {
        _scrollCtrl.animateTo(
          0,
          duration: const Duration(milliseconds: 350),
          curve: Curves.easeOutCubic,
        );
      }
    }
  }

  Future<void> _payOrder({
    required PublicHotelInfo hotel,
    required String orderId,
    required String orderNumber,
    required String totalAmount,
  }) async {
    final upiId = hotel.upiId?.trim() ?? '';
    final parsedAmt = double.tryParse(totalAmount) ?? 0.0;
    final formattedAmt = parsedAmt > 0
        ? parsedAmt.toStringAsFixed(2)
        : totalAmount;
    if (upiId.isNotEmpty &&
        (hotel.paymentMode == 'DIRECT_UPI' ||
            hotel.paymentMode != 'RAZORPAY')) {
      final payee = Uri.encodeComponent(
        (hotel.upiPayeeName?.trim().isNotEmpty == true)
            ? hotel.upiPayeeName!
            : hotel.name,
      );
      final note = Uri.encodeComponent('Order $orderNumber');
      final upiUrl =
          'upi://pay?pa=$upiId&pn=$payee&am=$formattedAmt&cu=INR&tn=$note';
      final cubit = context.read<HotelMenuCubit>();
      final qrSvgFuture = cubit.fetchUpiQrSvg(upiUrl);

      await showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Pay via UPI (0% Fee)'),
          content: SizedBox(
            width: 340,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFFECFDF5),
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(color: const Color(0xFFA7F3D0)),
                    ),
                    child: Text(
                      'Exact Amount Locked: ₹$formattedAmt • 0% Commission',
                      style: const TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w800,
                        color: Color(0xFF047857),
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Pay ₹$formattedAmt directly to ${hotel.name} via Google Pay / PhonePe / Paytm',
                    textAlign: TextAlign.center,
                    style: Theme.of(ctx).textTheme.bodySmall,
                  ),
                  const SizedBox(height: 12),
                  FutureBuilder<String?>(
                    future: qrSvgFuture,
                    builder: (_, snap) {
                      if (snap.connectionState == ConnectionState.waiting) {
                        return const Padding(
                          padding: EdgeInsets.symmetric(vertical: 16),
                          child: SizedBox(
                            width: 28,
                            height: 28,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          ),
                        );
                      }
                      final svg = snap.data;
                      if (svg == null || svg.isEmpty) {
                        return const SizedBox.shrink();
                      }
                      return Column(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(
                                color: AppColors.primary.withValues(
                                  alpha: 0.25,
                                ),
                                width: 1.5,
                              ),
                            ),
                            child: SvgPicture.string(
                              svg,
                              width: 170,
                              height: 170,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'Scan QR using GPay / PhonePe / Paytm',
                            style: Theme.of(ctx).textTheme.labelSmall?.copyWith(
                              color: AppColors.primary,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 10),
                        ],
                      );
                    },
                  ),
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
          ),
          actions: [
            TextButton.icon(
              onPressed: () {
                Clipboard.setData(ClipboardData(text: upiId));
                ScaffoldMessenger.of(
                  ctx,
                ).showSnackBar(const SnackBar(content: Text('UPI ID copied!')));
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

  void _maybeShowTimingPopup(PublicHotelInfo hotel) {
    final timing = hotel.evaluateLiveTiming();
    if (!timing.hasHours) return;
    if (timing.isOpen && !timing.isClosingSoon) return;

    final popupKey = '${hotel.id}:${timing.status}';
    if (_shownTimingPopupKey == popupKey) return;
    _shownTimingPopupKey = popupKey;

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final isClosed = !timing.isOpen;
      showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          icon: CircleAvatar(
            radius: 28,
            backgroundColor:
                (isClosed ? AppColors.error : const Color(0xFFF59E0B))
                    .withValues(alpha: 0.14),
            child: Icon(
              isClosed
                  ? Icons.store_mall_directory_outlined
                  : Icons.access_time_filled_rounded,
              color: isClosed ? AppColors.error : const Color(0xFFD97706),
              size: 30,
            ),
          ),
          title: Text(
            isClosed ? 'Hotel is Closed' : 'Closing Soon!',
            textAlign: TextAlign.center,
            style: const TextStyle(fontWeight: FontWeight.w800),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                timing.message ??
                    (isClosed
                        ? 'This hotel is currently closed for new orders.'
                        : 'Hotel will close soon.'),
                textAlign: TextAlign.center,
              ),
              if (timing.openTimeLabel != null &&
                  timing.closeTimeLabel != null) ...[
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.grey.shade100,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    'Hours: ${timing.openTimeLabel} – ${timing.closeTimeLabel}',
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 12.5,
                    ),
                  ),
                ),
              ],
            ],
          ),
          actions: [
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: isClosed
                    ? AppColors.error
                    : const Color(0xFFD97706),
              ),
              onPressed: () => Navigator.of(ctx).pop(),
              child: Text(isClosed ? 'View Menu Only' : 'Got It'),
            ),
          ],
        ),
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<HotelMenuCubit, HotelMenuState>(
      listenWhen: (prev, curr) =>
          prev.snackId != curr.snackId ||
          prev.hotel != curr.hotel ||
          prev.isLoading != curr.isLoading,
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
        if (!state.isLoading && state.hotel != null) {
          _maybeShowTimingPopup(state.hotel!);
        }
      },
      builder: (context, state) {
        final cubit = context.read<HotelMenuCubit>();
        final content = _buildContent(context, state);
        final floatingBtn =
            (!state.isLoading &&
                state.hotel != null &&
                state.hotelHistory.isNotEmpty)
            ? FloatingActionButton.extended(
                onPressed: () => _openPastOrdersSheet(
                  context,
                  cubit,
                  state,
                  state.hotel!,
                  state.hotel!.currency,
                ),
                backgroundColor: const Color(0xFF1E3A8A),
                foregroundColor: Colors.white,
                icon: const Icon(Icons.history_rounded),
                label: Text(
                  'Past Orders (${state.hotelHistory.length})',
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
              )
            : null;
        final bottomBar = _buildStickyBottomBar(context, cubit, state);

        final Widget scaffold = !widget.isGuestMode
            ? Scaffold(
                backgroundColor: Colors.transparent,
                floatingActionButton: floatingBtn,
                bottomNavigationBar: bottomBar,
                body: content,
              )
            : Scaffold(
                floatingActionButton: floatingBtn,
                bottomNavigationBar: bottomBar,
                appBar: AppBar(
                  foregroundColor: Colors.white,
                  flexibleSpace: Container(
                    decoration: const BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [
                          Color(0xFF0F172A),
                          Color(0xFF1E3A8A),
                          Color(0xFF1D4ED8),
                        ],
                      ),
                    ),
                  ),
                  leading: IconButton(
                    icon: const Icon(Icons.arrow_back_rounded),
                    tooltip: 'Back',
                    onPressed: () =>
                        _handleBackNavigation(context, cubit, state),
                  ),
                  title: InkWell(
                    onTap: state.hotel == null
                        ? null
                        : () => _openHotelDetail(
                            state.hotel!,
                            state.table,
                            state.faqs,
                          ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            state.hotel?.name ?? 'Hotel Menu',
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        if (state.hotel != null)
                          const Icon(
                            Icons.info_outline_rounded,
                            color: Colors.white70,
                            size: 18,
                          ),
                      ],
                    ),
                  ),
                  actions: const [
                    LanguageSwitcher(),
                    SizedBox(width: AppSpacing.xs),
                  ],
                ),
                body: content,
              );

        return PopScope(
          canPop: false,
          onPopInvokedWithResult: (didPop, _) {
            if (didPop) return;
            _handleBackNavigation(context, cubit, state);
          },
          child: scaffold,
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
                  widget.isGuestMode ? AppRoutes.login : AppRoutes.customerHome,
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
      controller: _scrollCtrl,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _buildTopCarouselBanner(
            context: context,
            hotel: hotel,
            table: state.table,
            faqs: state.faqs,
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
                    Builder(
                      builder: (context) {
                        final timing = hotel.evaluateLiveTiming();
                        if (!timing.hasHours) return const SizedBox.shrink();
                        final isClosed = !timing.isOpen;
                        final isSoon = timing.isClosingSoon;
                        final bgColor = isClosed
                            ? const Color(0xFFFEF2F2)
                            : isSoon
                            ? const Color(0xFFFFFBEB)
                            : const Color(0xFFECFDF5);
                        final borderColor = isClosed
                            ? AppColors.error.withValues(alpha: 0.4)
                            : isSoon
                            ? const Color(0xFFF59E0B).withValues(alpha: 0.45)
                            : const Color(0xFF10B981).withValues(alpha: 0.35);
                        final textColor = isClosed
                            ? AppColors.error
                            : isSoon
                            ? const Color(0xFFB45309)
                            : const Color(0xFF047857);
                        final text = (isClosed || isSoon)
                            ? (timing.message ??
                                  'Hours: ${timing.openTimeLabel} – ${timing.closeTimeLabel}')
                            : 'Open Now • ${timing.openTimeLabel} – ${timing.closeTimeLabel}';
                        return Padding(
                          padding: const EdgeInsets.only(bottom: AppSpacing.xs),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 8,
                            ),
                            decoration: BoxDecoration(
                              color: bgColor,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: borderColor),
                            ),
                            child: Row(
                              children: [
                                Icon(
                                  isClosed
                                      ? Icons.lock_clock_rounded
                                      : isSoon
                                      ? Icons.warning_amber_rounded
                                      : Icons.schedule_rounded,
                                  size: 18,
                                  color: textColor,
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    text,
                                    style: TextStyle(
                                      color: textColor,
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        ActionChip(
                          avatar: const AppSvgIcon(
                            assetPath: AppSvgAssets.navMenu,
                            size: 18,
                            withShadow: false,
                          ),
                          backgroundColor: const Color(0xFF6B1D2F),
                          side: const BorderSide(
                            color: Color(0xFFB45309),
                            width: 1.2,
                          ),
                          label: const Text(
                            'See Menu Card',
                            style: TextStyle(
                              fontFamily: 'Georgia',
                              fontWeight: FontWeight.w900,
                              color: Color(0xFFFEF3C7),
                            ),
                          ),
                          onPressed: () => _openRoyalMenuCard(
                            context,
                            cubit,
                            state,
                            hotel,
                            currency,
                          ),
                        ),
                        if (state.activeOrder != null) ...[
                          ChoiceChip(
                            avatar: const AppSvgIcon(
                              assetPath: AppSvgAssets.navMenu,
                              size: 17,
                              withShadow: false,
                            ),
                            label: Text('Menu (${state.products.length})'),
                            selected:
                                state.activeSection == HotelMenuSection.menu,
                            onSelected: (_) =>
                                cubit.selectSection(HotelMenuSection.menu),
                          ),
                          ChoiceChip(
                            avatar: const AppSvgIcon(
                              assetPath: AppSvgAssets.navOrders,
                              size: 17,
                              withShadow: false,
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
                        ],
                        if (state.table != null)
                          FilterChip(
                            avatar: Icon(
                              Icons.groups_rounded,
                              size: 17,
                              color: state.groupCartEnabled
                                  ? Colors.white
                                  : const Color(0xFF047857),
                            ),
                            selected: state.groupCartEnabled,
                            selectedColor: const Color(0xFF059669),
                            backgroundColor: const Color(0xFFECFDF5),
                            side: BorderSide(
                              color: const Color(
                                0xFF10B981,
                              ).withValues(alpha: 0.45),
                            ),
                            label: Text(
                              state.groupCartEnabled
                                  ? 'Group Cart LIVE'
                                  : 'Group Table Cart',
                              style: TextStyle(
                                fontWeight: FontWeight.w800,
                                color: state.groupCartEnabled
                                    ? Colors.white
                                    : const Color(0xFF065F46),
                              ),
                            ),
                            onSelected: (_) => cubit.toggleGroupCart(),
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
                        hotelName: hotel.name,
                        upiId: hotel.upiId,
                        upiPayeeName: hotel.upiPayeeName,
                        googleReviewUrl: hotel.googleReviewUrl,
                        onPayNow: () => _payOrder(
                          hotel: hotel,
                          orderId: state.activeOrder!.id,
                          orderNumber: state.activeOrder!.orderNumber,
                          totalAmount: state.activeOrder!.totalAmount,
                        ),
                        onAddMoreItems: cubit.startAddingToActiveOrder,
                        onUpdateTip: cubit.updateActiveOrderTip,
                        onViewBill: () {
                          final active = state.activeOrder!;
                          final tableLbl = state.table != null
                              ? 'Table ${state.table!.tableNumber}'
                              : null;
                          RoyalBillService.showBillDialog(
                            context,
                            hotel: BillHotelProfile.fromPublicHotelInfo(hotel),
                            order: BillOrderData.fromCustomerOrder(
                              active,
                              tableLabel: tableLbl,
                            ),
                          );
                        },
                        onDownloadBill: () {
                          final active = state.activeOrder!;
                          final tableLbl = state.table != null
                              ? 'Table ${state.table!.tableNumber}'
                              : null;
                          RoyalBillService.downloadBill(
                            context,
                            hotel: BillHotelProfile.fromPublicHotelInfo(hotel),
                            order: BillOrderData.fromCustomerOrder(
                              active,
                              tableLabel: tableLbl,
                            ),
                          );
                        },
                      ),
                    ],
                    if (state.activeSection == HotelMenuSection.menu) ...[
                      const SizedBox(height: AppSpacing.md),
                      _buildSearchAndFilterBar(context, cubit, state),
                      const SizedBox(height: AppSpacing.sm),
                      _buildProductGrid(context, cubit, state, currency),
                      if (state.isLoadingMore)
                        const Padding(
                          padding: EdgeInsets.symmetric(vertical: 16),
                          child: Center(
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                ),
                                SizedBox(width: 10),
                                Text('Loading more dishes...'),
                              ],
                            ),
                          ),
                        )
                      else if (state.hasMoreVisibleProducts)
                        Padding(
                          padding: const EdgeInsets.only(top: AppSpacing.sm),
                          child: Center(
                            child: OutlinedButton.icon(
                              onPressed: cubit.loadMoreProducts,
                              icon: const Icon(Icons.expand_more_rounded),
                              label: const Text('Load More Dishes'),
                            ),
                          ),
                        ),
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
                    const SizedBox(height: AppSpacing.md),
                    // Bottom Quick Access: Past Orders & Khata / Udhar
                    AppCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Your Orders & Khata / Udhar',
                            style: Theme.of(context).textTheme.titleSmall
                                ?.copyWith(fontWeight: FontWeight.w800),
                          ),
                          const SizedBox(height: 8),
                          Wrap(
                            spacing: 10,
                            runSpacing: 8,
                            children: [
                              if (state.hotelHistory.isNotEmpty)
                                ActionChip(
                                  avatar: const AppSvgIcon(
                                    assetPath: AppSvgAssets.navOrders,
                                    size: 17,
                                    withShadow: false,
                                  ),
                                  backgroundColor: const Color(0xFFEFF6FF),
                                  side: BorderSide(
                                    color: AppColors.primary.withValues(
                                      alpha: 0.3,
                                    ),
                                  ),
                                  label: Text(
                                    'Past Orders (${state.hotelHistory.length})',
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w700,
                                      color: Color(0xFF1E3A8A),
                                    ),
                                  ),
                                  onPressed: () => _openPastOrdersSheet(
                                    context,
                                    cubit,
                                    state,
                                    hotel,
                                    currency,
                                  ),
                                ),
                              ActionChip(
                                avatar: const AppSvgIcon(
                                  assetPath: AppSvgAssets.navPayments,
                                  size: 17,
                                  withShadow: false,
                                ),
                                backgroundColor: const Color(0xFFFFFBEB),
                                side: const BorderSide(
                                  color: Color(0xFFFCD34D),
                                ),
                                label: const Text(
                                  'Khata / Udhar',
                                  style: TextStyle(
                                    fontWeight: FontWeight.w700,
                                    color: Color(0xFF92400E),
                                  ),
                                ),
                                onPressed: () =>
                                    _openCustomerKhataSheet(context, hotel),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    if (state.faqs.isNotEmpty ||
                        (hotel.termsAndConditions?.trim().isNotEmpty == true) ||
                        (hotel.privacyPolicy?.trim().isNotEmpty == true))
                      _buildPoliciesSection(context, hotel, state.faqs),
                    if (state.hotelHistory.isNotEmpty ||
                        state.cartCount > 0 ||
                        state.activeOrder != null)
                      const SizedBox(height: 92),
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
    required List<HotelFaqItem> faqs,
    required List<String> gallery,
    required double bannerHeight,
    required int starterCount,
    required int mainCount,
  }) {
    final phone = hotel.effectivePhone;
    final displayAddress = hotel.fullFormattedAddress.isNotEmpty
        ? hotel.fullFormattedAddress
        : (hotel.address ?? '');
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
                itemBuilder: (_, idx) => GestureDetector(
                  onTap: () => _openHotelDetail(hotel, table, faqs),
                  child: Image.network(
                    gallery[idx],
                    fit: BoxFit.cover,
                    errorBuilder: (_, _, _) => Container(
                      decoration: const BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [
                            Color(0xFF0F172A),
                            Color(0xFF1E3A8A),
                            Color(0xFF2447FF),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              )
            else
              Container(
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      Color(0xFF0F172A),
                      Color(0xFF1E3A8A),
                      Color(0xFF2447FF),
                    ],
                  ),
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
                    final prev = (_bannerIndex - 1).clamp(
                      0,
                      gallery.length - 1,
                    );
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
                      InkWell(
                        onTap: () => _openHotelDetail(hotel, table, faqs),
                        borderRadius: BorderRadius.circular(16),
                        child: Row(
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
                              child:
                                  hotel.logoUrl != null &&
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
                                  Row(
                                    children: [
                                      Expanded(
                                        child: Text(
                                          hotel.name,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: Theme.of(context)
                                              .textTheme
                                              .headlineSmall
                                              ?.copyWith(
                                                color: Colors.white,
                                                fontWeight: FontWeight.w700,
                                              ),
                                        ),
                                      ),
                                      const Icon(
                                        Icons.chevron_right_rounded,
                                        color: Colors.white70,
                                      ),
                                    ],
                                  ),
                                  if (displayAddress.isNotEmpty)
                                    Text(
                                      displayAddress,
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
                            icon: Icons.info_outline_rounded,
                            label: 'Hotel Photos & Details',
                            onTap: () => _openHotelDetail(hotel, table, faqs),
                          ),
                          _BannerPill(
                            icon: Icons.notifications_active_outlined,
                            label: 'Call Waiter / Bill',
                            onTap: () => _showCallWaiterSheet(
                              context,
                              context.read<HotelMenuCubit>(),
                              table?.tableNumber ??
                                  widget.qrData?.tableId ??
                                  '-',
                            ),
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

  Future<void> _showCallWaiterSheet(
    BuildContext context,
    HotelMenuCubit cubit,
    String tableNumber,
  ) async {
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Container(
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
        padding: const EdgeInsets.fromLTRB(20, 18, 20, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const Icon(
                  Icons.notifications_active_rounded,
                  color: AppColors.primary,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Need Assistance at Table $tableNumber?',
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.close_rounded),
                  onPressed: () => Navigator.of(ctx).pop(),
                ),
              ],
            ),
            const SizedBox(height: 10),
            for (final item in const [
              (
                'WAITER',
                'Call Waiter',
                'Send a waiter to your table',
                Icons.person_pin_circle_outlined,
                Color(0xFF2563EB),
              ),
              (
                'WATER',
                'Bring Drinking Water',
                'Request water / glasses',
                Icons.water_drop_outlined,
                Color(0xFF0284C7),
              ),
              (
                'BILL',
                'Bring Bill',
                'Ask waiter to bring final bill',
                Icons.receipt_long_rounded,
                Color(0xFF059669),
              ),
              (
                'CLEANING',
                'Clean Table',
                'Request table cleaning / tissues',
                Icons.cleaning_services_outlined,
                Color(0xFFD97706),
              ),
            ])
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: InkWell(
                  borderRadius: BorderRadius.circular(14),
                  onTap: () {
                    Navigator.of(ctx).pop();
                    cubit.callWaiter(reason: item.$1);
                  },
                  child: Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: item.$5.withValues(alpha: 0.08),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: item.$5.withValues(alpha: 0.25),
                      ),
                    ),
                    child: Row(
                      children: [
                        Icon(item.$4, color: item.$5),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                item.$2,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w800,
                                  fontSize: 14,
                                ),
                              ),
                              Text(
                                item.$3,
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: AppColors.textSecondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Icon(Icons.send_rounded, size: 18, color: item.$5),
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

  Future<void> _openFilterBoxSheet(
    BuildContext context,
    HotelMenuCubit cubit,
    HotelMenuState state,
  ) async {
    String tempCategory = state.selectedCategoryId;
    String tempDietary = state.dietaryFilter;
    MenuSortOption tempSort = state.sortOption;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) => Container(
          padding: const EdgeInsets.all(AppSpacing.lg),
          decoration: const BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
          ),
          child: SafeArea(
            top: false,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.tune_rounded, color: AppColors.primary),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Filters & Sort',
                          style: Theme.of(ctx).textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      TextButton(
                        onPressed: () {
                          _searchCtrl.clear();
                          cubit.clearSearchAndFilters();
                          Navigator.of(ctx).pop();
                        },
                        child: const Text('Reset All'),
                      ),
                      IconButton(
                        icon: const Icon(Icons.close),
                        onPressed: () => Navigator.of(ctx).pop(),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  Text(
                    'Sort By',
                    style: Theme.of(ctx).textTheme.labelLarge?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: MenuSortOption.values
                        .map(
                          (opt) => ChoiceChip(
                            label: Text(opt.label),
                            selected: tempSort == opt,
                            onSelected: (_) =>
                                setSheetState(() => tempSort = opt),
                          ),
                        )
                        .toList(),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  Text(
                    'Dietary Preference',
                    style: Theme.of(ctx).textTheme.labelLarge?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      ChoiceChip(
                        label: const Text('All'),
                        selected: tempDietary == 'ALL',
                        onSelected: (_) =>
                            setSheetState(() => tempDietary = 'ALL'),
                      ),
                      ChoiceChip(
                        avatar: const Icon(
                          Icons.circle,
                          size: 10,
                          color: Color(0xFF10B981),
                        ),
                        label: const Text('Pure Veg'),
                        selected: tempDietary == 'VEG',
                        onSelected: (_) =>
                            setSheetState(() => tempDietary = 'VEG'),
                      ),
                      ChoiceChip(
                        avatar: const Icon(
                          Icons.circle,
                          size: 10,
                          color: Color(0xFFF97316),
                        ),
                        label: const Text('Non-Veg'),
                        selected: tempDietary == 'NON_VEG',
                        onSelected: (_) =>
                            setSheetState(() => tempDietary = 'NON_VEG'),
                      ),
                    ],
                  ),
                  if (state.categories.isNotEmpty) ...[
                    const SizedBox(height: AppSpacing.md),
                    Text(
                      'Category',
                      style: Theme.of(ctx).textTheme.labelLarge?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        ChoiceChip(
                          label: Text(context.tr('all')),
                          selected: tempCategory == 'ALL',
                          onSelected: (_) =>
                              setSheetState(() => tempCategory = 'ALL'),
                        ),
                        ...state.categories.map(
                          (cat) => ChoiceChip(
                            label: Text(cat.name),
                            selected: tempCategory == cat.id,
                            onSelected: (_) =>
                                setSheetState(() => tempCategory = cat.id),
                          ),
                        ),
                      ],
                    ),
                  ],
                  const SizedBox(height: AppSpacing.lg),
                  AppButton(
                    label: 'Apply Filters',
                    icon: Icons.check_rounded,
                    onPressed: () {
                      cubit.applyFilters(
                        categoryId: tempCategory,
                        dietary: tempDietary,
                        sortOption: tempSort,
                      );
                      Navigator.of(ctx).pop();
                    },
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _editCartItemCookingNote(
    BuildContext context,
    HotelMenuCubit cubit,
    String itemKey,
    String dishName,
    String? currentNote,
  ) async {
    final ctrl = TextEditingController(text: currentNote ?? '');
    const presets = [
      'Jain (No Onion-Garlic)',
      'Extra Spicy',
      'Less Spicy',
      'No Sugar / Less Oil',
      'Extra Butter / Cheese',
    ];
    final updated = await showDialog<String>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: Text('Cooking Note • $dishName'),
          content: SizedBox(
            width: 360,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: presets.map((p) {
                    final selected = ctrl.text.trim() == p;
                    return FilterChip(
                      label: Text(p, style: const TextStyle(fontSize: 12)),
                      selected: selected,
                      onSelected: (_) {
                        setDialogState(() {
                          ctrl.text = selected ? '' : p;
                        });
                      },
                    );
                  }).toList(),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: ctrl,
                  maxLength: 200,
                  decoration: const InputDecoration(
                    labelText: 'Custom kitchen instruction',
                    hintText: 'e.g. No garlic, well cooked, extra spicy...',
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(''),
              child: const Text('Clear'),
            ),
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(ctx).pop(ctrl.text.trim()),
              child: const Text('Save Note'),
            ),
          ],
        ),
      ),
    );
    ctrl.dispose();
    if (updated == null || !context.mounted) return;
    cubit.updateCartItemNote(itemKey, updated.isEmpty ? null : updated);
  }

  Future<void> _openCustomerKhataSheet(
    BuildContext context,
    PublicHotelInfo hotel,
  ) async {
    final phoneCtrl = TextEditingController(text: _phoneCtrl.text.trim());
    Map<String, dynamic>? khataData;
    String? errorMsg;
    bool loading = false;
    bool initialized = false;

    Future<void> fetchKhata(void Function(VoidCallback) setSheetState) async {
      final phone = phoneCtrl.text.trim();
      if (phone.length < 10) {
        setSheetState(() {
          errorMsg =
              'Enter your 10-digit mobile number to view your Udhar / Khata ledger.';
          khataData = null;
        });
        return;
      }
      setSheetState(() {
        loading = true;
        errorMsg = null;
      });
      try {
        final res = await sl<ApiClient>().get<Map<String, dynamic>>(
          '${ApiEndpoints.publicHotels}/${hotel.id}/khata',
          queryParameters: {'phone': phone},
        );
        setSheetState(() {
          loading = false;
          khataData = res.data?['data'] as Map<String, dynamic>?;
        });
      } catch (e) {
        setSheetState(() {
          loading = false;
          errorMsg = e.toString().replaceFirst('Exception: ', '');
        });
      }
    }

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) {
          if (!initialized) {
            initialized = true;
            if (phoneCtrl.text.trim().length >= 10) {
              Future.microtask(() => fetchKhata(setSheetState));
            }
          }
          final summary =
              khataData?['summary'] as Map<String, dynamic>? ?? const {};
          final entries = (khataData?['entries'] as List<dynamic>? ?? [])
              .whereType<Map<String, dynamic>>()
              .toList();
          final pending = summary['pendingBalance']?.toString() ?? '0.00';
          final totalCredit = summary['totalCredit']?.toString() ?? '0.00';
          final totalPaid = summary['totalPaid']?.toString() ?? '0.00';

          return Container(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.sizeOf(ctx).height * 0.82,
            ),
            decoration: const BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
            ),
            child: Column(
              children: [
                const SizedBox(height: 10),
                Container(
                  width: 44,
                  height: 4,
                  decoration: BoxDecoration(
                    color: AppColors.border,
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 14, 16, 10),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.menu_book_rounded,
                        color: Color(0xFF92400E),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Udhar / Khata Book • ${hotel.name}',
                          style: Theme.of(ctx).textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      IconButton(
                        onPressed: () => Navigator.of(ctx).pop(),
                        icon: const Icon(Icons.close),
                      ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: Row(
                    children: [
                      Expanded(
                        child: AppTextField(
                          controller: phoneCtrl,
                          label: 'Mobile Number (10 digits)',
                          prefixIcon: Icons.phone_outlined,
                          keyboardType: TextInputType.phone,
                          inputFormatters: AppInputValidators.phoneFormatters,
                          maxLength: 10,
                        ),
                      ),
                      const SizedBox(width: 10),
                      FilledButton(
                        onPressed: loading
                            ? null
                            : () => fetchKhata(setSheetState),
                        child: const Text('Check'),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
                const Divider(height: 1),
                Expanded(
                  child: loading
                      ? const Center(child: CircularProgressIndicator())
                      : errorMsg != null
                      ? Center(
                          child: Padding(
                            padding: const EdgeInsets.all(20),
                            child: Text(
                              errorMsg!,
                              textAlign: TextAlign.center,
                              style: TextStyle(color: AppColors.error),
                            ),
                          ),
                        )
                      : khataData == null
                      ? Center(
                          child: Padding(
                            padding: const EdgeInsets.all(24),
                            child: Text(
                              'Enter your mobile number to view your pending Udhar, bill history, dates, and payments at ${hotel.name}.',
                              textAlign: TextAlign.center,
                              style: TextStyle(color: AppColors.textSecondary),
                            ),
                          ),
                        )
                      : ListView(
                          padding: const EdgeInsets.all(16),
                          children: [
                            Container(
                              padding: const EdgeInsets.all(14),
                              decoration: BoxDecoration(
                                gradient: const LinearGradient(
                                  colors: [
                                    Color(0xFF92400E),
                                    Color(0xFFD97706),
                                  ],
                                ),
                                borderRadius: BorderRadius.circular(14),
                              ),
                              child: Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      const Text(
                                        'PENDING UDHAR BALANCE',
                                        style: TextStyle(
                                          color: Colors.white70,
                                          fontSize: 11,
                                          fontWeight: FontWeight.w800,
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        '₹$pending',
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontSize: 24,
                                          fontWeight: FontWeight.w900,
                                        ),
                                      ),
                                    ],
                                  ),
                                  Column(
                                    crossAxisAlignment: CrossAxisAlignment.end,
                                    children: [
                                      Text(
                                        'Total Billed: ₹$totalCredit',
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontSize: 12,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                      const SizedBox(height: 3),
                                      Text(
                                        'Paid: ₹$totalPaid',
                                        style: const TextStyle(
                                          color: Color(0xFFD1FAE5),
                                          fontSize: 12,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 12),
                            if (entries.isEmpty)
                              Center(
                                child: Padding(
                                  padding: const EdgeInsets.all(20),
                                  child: Text(
                                    'No Udhar / Khata entries found for this mobile number.',
                                    style: TextStyle(
                                      color: AppColors.textSecondary,
                                    ),
                                  ),
                                ),
                              )
                            else
                              ...entries.map((entry) {
                                final isDebit = entry['entryType'] == 'DEBIT';
                                final orderObj =
                                    entry['order'] as Map<String, dynamic>?;
                                final billNo = orderObj?['orderNumber']
                                    ?.toString();
                                final ts = extractOrderTimestamp(entry);
                                return Padding(
                                  padding: const EdgeInsets.only(bottom: 8),
                                  child: AppCard(
                                    padding: const EdgeInsets.all(12),
                                    child: Row(
                                      children: [
                                        Icon(
                                          isDebit
                                              ? Icons.arrow_upward_rounded
                                              : Icons.check_circle_rounded,
                                          color: isDebit
                                              ? const Color(0xFFB45309)
                                              : AppColors.success,
                                        ),
                                        const SizedBox(width: 10),
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                isDebit
                                                    ? 'Udhar Bill${billNo != null ? ' • #$billNo' : ''}'
                                                    : 'Payment Received (${entry['paymentMethod'] ?? 'CASH'})',
                                                style: const TextStyle(
                                                  fontWeight: FontWeight.w800,
                                                ),
                                              ),
                                              if (ts != null) ...[
                                                const SizedBox(height: 3),
                                                OrderDateTimeBadge(
                                                  timestamp: ts,
                                                  compact: true,
                                                ),
                                              ],
                                              if (entry['note'] != null &&
                                                  entry['note']
                                                      .toString()
                                                      .trim()
                                                      .isNotEmpty) ...[
                                                const SizedBox(height: 3),
                                                Text(
                                                  entry['note'].toString(),
                                                  style: TextStyle(
                                                    fontSize: 12,
                                                    color:
                                                        AppColors.textSecondary,
                                                  ),
                                                ),
                                              ],
                                            ],
                                          ),
                                        ),
                                        Text(
                                          '${isDebit ? '+' : '-'}₹${entry['amount'] ?? '0.00'}',
                                          style: TextStyle(
                                            fontWeight: FontWeight.w900,
                                            fontSize: 15,
                                            color: isDebit
                                                ? const Color(0xFFB45309)
                                                : AppColors.success,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                );
                              }),
                          ],
                        ),
                ),
              ],
            ),
          );
        },
      ),
    );
    phoneCtrl.dispose();
  }

  Future<void> _openPastOrdersSheet(
    BuildContext context,
    HotelMenuCubit cubit,
    HotelMenuState state,
    PublicHotelInfo hotel,
    String currency,
  ) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Container(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(ctx).height * 0.78,
        ),
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.fromLTRB(20, 14, 10, 14),
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  colors: [
                    Color(0xFF0F172A),
                    Color(0xFF1E3A8A),
                    Color(0xFF1D4ED8),
                  ],
                ),
                borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
              ),
              child: Row(
                children: [
                  const Icon(Icons.history_rounded, color: Colors.white),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Past Orders (${state.hotelHistory.length})',
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w800,
                        fontSize: 16,
                      ),
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close, color: Colors.white),
                    onPressed: () => Navigator.of(ctx).pop(),
                  ),
                ],
              ),
            ),
            Flexible(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(AppSpacing.md),
                child: _buildPastOrdersSection(
                  context,
                  cubit,
                  state,
                  hotel,
                  currency,
                  onBeforeOpenDetail: () => Navigator.of(ctx).pop(),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _openVoiceOrderDialog(
    BuildContext context,
    HotelMenuCubit cubit,
    HotelMenuState state,
  ) async {
    final textCtrl = TextEditingController();
    String selectedLang = 'mr-IN';
    bool listening = false;
    List<ParsedVoiceDish> matched = [];

    void reparse(String val, void Function(VoidCallback) setDialogState) {
      setDialogState(() {
        matched = VoiceOrderService.parseSpokenOrder(val, state.products);
      });
    }

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: const Text('Voice Order (मराठी / हिंदी / EN)'),
          content: SizedBox(
            width: 400,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SegmentedButton<String>(
                    segments: const [
                      ButtonSegment(value: 'mr-IN', label: Text('मराठी')),
                      ButtonSegment(value: 'hi-IN', label: Text('हिंदी')),
                      ButtonSegment(value: 'en-IN', label: Text('English')),
                    ],
                    selected: {selectedLang},
                    onSelectionChanged: listening
                        ? null
                        : (s) => setDialogState(() => selectedLang = s.first),
                  ),
                  const SizedBox(height: 12),
                  FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: listening
                          ? const Color(0xFFB91C1C)
                          : AppColors.primary,
                      padding: const EdgeInsets.symmetric(vertical: 12),
                    ),
                    onPressed: listening
                        ? null
                        : () async {
                            setDialogState(() => listening = true);
                            final spoken = await VoiceOrderService.listenOnce(
                              lang: selectedLang,
                            );
                            if (!ctx.mounted) return;
                            setDialogState(() => listening = false);
                            if (spoken != null && spoken.isNotEmpty) {
                              textCtrl.text = spoken;
                              reparse(spoken, setDialogState);
                            } else {
                              ScaffoldMessenger.of(ctx).showSnackBar(
                                const SnackBar(
                                  content: Text(
                                    'Mic unavailable or no speech heard — type your order below (e.g. "2 Paneer Tikka, 1 Dal Tadka less spicy").',
                                  ),
                                ),
                              );
                            }
                          },
                    icon: Icon(
                      listening ? Icons.graphic_eq_rounded : Icons.mic_rounded,
                    ),
                    label: Text(
                      listening
                          ? 'Listening... Speak now'
                          : 'Tap Mic & Speak Order',
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: textCtrl,
                    maxLines: 2,
                    onChanged: (v) => reparse(v, setDialogState),
                    decoration: const InputDecoration(
                      labelText: 'Spoken / Typed Order',
                      hintText: 'e.g. 2 Paneer Tikka, 1 Dal Tadka less spicy',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  if (matched.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    const Text(
                      'Matched Menu Dishes:',
                      style: TextStyle(fontWeight: FontWeight.w800),
                    ),
                    const SizedBox(height: 6),
                    ...matched.map((m) {
                      return ListTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        leading: const Icon(
                          Icons.check_circle_rounded,
                          color: AppColors.success,
                          size: 20,
                        ),
                        title: Text(
                          '${m.qty} × ${m.product.name}',
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                        subtitle: m.cookingNote != null
                            ? Text(
                                'Note: ${m.cookingNote}',
                                style: const TextStyle(
                                  color: Color(0xFF92400E),
                                  fontWeight: FontWeight.w700,
                                ),
                              )
                            : null,
                        trailing: Text(
                          '₹${(m.product.price * m.qty).toStringAsFixed(0)}',
                          style: const TextStyle(fontWeight: FontWeight.w800),
                        ),
                      );
                    }),
                  ],
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('Cancel'),
            ),
            FilledButton.icon(
              onPressed: matched.isEmpty
                  ? null
                  : () {
                      for (final m in matched) {
                        cubit.addToCart(
                          m.product,
                          qty: m.qty,
                          cookingNote: m.cookingNote,
                        );
                      }
                      Navigator.of(ctx).pop();
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(
                            'Added ${matched.length} dish(es) to your cart!',
                          ),
                        ),
                      );
                    },
              icon: const Icon(Icons.add_shopping_cart_rounded, size: 18),
              label: Text('Add (${matched.length}) to Cart'),
            ),
          ],
        ),
      ),
    );
    textCtrl.dispose();
  }

  Widget _buildSearchAndFilterBar(
    BuildContext context,
    HotelMenuCubit cubit,
    HotelMenuState state,
  ) {
    final filterCount = state.activeFilterCount;
    final hasAnyActive = state.searchQuery.trim().isNotEmpty || filterCount > 0;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: _searchCtrl,
                onChanged: cubit.onSearchChanged,
                decoration: InputDecoration(
                  hintText: 'Search dishes, thali, rice...',
                  prefixIcon: const Icon(Icons.search_rounded),
                  isDense: true,
                  filled: true,
                  fillColor: Colors.white,
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 12,
                  ),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: BorderSide(color: Colors.grey.shade300),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: BorderSide(color: Colors.grey.shade300),
                  ),
                  suffixIcon: state.isSearching
                      ? const Padding(
                          padding: EdgeInsets.all(12),
                          child: SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          ),
                        )
                      : (state.searchQuery.isNotEmpty
                            ? IconButton(
                                icon: const Icon(Icons.close_rounded),
                                tooltip: 'Clear Search',
                                onPressed: () {
                                  _searchCtrl.clear();
                                  cubit.onSearchChanged('');
                                },
                              )
                            : null),
                ),
              ),
            ),
            const SizedBox(width: 8),
            Tooltip(
              message: 'Voice Order (बोला आणि ऑर्डर करा)',
              child: InkWell(
                borderRadius: BorderRadius.circular(14),
                onTap: () => _openVoiceOrderDialog(context, cubit, state),
                child: Container(
                  padding: const EdgeInsets.all(11),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [Color(0xFF1E3A8A), Color(0xFF2563EB)],
                    ),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: const Icon(
                    Icons.mic_rounded,
                    size: 19,
                    color: Colors.white,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 8),
            InkWell(
              borderRadius: BorderRadius.circular(14),
              onTap: cubit.toggleVegOnly,
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 11,
                  vertical: 11,
                ),
                decoration: BoxDecoration(
                  color: state.dietaryFilter == 'VEG'
                      ? const Color(0xFF059669)
                      : Colors.white,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: state.dietaryFilter == 'VEG'
                        ? const Color(0xFF059669)
                        : Colors.grey.shade300,
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.eco_rounded,
                      size: 16,
                      color: state.dietaryFilter == 'VEG'
                          ? Colors.white
                          : const Color(0xFF059669),
                    ),
                    const SizedBox(width: 4),
                    Text(
                      'Veg',
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 12.5,
                        color: state.dietaryFilter == 'VEG'
                            ? Colors.white
                            : AppColors.textPrimary,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 8),
            InkWell(
              borderRadius: BorderRadius.circular(14),
              onTap: () => _openFilterBoxSheet(context, cubit, state),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 11,
                ),
                decoration: BoxDecoration(
                  gradient: filterCount > 0 ? AppColors.primaryGradient : null,
                  color: filterCount > 0 ? null : Colors.white,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: filterCount > 0
                        ? Colors.transparent
                        : Colors.grey.shade300,
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.tune_rounded,
                      size: 19,
                      color: filterCount > 0 ? Colors.white : AppColors.primary,
                    ),
                    const SizedBox(width: 5),
                    Text(
                      filterCount > 0 ? 'Filter ($filterCount)' : 'Filter',
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 13,
                        color: filterCount > 0
                            ? Colors.white
                            : AppColors.textPrimary,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
        if (state.categories.isNotEmpty || hasAnyActive) ...[
          const SizedBox(height: 10),
          SizedBox(
            height: 38,
            child: ListView(
              scrollDirection: Axis.horizontal,
              children: [
                if (hasAnyActive) ...[
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ActionChip(
                      avatar: const Icon(
                        Icons.restart_alt_rounded,
                        size: 17,
                        color: Color(0xFFB91C1C),
                      ),
                      backgroundColor: const Color(0xFFFEF2F2),
                      side: const BorderSide(color: Color(0xFFFCA5A5)),
                      label: const Text(
                        'Reset All',
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 12.5,
                          color: Color(0xFFB91C1C),
                        ),
                      ),
                      onPressed: () {
                        _searchCtrl.clear();
                        cubit.clearSearchAndFilters();
                      },
                    ),
                  ),
                ],
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    label: const Text('All'),
                    selected: state.selectedCategoryId == 'ALL',
                    selectedColor: AppColors.primary,
                    labelStyle: TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 12.5,
                      color: state.selectedCategoryId == 'ALL'
                          ? Colors.white
                          : AppColors.textPrimary,
                    ),
                    onSelected: (_) => cubit.selectCategory('ALL'),
                  ),
                ),
                ...state.categories.map((cat) {
                  final selected = state.selectedCategoryId == cat.id;
                  return Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: Text(cat.name),
                      selected: selected,
                      selectedColor: AppColors.primary,
                      labelStyle: TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 12.5,
                        color: selected ? Colors.white : AppColors.textPrimary,
                      ),
                      onSelected: (_) =>
                          cubit.selectCategory(selected ? 'ALL' : cat.id),
                    ),
                  );
                }),
              ],
            ),
          ),
        ],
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
        message: 'No matching dishes found. Tap Reset to view all menu items.',
        actionLabel: 'Reset & Show All',
        onAction: () {
          _searchCtrl.clear();
          cubit.clearSearchAndFilters();
        },
      );
    }

    final currencySymbol = currency.toUpperCase() == 'INR' ? '₹' : '$currency ';

    Widget buildDishCard(MenuProduct p) {
      final qty = state.productQtyInCart(p.id);
      final canAddMore = p.stockQuantity == null || qty < p.stockQuantity!;
      final thumbUrl = p.thumbnailUrl;
      final cardAccent = p.isVeg
          ? const Color(0xFF10B981)
          : const Color(0xFFF97316);
      final portionPrices = p.variants.isNotEmpty
          ? p.variants
                .map((v) => (p.price + v.priceDelta).clamp(0.0, 99999999.0))
                .toList()
          : <double>[p.price];
      portionPrices.sort();
      final minPrice = portionPrices.first;
      final maxPrice = portionPrices.last;
      String fmtNum(double n) =>
          n == n.roundToDouble() ? n.toStringAsFixed(0) : n.toStringAsFixed(2);
      final priceLabel = (maxPrice - minPrice).abs() > 0.01
          ? '$currencySymbol${fmtNum(minPrice)} – $currencySymbol${fmtNum(maxPrice)}'
          : '$currencySymbol${fmtNum(minPrice)}';

      return AppCard(
        padding: const EdgeInsets.all(10),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: qty > 0
              ? [const Color(0xFFFFFFFF), const Color(0xFFE8F0FF)]
              : [
                  const Color(0xFFFFFFFF),
                  Color.lerp(Colors.white, cardAccent, 0.08)!,
                ],
        ),
        borderColor: qty > 0
            ? AppColors.primary.withValues(alpha: 0.45)
            : cardAccent.withValues(alpha: 0.24),
        onTap: () => _openProductDetail(p, state),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            // Left: Compact dish thumbnail with photo count pill
            Stack(
              children: [
                Container(
                  width: 78,
                  height: 78,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(14),
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: p.isVeg
                          ? const [Color(0xFFECFDF5), Color(0xFFD1FAE5)]
                          : const [Color(0xFFFFF7ED), Color(0xFFFFEDD5)],
                    ),
                    border: Border.all(
                      color: cardAccent.withValues(alpha: 0.25),
                    ),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: (thumbUrl != null && thumbUrl.isNotEmpty)
                      ? Image.network(
                          thumbUrl,
                          fit: BoxFit.cover,
                          errorBuilder: (_, _, _) => Icon(
                            p.isStarter
                                ? Icons.tapas_rounded
                                : Icons.dinner_dining_rounded,
                            color: cardAccent,
                            size: 30,
                          ),
                        )
                      : Icon(
                          p.isStarter
                              ? Icons.tapas_rounded
                              : Icons.dinner_dining_rounded,
                          color: cardAccent,
                          size: 30,
                        ),
                ),
                if (p.images.length > 1)
                  Positioned(
                    bottom: 4,
                    right: 4,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 5,
                        vertical: 1.5,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.black87,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        '+${p.images.length}',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 9.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(width: 12),

            // Middle: Veg/Non-Veg indicator, Name, Pricing & Description
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 14,
                        height: 14,
                        padding: const EdgeInsets.all(2.2),
                        decoration: BoxDecoration(
                          border: Border.all(color: cardAccent, width: 1.4),
                          borderRadius: BorderRadius.circular(3.5),
                        ),
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            color: cardAccent,
                            shape: BoxShape.circle,
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      if (p.variants.isNotEmpty) ...[
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 1.5,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.primaryContainer,
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            '${p.variants.length} options',
                            style: const TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                              color: AppColors.primary,
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                      ],
                      if (p.showRatings && p.ratingCount > 0) ...[
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 1.5,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFFFEF3C7),
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(
                              color: const Color(
                                0xFFF59E0B,
                              ).withValues(alpha: 0.35),
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(
                                Icons.star_rounded,
                                size: 12,
                                color: Color(0xFFD97706),
                              ),
                              const SizedBox(width: 2),
                              Text(
                                '${p.averageRating.toStringAsFixed(1)} (${p.ratingCount})',
                                style: const TextStyle(
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w800,
                                  color: Color(0xFF92400E),
                                ),
                              ),
                            ],
                          ),
                        ),
                        if (p.averageRating >= 4.2 && p.ratingCount >= 2) ...[
                          const SizedBox(width: 4),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 1.5,
                            ),
                            decoration: BoxDecoration(
                              gradient: const LinearGradient(
                                colors: [Color(0xFFF59E0B), Color(0xFFEA580C)],
                              ),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: const Text(
                              'BESTSELLER',
                              style: TextStyle(
                                fontSize: 9,
                                fontWeight: FontWeight.w900,
                                color: Colors.white,
                                letterSpacing: 0.3,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    p.name,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w800,
                      color: AppColors.textPrimary,
                      height: 1.15,
                    ),
                  ),
                  if (p.nameLocal != null &&
                      p.nameLocal!.trim().isNotEmpty) ...[
                    const SizedBox(height: 1),
                    Text(
                      p.nameLocal!.trim(),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: AppColors.textSecondary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                  const SizedBox(height: 3),
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          priceLabel,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.titleSmall
                              ?.copyWith(
                                color: const Color(0xFF1D4ED8),
                                fontWeight: FontWeight.w900,
                              ),
                        ),
                      ),
                      if (p.variants.isNotEmpty) ...[
                        const SizedBox(width: 4),
                        Text(
                          p.variants.map((v) => v.name).take(2).join(' / '),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.labelSmall
                              ?.copyWith(color: AppColors.textSecondary),
                        ),
                      ],
                    ],
                  ),
                  if (p.description != null &&
                      p.description!.trim().isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Text(
                      p.description!,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(width: 10),

            // Right: ADD button (default qty 1) or + / count / - gradient stepper
            if (p.isDisabled)
              const AppStatusBadge(label: 'Sold Out', tone: AppStatusTone.error)
            else if (qty == 0)
              DecoratedBox(
                decoration: BoxDecoration(
                  gradient: AppColors.primaryGradient,
                  borderRadius: BorderRadius.circular(12),
                  boxShadow: [
                    BoxShadow(
                      color: AppColors.primary.withValues(alpha: 0.28),
                      blurRadius: 10,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: Material(
                  color: Colors.transparent,
                  child: InkWell(
                    borderRadius: BorderRadius.circular(12),
                    onTap: () {
                      if (p.variants.length > 1) {
                        _showPortionPickerSheet(p, cubit, currencySymbol);
                      } else {
                        cubit.incrementProductInCart(p);
                      }
                    },
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 9,
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.add_rounded,
                            color: Colors.white,
                            size: 16,
                          ),
                          const SizedBox(width: 3),
                          Text(
                            context.tr('add').toUpperCase(),
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w800,
                              fontSize: 12.5,
                              letterSpacing: 0.4,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              )
            else
              Container(
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [Color(0xFF1E3A8A), Color(0xFF2447FF)],
                  ),
                  borderRadius: BorderRadius.circular(12),
                  boxShadow: [
                    BoxShadow(
                      color: AppColors.primary.withValues(alpha: 0.28),
                      blurRadius: 10,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    InkWell(
                      borderRadius: const BorderRadius.horizontal(
                        left: Radius.circular(12),
                      ),
                      onTap: () => cubit.decrementProductInCart(p.id),
                      child: const Padding(
                        padding: EdgeInsets.symmetric(
                          horizontal: 9,
                          vertical: 8,
                        ),
                        child: Icon(
                          Icons.remove_rounded,
                          color: Colors.white,
                          size: 18,
                        ),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      child: Text(
                        '$qty',
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w800,
                          fontSize: 13.5,
                        ),
                      ),
                    ),
                    InkWell(
                      borderRadius: const BorderRadius.horizontal(
                        right: Radius.circular(12),
                      ),
                      onTap: canAddMore
                          ? () {
                              if (p.variants.length > 1) {
                                _showPortionPickerSheet(
                                  p,
                                  cubit,
                                  currencySymbol,
                                );
                              } else {
                                cubit.incrementProductInCart(p);
                              }
                            }
                          : null,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 9,
                          vertical: 8,
                        ),
                        child: Icon(
                          Icons.add_rounded,
                          color: canAddMore
                              ? Colors.white
                              : Colors.white.withValues(alpha: 0.4),
                          size: 18,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      );
    }

    Widget buildResponsiveItems(List<MenuProduct> items) {
      return LayoutBuilder(
        builder: (context, constraints) {
          final width = constraints.maxWidth;
          if (width < 760) {
            return ListView.separated(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: items.length,
              separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.xs),
              itemBuilder: (_, index) => buildDishCard(items[index]),
            );
          }

          return GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 2,
              crossAxisSpacing: AppSpacing.sm,
              mainAxisSpacing: AppSpacing.sm,
              mainAxisExtent: 120,
            ),
            itemCount: items.length,
            itemBuilder: (_, index) => buildDishCard(items[index]),
          );
        },
      );
    }

    final shouldGroupByCategory =
        state.categories.isNotEmpty &&
        state.selectedCategoryId == 'ALL' &&
        state.sortOption == MenuSortOption.recommended;

    if (!shouldGroupByCategory) {
      return buildResponsiveItems(visible);
    }

    final Map<String, List<MenuProduct>> byCategory = {};
    final knownCategoryIds = state.categories.map((c) => c.id).toSet();
    final List<MenuProduct> uncategorized = [];
    for (final p in visible) {
      if (knownCategoryIds.contains(p.categoryId)) {
        (byCategory[p.categoryId] ??= []).add(p);
      } else {
        uncategorized.add(p);
      }
    }

    final sections = <Widget>[];
    for (final cat in state.categories) {
      final catItems = byCategory[cat.id];
      if (catItems == null || catItems.isEmpty) continue;
      sections.add(
        Padding(
          padding: const EdgeInsets.only(top: 10, bottom: 8),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  cat.name,
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w900,
                    color: AppColors.textPrimary,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                decoration: BoxDecoration(
                  color: AppColors.primaryContainer,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  '${catItems.length}',
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    color: AppColors.primary,
                  ),
                ),
              ),
            ],
          ),
        ),
      );
      sections.add(buildResponsiveItems(catItems));
      sections.add(const SizedBox(height: 6));
    }

    if (uncategorized.isNotEmpty) {
      sections.add(
        Padding(
          padding: const EdgeInsets.only(top: 10, bottom: 8),
          child: Text(
            'Other Dishes',
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w900,
              color: AppColors.textPrimary,
            ),
          ),
        ),
      );
      sections.add(buildResponsiveItems(uncategorized));
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: sections,
    );
  }

  Widget? _buildStickyBottomBar(
    BuildContext context,
    HotelMenuCubit cubit,
    HotelMenuState state,
  ) {
    if (state.isLoading ||
        state.hotel == null ||
        state.activeSection != HotelMenuSection.menu) {
      return null;
    }
    final hotel = state.hotel!;
    final currencySymbol = hotel.currency.toUpperCase() == 'INR'
        ? '₹'
        : hotel.currency;

    if (state.cartCount > 0) {
      final isAddingToOrder =
          state.addingToActiveOrder && state.activeOrder != null;
      return SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 4, 12, 10),
          child: Center(
            heightFactor: 1,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 720),
              child: Material(
                color: Colors.transparent,
                elevation: 10,
                shadowColor: const Color(0xFF1E3A8A).withValues(alpha: 0.35),
                borderRadius: BorderRadius.circular(18),
                child: InkWell(
                  borderRadius: BorderRadius.circular(18),
                  onTap: () => _openCartCheckoutSheet(context, cubit),
                  child: Ink(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 11,
                    ),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [
                          Color(0xFF0F172A),
                          Color(0xFF1E3A8A),
                          Color(0xFF2447FF),
                        ],
                      ),
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.16),
                      ),
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 42,
                          height: 42,
                          padding: const EdgeInsets.all(5),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.16),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: const AppSvgIcon(
                            assetPath: AppSvgAssets.navCart,
                            size: 30,
                            withShadow: false,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '${state.cartCount} ${state.cartCount == 1 ? 'Item' : 'Items'} • $currencySymbol${state.cartTotal.toStringAsFixed(2)}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w800,
                                  fontSize: 15,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                isAddingToOrder
                                    ? 'Adding to Order #${state.activeOrder!.orderNumber}'
                                    : 'Tap to review & place order',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: Colors.white.withValues(alpha: 0.85),
                                  fontSize: 12,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 10),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 9,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                isAddingToOrder ? 'Review & Add' : 'View Cart',
                                style: const TextStyle(
                                  color: Color(0xFF1E3A8A),
                                  fontWeight: FontWeight.w800,
                                  fontSize: 13.5,
                                ),
                              ),
                              const SizedBox(width: 4),
                              const Icon(
                                Icons.arrow_forward_rounded,
                                size: 16,
                                color: Color(0xFF1E3A8A),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    }

    if (state.activeOrder != null) {
      final order = state.activeOrder!;
      return SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 4, 12, 10),
          child: Center(
            heightFactor: 1,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 720),
              child: Material(
                color: Colors.transparent,
                elevation: 8,
                borderRadius: BorderRadius.circular(18),
                child: InkWell(
                  borderRadius: BorderRadius.circular(18),
                  onTap: () {
                    cubit.selectSection(HotelMenuSection.currentOrder);
                    if (_scrollCtrl.hasClients) {
                      _scrollCtrl.animateTo(
                        0,
                        duration: const Duration(milliseconds: 300),
                        curve: Curves.easeOutCubic,
                      );
                    }
                  },
                  child: Ink(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 11,
                    ),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [Color(0xFF0F172A), Color(0xFF065F46)],
                      ),
                      borderRadius: BorderRadius.circular(18),
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 38,
                          height: 38,
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.16),
                            borderRadius: BorderRadius.circular(11),
                          ),
                          child: const Icon(
                            Icons.receipt_long_rounded,
                            color: Colors.white,
                            size: 20,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Order #${order.orderNumber} • ${order.status}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w800,
                                  fontSize: 14.5,
                                ),
                              ),
                              Text(
                                '$currencySymbol${order.totalAmount} • Tap to track status & waiter',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: Colors.white.withValues(alpha: 0.85),
                                  fontSize: 12,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 8,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(11),
                          ),
                          child: const Text(
                            'Track Order',
                            style: TextStyle(
                              color: Color(0xFF065F46),
                              fontWeight: FontWeight.w800,
                              fontSize: 13,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    }

    return null;
  }

  Future<void> _openCartCheckoutSheet(
    BuildContext context,
    HotelMenuCubit cubit,
  ) async {
    String? sheetValidationError = _checkoutValidationError;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        fullscreenDialog: true,
        builder: (pageCtx) => BlocProvider.value(
          value: cubit,
          child: StatefulBuilder(
            builder: (pageCtx, setPageState) {
              return BlocBuilder<HotelMenuCubit, HotelMenuState>(
                builder: (pageCtx, s) {
                  final hotel = s.hotel;
                  if (hotel == null) return const SizedBox.shrink();
                  return Scaffold(
                    backgroundColor: const Color(0xFFF3F6FD),
                    appBar: AppBar(
                      elevation: 0,
                      foregroundColor: Colors.white,
                      flexibleSpace: Container(
                        decoration: const BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            colors: [
                              Color(0xFF0F172A),
                              Color(0xFF1E3A8A),
                              Color(0xFF2447FF),
                            ],
                          ),
                        ),
                      ),
                      title: Row(
                        children: [
                          const AppSvgIcon(
                            assetPath: AppSvgAssets.navCart,
                            size: 24,
                            withShadow: false,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              s.cartCount > 0
                                  ? 'Your Order Cart (${s.cartCount} ${s.cartCount == 1 ? 'item' : 'items'})'
                                  : 'Your Cart',
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w800,
                                fontSize: 17,
                              ),
                            ),
                          ),
                        ],
                      ),
                      leading: IconButton(
                        icon: const Icon(Icons.arrow_back_rounded),
                        onPressed: () => Navigator.of(pageCtx).pop(),
                      ),
                    ),
                    body: s.cartCount == 0
                        ? Center(
                            child: Padding(
                              padding: const EdgeInsets.all(24),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const AppSvgIcon(
                                    assetPath: AppSvgAssets.navCart,
                                    size: 56,
                                  ),
                                  const SizedBox(height: 14),
                                  const Text(
                                    'Your cart is empty.',
                                    style: TextStyle(
                                      fontWeight: FontWeight.w800,
                                      fontSize: 18,
                                    ),
                                  ),
                                  const SizedBox(height: 6),
                                  Text(
                                    'Add delicious dishes from ${hotel.name} to place your order.',
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      color: AppColors.textSecondary,
                                    ),
                                  ),
                                  const SizedBox(height: 18),
                                  AppButton(
                                    label: 'Browse Menu',
                                    fullWidth: false,
                                    onPressed: () =>
                                        Navigator.of(pageCtx).pop(),
                                  ),
                                ],
                              ),
                            ),
                          )
                        : SingleChildScrollView(
                            padding: const EdgeInsets.all(AppSpacing.md),
                            child: Center(
                              child: ConstrainedBox(
                                constraints: const BoxConstraints(
                                  maxWidth: 680,
                                ),
                                child: _buildCheckoutCard(
                                  pageCtx,
                                  cubit,
                                  s,
                                  hotel,
                                  hotel.currency,
                                  insideSheet: true,
                                  sheetValidationError: sheetValidationError,
                                  onValidationChanged: (err) => setPageState(
                                    () => sheetValidationError = err,
                                  ),
                                  onOrderSubmitted: () {
                                    if (Navigator.of(pageCtx).canPop()) {
                                      Navigator.of(pageCtx).pop();
                                    }
                                  },
                                ),
                              ),
                            ),
                          ),
                  );
                },
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _buildCheckoutCard(
    BuildContext context,
    HotelMenuCubit cubit,
    HotelMenuState state,
    PublicHotelInfo hotel,
    String currency, {
    bool insideSheet = false,
    String? sheetValidationError,
    void Function(String? err)? onValidationChanged,
    VoidCallback? onOrderSubmitted,
  }) {
    final taxable = (state.cartTotal - state.couponDiscount).clamp(
      0.0,
      double.infinity,
    );
    final gstPct = hotel.gstEnabled ? hotel.gstPercentage : 0.0;
    final gstAmt = (taxable * gstPct) / 100;
    final platformFee = hotel.platformFeeEnabled
        ? hotel.platformFeeAmount
        : 0.0;
    final grandTotal = taxable + gstAmt + platformFee + state.tipAmount;
    final validationError = insideSheet
        ? sheetValidationError
        : _checkoutValidationError;

    final body = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (!insideSheet) ...[
          Text(
            'Your Order (${state.cartCount} items • $currency ${state.cartTotal.toStringAsFixed(2)})',
            style: Theme.of(
              context,
            ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: AppSpacing.xs),
        ],
        ...state.cart.entries.map((entry) {
          final item = entry.value;
          final note = item.cookingNote?.trim();
          final hasNote = note != null && note.isNotEmpty;
          final thumbUrl = item.product.thumbnailUrl ?? '';
          final vegColor = item.product.isVeg
              ? const Color(0xFF059669)
              : const Color(0xFFEA580C);
          return Container(
            margin: const EdgeInsets.only(bottom: 10),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: vegColor.withValues(alpha: 0.22)),
              boxShadow: [
                BoxShadow(
                  color: const Color(0xFF0F172A).withValues(alpha: 0.05),
                  blurRadius: 10,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: Container(
                    width: 62,
                    height: 62,
                    color: const Color(0xFFF1F5F9),
                    child: thumbUrl.isNotEmpty
                        ? Image.network(
                            thumbUrl,
                            fit: BoxFit.cover,
                            errorBuilder: (_, _, _) => const AppSvgIcon(
                              assetPath: AppSvgAssets.navMenu,
                              size: 30,
                              withShadow: false,
                            ),
                          )
                        : const Center(
                            child: AppSvgIcon(
                              assetPath: AppSvgAssets.navMenu,
                              size: 30,
                              withShadow: false,
                            ),
                          ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            width: 12,
                            height: 12,
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(3),
                              border: Border.all(color: vegColor, width: 1.4),
                            ),
                            child: Center(
                              child: CircleAvatar(
                                radius: 3,
                                backgroundColor: vegColor,
                              ),
                            ),
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              item.product.name,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontWeight: FontWeight.w800,
                                fontSize: 14.5,
                              ),
                            ),
                          ),
                        ],
                      ),
                      if (item.product.nameLocal != null &&
                          item.product.nameLocal!.trim().isNotEmpty) ...[
                        const SizedBox(height: 2),
                        Text(
                          item.product.nameLocal!.trim(),
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ],
                      if (item.variant != null || item.addons.isNotEmpty) ...[
                        const SizedBox(height: 5),
                        Wrap(
                          spacing: 6,
                          runSpacing: 4,
                          children: [
                            if (item.variant != null)
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 7,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: AppColors.primaryContainer,
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: Text(
                                  item.variant!.name,
                                  style: const TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w800,
                                    color: AppColors.primary,
                                  ),
                                ),
                              ),
                            for (final addon in item.addons)
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 7,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFECFDF5),
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: Text(
                                  '+ ${addon.name}',
                                  style: const TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                    color: Color(0xFF047857),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ],
                      const SizedBox(height: 6),
                      InkWell(
                        onTap: () => _editCartItemCookingNote(
                          context,
                          cubit,
                          entry.key,
                          item.product.name,
                          note,
                        ),
                        borderRadius: BorderRadius.circular(6),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: hasNote
                                ? const Color(0xFFFFFBEB)
                                : const Color(0xFFF8FAFC),
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(
                              color: hasNote
                                  ? const Color(0xFFFCD34D)
                                  : const Color(0xFFE2E8F0),
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                hasNote
                                    ? Icons.edit_note_rounded
                                    : Icons.add_comment_outlined,
                                size: 14,
                                color: hasNote
                                    ? const Color(0xFF92400E)
                                    : AppColors.textSecondary,
                              ),
                              const SizedBox(width: 4),
                              Flexible(
                                child: Text(
                                  hasNote
                                      ? 'Note: $note'
                                      : '+ Cooking Note (Jain / Spicy)',
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                    color: hasNote
                                        ? const Color(0xFF92400E)
                                        : AppColors.textSecondary,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 10),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      '₹${item.lineTotal.toStringAsFixed(2)}',
                      style: const TextStyle(
                        fontWeight: FontWeight.w900,
                        fontSize: 15,
                        color: Color(0xFF1D4ED8),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Container(
                      decoration: BoxDecoration(
                        gradient: AppColors.primaryGradient,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          InkWell(
                            onTap: () =>
                                cubit.decrementCartItemByKey(entry.key),
                            child: const Padding(
                              padding: EdgeInsets.symmetric(
                                horizontal: 7,
                                vertical: 5,
                              ),
                              child: Icon(
                                Icons.remove_rounded,
                                size: 16,
                                color: Colors.white,
                              ),
                            ),
                          ),
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 6),
                            child: Text(
                              '${item.qty}',
                              style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w900,
                                fontSize: 13,
                              ),
                            ),
                          ),
                          InkWell(
                            onTap: () =>
                                cubit.incrementCartItemByKey(entry.key),
                            child: const Padding(
                              padding: EdgeInsets.symmetric(
                                horizontal: 7,
                                vertical: 5,
                              ),
                              child: Icon(
                                Icons.add_rounded,
                                size: 16,
                                color: Colors.white,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ],
            ),
          );
        }),
        const Divider(height: 16),
        if (state.upsellProducts.isNotEmpty) ...[
          Row(
            children: [
              const Icon(
                Icons.auto_awesome_rounded,
                size: 16,
                color: AppColors.primary,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  'Pair With Your Meal (1-Tap Add)',
                  style: Theme.of(context).textTheme.labelLarge?.copyWith(
                    fontWeight: FontWeight.w800,
                    color: const Color(0xFF1E3A8A),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          SizedBox(
            height: 74,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: state.upsellProducts.length,
              separatorBuilder: (_, _) => const SizedBox(width: 8),
              itemBuilder: (_, idx) {
                final u = state.upsellProducts[idx];
                final uThumb = u.thumbnailUrl ?? '';
                return InkWell(
                  borderRadius: BorderRadius.circular(14),
                  onTap: () => cubit.incrementProductInCart(u),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFFEFF6FF),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: AppColors.primary.withValues(alpha: 0.3),
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(10),
                          child: Container(
                            width: 44,
                            height: 44,
                            color: Colors.white,
                            child: uThumb.isNotEmpty
                                ? Image.network(
                                    uThumb,
                                    fit: BoxFit.cover,
                                    errorBuilder: (_, _, _) => const Icon(
                                      Icons.restaurant_menu_rounded,
                                      size: 20,
                                      color: AppColors.primary,
                                    ),
                                  )
                                : const Icon(
                                    Icons.restaurant_menu_rounded,
                                    size: 20,
                                    color: AppColors.primary,
                                  ),
                          ),
                        ),
                        const SizedBox(width: 9),
                        Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              u.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontWeight: FontWeight.w800,
                                fontSize: 12.5,
                              ),
                            ),
                            Text(
                              '₹${u.price.toStringAsFixed(0)}',
                              style: const TextStyle(
                                fontWeight: FontWeight.w800,
                                fontSize: 12,
                                color: AppColors.primary,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(width: 10),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.primary,
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: const Text(
                            '+ Add',
                            style: TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w800,
                              fontSize: 11,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
          const Divider(height: 16),
        ],
        if (!state.addingToActiveOrder) ...[
          const SizedBox(height: AppSpacing.xs),
          SegmentedButton<bool>(
            segments: [
              ButtonSegment<bool>(
                value: false,
                icon: const Icon(Icons.table_restaurant_outlined, size: 17),
                label: Text(
                  state.table != null
                      ? 'Dine-In (Table ${state.table!.tableNumber})'
                      : 'Dine-In',
                ),
              ),
              const ButtonSegment<bool>(
                value: true,
                icon: Icon(Icons.takeout_dining_outlined, size: 17),
                label: Text('Takeaway / Parcel'),
              ),
            ],
            selected: {state.isTakeaway},
            onSelectionChanged: (sel) => cubit.setTakeaway(sel.first),
          ),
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
        if (validationError != null) ...[
          const SizedBox(height: AppSpacing.sm),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
            decoration: BoxDecoration(
              color: AppColors.error.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: AppColors.error.withValues(alpha: 0.35),
              ),
            ),
            child: Row(
              children: [
                const Icon(
                  Icons.error_outline_rounded,
                  color: AppColors.error,
                  size: 18,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    validationError,
                    style: const TextStyle(
                      color: AppColors.error,
                      fontWeight: FontWeight.w700,
                      fontSize: 12.5,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
        const SizedBox(height: AppSpacing.md),
        Builder(
          builder: (context) {
            final timing = hotel.evaluateLiveTiming();
            final blockedClosed =
                timing.hasHours && !timing.isOpen && !state.addingToActiveOrder;
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (blockedClosed) ...[
                  Container(
                    margin: const EdgeInsets.only(bottom: AppSpacing.sm),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 9,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFEF2F2),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: AppColors.error.withValues(alpha: 0.4),
                      ),
                    ),
                    child: Text(
                      timing.message ??
                          'Hotel is closed and not accepting new orders right now.',
                      style: const TextStyle(
                        color: AppColors.error,
                        fontWeight: FontWeight.w700,
                        fontSize: 12.5,
                      ),
                    ),
                  ),
                ],
                AppButton(
                  label: blockedClosed
                      ? 'Hotel Currently Closed'
                      : state.submittingOrder
                      ? 'Sending...'
                      : state.addingToActiveOrder && state.activeOrder != null
                      ? 'Add to Order #${state.activeOrder!.orderNumber}'
                      : context.tr('place_order'),
                  icon: blockedClosed
                      ? Icons.lock_clock_rounded
                      : Icons.check_circle_outline,
                  onPressed: (state.submittingOrder || blockedClosed)
                      ? null
                      : () => _submitOrder(
                          cubit,
                          state,
                          onOrderSubmitted: onOrderSubmitted,
                          onValidationChanged: onValidationChanged,
                        ),
                ),
              ],
            );
          },
        ),
      ],
    );
    if (insideSheet) return body;
    return AppCard(borderColor: AppColors.primary, child: body);
  }

  Future<void> _openPastOrderDetail(
    BuildContext context,
    HotelMenuCubit cubit,
    HotelHistoryEntry entry,
    PublicHotelInfo hotel,
  ) async {
    final loaded = await cubit.fetchOrderDetail(
      entry.orderId,
      orderNumber: entry.orderNumber,
    );
    if (loaded == null || !context.mounted) return;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _PastOrderDetailSheet(
        initialOrder: loaded,
        hotel: hotel,
        hotelName: hotel.name,
        tableLabel: entry.tableLabel,
        onRateItem: (order, item, rating, review) => cubit.rateProductInOrder(
          order: order,
          productId: item.productId,
          rating: rating,
          review: review,
        ),
        onPayNow: () {
          Navigator.of(context).pop();
          _payOrder(
            hotel: hotel,
            orderId: loaded.id,
            orderNumber: loaded.orderNumber,
            totalAmount: loaded.totalAmount,
          );
        },
      ),
    );
  }

  Widget _buildPastOrdersSection(
    BuildContext context,
    HotelMenuCubit cubit,
    HotelMenuState state,
    PublicHotelInfo hotel,
    String currency, {
    VoidCallback? onBeforeOpenDetail,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: AppSpacing.lg),
        Text(
          'Past Orders at ${hotel.name}',
          style: Theme.of(
            context,
          ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 2),
        Text(
          'Tap any order to view items & rate dishes (1–5 ★)',
          style: Theme.of(context).textTheme.bodySmall,
        ),
        const SizedBox(height: AppSpacing.sm),
        ...state.hotelHistory.map(
          (h) => Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.xs),
            child: AppCard(
              onTap: () {
                onBeforeOpenDetail?.call();
                _openPastOrderDetail(context, cubit, h, hotel);
              },
              child: ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(
                  '#${h.orderNumber} • ${h.tableLabel}',
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                subtitle: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '$currency ${h.totalAmount} • Tap for details & rate ★',
                    ),
                    if (h.createdAt != null && h.createdAt!.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      OrderDateTimeBadge(timestamp: h.createdAt, compact: true),
                    ],
                  ],
                ),
                trailing: h.isPaid
                    ? Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          IconButton(
                            tooltip: 'View Royal Bill',
                            icon: const AppSvgIcon(
                              assetPath: AppSvgAssets.view,
                              size: 20,
                            ),
                            onPressed: () async {
                              final loaded = await cubit.fetchOrderDetail(
                                h.orderId,
                                orderNumber: h.orderNumber,
                              );
                              if (loaded == null || !context.mounted) return;
                              onBeforeOpenDetail?.call();
                              await RoyalBillService.showBillDialog(
                                context,
                                hotel: BillHotelProfile.fromPublicHotelInfo(
                                  hotel,
                                ),
                                order: BillOrderData.fromCustomerOrder(
                                  loaded,
                                  tableLabel: h.tableLabel,
                                ),
                              );
                            },
                          ),
                          IconButton(
                            tooltip: 'Download Royal Bill',
                            icon: const AppSvgIcon(
                              assetPath: AppSvgAssets.download,
                              size: 20,
                            ),
                            onPressed: () async {
                              final loaded = await cubit.fetchOrderDetail(
                                h.orderId,
                                orderNumber: h.orderNumber,
                              );
                              if (loaded == null || !context.mounted) return;
                              await RoyalBillService.downloadBill(
                                context,
                                hotel: BillHotelProfile.fromPublicHotelInfo(
                                  hotel,
                                ),
                                order: BillOrderData.fromCustomerOrder(
                                  loaded,
                                  tableLabel: h.tableLabel,
                                ),
                              );
                            },
                          ),
                          const AppStatusBadge(
                            label: 'PAID',
                            tone: AppStatusTone.success,
                          ),
                        ],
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
  const _BannerPill({required this.icon, required this.label, this.onTap});

  final IconData icon;
  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final pill = Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: onTap != null ? 0.24 : 0.16),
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
          if (onTap != null) ...[
            const SizedBox(width: 3),
            const Icon(
              Icons.chevron_right_rounded,
              size: 14,
              color: Colors.white,
            ),
          ],
        ],
      ),
    );
    if (onTap == null) return pill;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppSpacing.radiusFull),
        child: pill,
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

typedef _RateItemCallback =
    Future<CustomerOrder?> Function(
      CustomerOrder order,
      CustomerOrderItem item,
      int rating,
      String? review,
    );

class _PastOrderDetailSheet extends StatefulWidget {
  const _PastOrderDetailSheet({
    required this.initialOrder,
    required this.hotel,
    required this.hotelName,
    required this.tableLabel,
    required this.onRateItem,
    required this.onPayNow,
  });

  final CustomerOrder initialOrder;
  final PublicHotelInfo hotel;
  final String hotelName;
  final String tableLabel;
  final _RateItemCallback onRateItem;
  final VoidCallback onPayNow;

  @override
  State<_PastOrderDetailSheet> createState() => _PastOrderDetailSheetState();
}

class _PastOrderDetailSheetState extends State<_PastOrderDetailSheet> {
  late CustomerOrder _order;

  @override
  void initState() {
    super.initState();
    _order = widget.initialOrder;
  }

  Future<void> _openRatingDialog(CustomerOrderItem item) async {
    int selectedStars = 5;
    final reviewCtrl = TextEditingController();
    bool submitting = false;

    final updated = await showDialog<CustomerOrder?>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: Text('Rate ${item.productName}'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'How was this dish? Tap 1 to 5 stars.',
                style: Theme.of(ctx).textTheme.bodySmall,
              ),
              const SizedBox(height: 10),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: List.generate(5, (i) {
                  final star = i + 1;
                  return IconButton(
                    icon: Icon(
                      star <= selectedStars
                          ? Icons.star_rounded
                          : Icons.star_border_rounded,
                      color: const Color(0xFFF59E0B),
                      size: 36,
                    ),
                    onPressed: () => setDialogState(() => selectedStars = star),
                  );
                }),
              ),
              Text(
                '$selectedStars / 5 Stars',
                style: const TextStyle(
                  fontWeight: FontWeight.w800,
                  color: Color(0xFFD97706),
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              AppTextField(
                controller: reviewCtrl,
                label: 'Review (optional)',
                maxLines: 2,
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: submitting ? null : () => Navigator.of(ctx).pop(),
              child: const Text('Cancel'),
            ),
            AppButton(
              label: submitting ? 'Saving...' : 'Submit $selectedStars ★',
              fullWidth: false,
              onPressed: submitting
                  ? null
                  : () async {
                      setDialogState(() => submitting = true);
                      final res = await widget.onRateItem(
                        _order,
                        item,
                        selectedStars,
                        reviewCtrl.text.trim(),
                      );
                      if (ctx.mounted) Navigator.of(ctx).pop(res);
                    },
            ),
          ],
        ),
      ),
    );
    reviewCtrl.dispose();
    if (updated != null && mounted) {
      setState(() => _order = updated);
    }
  }

  @override
  Widget build(BuildContext context) {
    final timestamp = _order.createdAt ?? _order.updatedAt;
    return Container(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * 0.85,
      ),
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            padding: const EdgeInsets.fromLTRB(20, 16, 12, 16),
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  Color(0xFF0F172A),
                  Color(0xFF1E3A8A),
                  Color(0xFF1D4ED8),
                ],
              ),
              borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Order #${_order.orderNumber} • ${widget.tableLabel}',
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w800,
                          fontSize: 16,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${widget.hotelName} • ${_order.status}',
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.85),
                          fontSize: 12.5,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.close, color: Colors.white),
                  onPressed: () => Navigator.of(context).pop(),
                ),
              ],
            ),
          ),
          Flexible(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(AppSpacing.md),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (timestamp != null && timestamp.isNotEmpty) ...[
                    OrderDateTimeBadge(timestamp: timestamp, compact: true),
                    const SizedBox(height: AppSpacing.sm),
                  ],
                  if (_order.waiter != null) ...[
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          colors: [
                            Color(0xFF0F172A),
                            Color(0xFF1E3A8A),
                            Color(0xFF1D4ED8),
                          ],
                        ),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Row(
                        children: [
                          CircleAvatar(
                            radius: 22,
                            backgroundColor: Colors.white.withValues(
                              alpha: 0.2,
                            ),
                            backgroundImage:
                                (_order.waiter!.photoUrl != null &&
                                    _order.waiter!.photoUrl!.isNotEmpty)
                                ? NetworkImage(_order.waiter!.photoUrl!)
                                : null,
                            child:
                                (_order.waiter!.photoUrl == null ||
                                    _order.waiter!.photoUrl!.isEmpty)
                                ? Text(
                                    _order.waiter!.name.isNotEmpty
                                        ? _order.waiter!.name[0].toUpperCase()
                                        : 'W',
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  )
                                : null,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  'ASSIGNED WAITER',
                                  style: TextStyle(
                                    color: Colors.white70,
                                    fontSize: 10,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                                Text(
                                  _order.waiter!.name,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                                if (_order.waiter!.phone.isNotEmpty)
                                  Text(
                                    _order.waiter!.phone,
                                    style: const TextStyle(
                                      color: Colors.white70,
                                      fontSize: 12,
                                    ),
                                  ),
                              ],
                            ),
                          ),
                          if (_order.waiter!.phone.isNotEmpty)
                            FilledButton.icon(
                              style: FilledButton.styleFrom(
                                backgroundColor: const Color(0xFF10B981),
                                foregroundColor: Colors.white,
                              ),
                              onPressed: () => launchExternalContact(
                                context,
                                uriString: 'tel:${_order.waiter!.phone}',
                                displayValue: _order.waiter!.phone,
                              ),
                              icon: const Icon(Icons.call_rounded, size: 16),
                              label: const Text('Call'),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(height: AppSpacing.sm),
                  ],
                  Text(
                    'Ordered Dishes (${_order.items.length})',
                    style: Theme.of(context).textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  ..._order.items.map((item) {
                    final ratedScore = item.productId.isNotEmpty
                        ? _order.productRatings[item.productId]
                        : null;
                    final canRate =
                        _order.canRateItems &&
                        item.productId.isNotEmpty &&
                        ratedScore == null;
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: AppCard(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 10,
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    '${item.quantity} × ${item.productName}',
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  if (item.productNameLocal != null &&
                                      item.productNameLocal!.trim().isNotEmpty)
                                    Text(
                                      item.productNameLocal!.trim(),
                                      style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                        color: AppColors.textSecondary,
                                      ),
                                    ),
                                  if (item.specialInstructions != null &&
                                      item.specialInstructions!
                                          .trim()
                                          .isNotEmpty) ...[
                                    const SizedBox(height: 3),
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 7,
                                        vertical: 2,
                                      ),
                                      decoration: BoxDecoration(
                                        color: const Color(0xFFFFFBEB),
                                        borderRadius: BorderRadius.circular(5),
                                        border: Border.all(
                                          color: const Color(0xFFFCD34D),
                                        ),
                                      ),
                                      child: Text(
                                        'Note: ${item.specialInstructions!.trim()}',
                                        style: const TextStyle(
                                          fontSize: 11,
                                          fontWeight: FontWeight.w700,
                                          color: Color(0xFF92400E),
                                        ),
                                      ),
                                    ),
                                  ],
                                  const SizedBox(height: 2),
                                  Text(
                                    '₹${item.lineTotal}',
                                    style: TextStyle(
                                      color: AppColors.textSecondary,
                                      fontSize: 12.5,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            if (ratedScore != null)
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 5,
                                ),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFFEF3C7),
                                  borderRadius: BorderRadius.circular(20),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    const Icon(
                                      Icons.star_rounded,
                                      size: 14,
                                      color: Color(0xFFD97706),
                                    ),
                                    const SizedBox(width: 3),
                                    Text(
                                      'Rated $ratedScore/5',
                                      style: const TextStyle(
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.w800,
                                        color: Color(0xFF92400E),
                                      ),
                                    ),
                                  ],
                                ),
                              )
                            else if (canRate)
                              FilledButton.tonalIcon(
                                style: FilledButton.styleFrom(
                                  backgroundColor: const Color(0xFFFEF3C7),
                                  foregroundColor: const Color(0xFF92400E),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 6,
                                  ),
                                ),
                                onPressed: () => _openRatingDialog(item),
                                icon: const Icon(
                                  Icons.star_rounded,
                                  size: 16,
                                  color: Color(0xFFD97706),
                                ),
                                label: const Text(
                                  'Rate',
                                  style: TextStyle(fontWeight: FontWeight.w800),
                                ),
                              ),
                          ],
                        ),
                      ),
                    );
                  }),
                  if (!_order.canRateItems && !_order.isCancelled)
                    Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Text(
                        'Ratings unlock once your order is Served or Paid.',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ),
                  const Divider(height: 20),
                  _CheckoutBillRow(
                    'Grand Total',
                    '₹${_order.totalAmount}',
                    bold: true,
                  ),
                  if (!_order.isPaid && !_order.isCancelled) ...[
                    const SizedBox(height: AppSpacing.md),
                    AppButton(
                      label: 'Pay Now • ₹${_order.totalAmount}',
                      icon: Icons.payments_outlined,
                      onPressed: widget.onPayNow,
                    ),
                  ],
                  if (!_order.isCancelled && _order.isCompletedOrServed) ...[
                    const SizedBox(height: AppSpacing.md),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            style: OutlinedButton.styleFrom(
                              foregroundColor: const Color(0xFF6B1D2F),
                              side: const BorderSide(
                                color: Color(0xFFB45309),
                                width: 1.3,
                              ),
                              padding: const EdgeInsets.symmetric(vertical: 12),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                            onPressed: () => RoyalBillService.showBillDialog(
                              context,
                              hotel: BillHotelProfile.fromPublicHotelInfo(
                                widget.hotel,
                              ),
                              order: BillOrderData.fromCustomerOrder(
                                _order,
                                tableLabel: widget.tableLabel,
                              ),
                            ),
                            icon: const AppSvgIcon(
                              assetPath: AppSvgAssets.view,
                              size: 18,
                            ),
                            label: const Text(
                              'View Bill',
                              style: TextStyle(fontWeight: FontWeight.w800),
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: FilledButton.icon(
                            style: FilledButton.styleFrom(
                              backgroundColor: const Color(0xFF6B1D2F),
                              foregroundColor: const Color(0xFFFEF3C7),
                              padding: const EdgeInsets.symmetric(vertical: 12),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                            onPressed: () => RoyalBillService.downloadBill(
                              context,
                              hotel: BillHotelProfile.fromPublicHotelInfo(
                                widget.hotel,
                              ),
                              order: BillOrderData.fromCustomerOrder(
                                _order,
                                tableLabel: widget.tableLabel,
                              ),
                            ),
                            icon: const AppSvgIcon(
                              assetPath: AppSvgAssets.download,
                              size: 18,
                            ),
                            label: const Text(
                              'Download Bill',
                              style: TextStyle(fontWeight: FontWeight.w800),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
