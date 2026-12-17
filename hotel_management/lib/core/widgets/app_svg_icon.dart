import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

/// Asset paths for all 3D iPhone-style squircle SVG icons in `assets/icons/`.
abstract final class AppSvgAssets {
  static const String edit = 'assets/icons/action_edit.svg';
  static const String delete = 'assets/icons/action_delete.svg';
  static const String stock = 'assets/icons/action_stock.svg';
  static const String logout = 'assets/icons/action_logout.svg';
  static const String print = 'assets/icons/action_print.svg';
  static const String whatsapp = 'assets/icons/action_whatsapp.svg';
  static const String call = 'assets/icons/action_call.svg';
  static const String transfer = 'assets/icons/action_transfer.svg';
  static const String split = 'assets/icons/action_split.svg';
  static const String add = 'assets/icons/action_add.svg';
  static const String view = 'assets/icons/action_view.svg';
  static const String download = 'assets/icons/action_download.svg';

  static const String navQr = 'assets/icons/nav_qr.svg';
  static const String navMenu = 'assets/icons/nav_menu.svg';
  static const String navOrders = 'assets/icons/nav_orders.svg';
  static const String navPayments = 'assets/icons/nav_payments.svg';
  static const String navReports = 'assets/icons/nav_reports.svg';
  static const String navSettings = 'assets/icons/nav_settings.svg';
  static const String navHotels = 'assets/icons/nav_hotels.svg';
  static const String navPlans = 'assets/icons/nav_plans.svg';
  static const String navProfile = 'assets/icons/nav_profile.svg';
  static const String navCart = 'assets/icons/nav_cart.svg';
}

/// Centralized 3D iOS-style SVG icon renderer.
///
/// All navigation, brand, and action icons can use [AppSvgIcon] backed by
/// `assets/icons/*.svg` so swapping any SVG file updates the entire app.
class AppSvgIcon extends StatelessWidget {
  const AppSvgIcon({
    required this.assetPath,
    this.size = 24,
    this.selected = true,
    this.withShadow = true,
    super.key,
  });

  final String assetPath;
  final double size;
  final bool selected;
  final bool withShadow;

  @override
  Widget build(BuildContext context) {
    final radius = size * 0.25;
    return AnimatedScale(
      scale: selected ? 1.0 : 0.92,
      duration: const Duration(milliseconds: 160),
      curve: Curves.easeOutCubic,
      child: AnimatedOpacity(
        opacity: selected ? 1.0 : 0.78,
        duration: const Duration(milliseconds: 160),
        child: Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(radius),
            boxShadow: withShadow
                ? [
                    BoxShadow(
                      color: const Color(0xFF0F172A).withValues(
                        alpha: selected ? 0.16 : 0.08,
                      ),
                      blurRadius: selected ? 8 : 4,
                      offset: Offset(0, selected ? 3 : 1.5),
                    ),
                  ]
                : null,
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(radius),
            child: SvgPicture.asset(
              assetPath,
              width: size,
              height: size,
              fit: BoxFit.cover,
            ),
          ),
        ),
      ),
    );
  }
}

/// Interactive iPhone-style 3D SVG squircle action button with spring hover/tap
/// scale feedback, replacing flat default Material icons.
class AppSvgIconButton extends StatefulWidget {
  const AppSvgIconButton({
    required this.assetPath,
    required this.onPressed,
    this.tooltip,
    this.size = 30,
    super.key,
  });

  final String assetPath;
  final VoidCallback? onPressed;
  final String? tooltip;
  final double size;

  @override
  State<AppSvgIconButton> createState() => _AppSvgIconButtonState();
}

class _AppSvgIconButtonState extends State<AppSvgIconButton> {
  bool _hovered = false;
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final enabled = widget.onPressed != null;
    final scale = !enabled
        ? 0.92
        : _pressed
        ? 0.90
        : _hovered
        ? 1.08
        : 1.0;

    final button = MouseRegion(
      cursor: enabled ? SystemMouseCursors.click : SystemMouseCursors.basic,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() {
        _hovered = false;
        _pressed = false;
      }),
      child: GestureDetector(
        onTapDown: enabled ? (_) => setState(() => _pressed = true) : null,
        onTapUp: enabled ? (_) => setState(() => _pressed = false) : null,
        onTapCancel: enabled ? () => setState(() => _pressed = false) : null,
        onTap: widget.onPressed,
        child: Padding(
          padding: const EdgeInsets.all(2),
          child: AnimatedScale(
            scale: scale,
            duration: const Duration(milliseconds: 140),
            curve: Curves.easeOutBack,
            child: AnimatedOpacity(
              opacity: enabled ? 1.0 : 0.45,
              duration: const Duration(milliseconds: 150),
              child: AppSvgIcon(
                assetPath: widget.assetPath,
                size: widget.size,
              ),
            ),
          ),
        ),
      ),
    );

    if (widget.tooltip != null && widget.tooltip!.isNotEmpty) {
      return Tooltip(message: widget.tooltip!, child: button);
    }
    return button;
  }
}
