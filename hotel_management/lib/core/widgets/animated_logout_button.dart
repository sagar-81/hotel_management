import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:hotel_management/core/constants/app_constants.dart';
import 'package:hotel_management/core/theme/app_colors.dart';
import 'package:hotel_management/core/theme/app_spacing.dart';
import 'package:hotel_management/core/widgets/app_svg_icon.dart';

/// Shows an animated Logout & Exit confirmation dialog with a smooth
/// animated sign-out transition across all portals.
Future<void> showLogoutConfirmationDialog(
  BuildContext context, {
  required VoidCallback onLogout,
  String portalLabel = AppConstants.appName,
  String? userName,
}) async {
  await showGeneralDialog<void>(
    context: context,
    barrierDismissible: true,
    barrierLabel: 'Logout confirmation',
    barrierColor: const Color(0xFF0F172A).withValues(alpha: 0.56),
    transitionDuration: const Duration(milliseconds: 280),
    pageBuilder: (ctx, _, _) => const SizedBox.shrink(),
    transitionBuilder: (ctx, anim, _, _) {
      final curved = CurvedAnimation(parent: anim, curve: Curves.easeOutBack);
      return ScaleTransition(
        scale: Tween<double>(begin: 0.86, end: 1.0).animate(curved),
        child: FadeTransition(
          opacity: anim,
          child: _AnimatedLogoutDialog(
            portalLabel: portalLabel,
            userName: userName,
            onLogout: onLogout,
          ),
        ),
      );
    },
  );
}

class _AnimatedLogoutDialog extends StatefulWidget {
  const _AnimatedLogoutDialog({
    required this.portalLabel,
    required this.userName,
    required this.onLogout,
  });

  final String portalLabel;
  final String? userName;
  final VoidCallback onLogout;

  @override
  State<_AnimatedLogoutDialog> createState() => _AnimatedLogoutDialogState();
}

class _AnimatedLogoutDialogState extends State<_AnimatedLogoutDialog> {
  bool _signingOut = false;

  Future<void> _performAnimatedLogout() async {
    if (_signingOut) return;
    setState(() => _signingOut = true);
    await Future<void>.delayed(const Duration(milliseconds: 720));
    if (!mounted) return;
    Navigator.of(context).pop();
    widget.onLogout();
  }

  @override
  Widget build(BuildContext context) {
    final isMobileNative =
        !kIsWeb &&
        (defaultTargetPlatform == TargetPlatform.android ||
            defaultTargetPlatform == TargetPlatform.iOS);

    return PopScope(
      canPop: !_signingOut,
      child: AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        contentPadding: const EdgeInsets.fromLTRB(24, 26, 24, 20),
        content: SizedBox(
          width: 360,
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 260),
            switchInCurve: Curves.easeOutCubic,
            switchOutCurve: Curves.easeInCubic,
            child: _signingOut
                ? Column(
                    key: const ValueKey('signing_out'),
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const _AnimatedExitBadge(signingOut: true),
                      const SizedBox(height: AppSpacing.md),
                      Text(
                        'Signing out safely...',
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Closing ${widget.portalLabel} session',
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: AppColors.textSecondary,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.lg),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: TweenAnimationBuilder<double>(
                          tween: Tween(begin: 0.12, end: 1.0),
                          duration: const Duration(milliseconds: 680),
                          curve: Curves.easeInOutCubic,
                          builder: (_, val, _) => LinearProgressIndicator(
                            value: val,
                            minHeight: 6,
                            backgroundColor: AppColors.error.withValues(
                              alpha: 0.14,
                            ),
                            valueColor: const AlwaysStoppedAnimation<Color>(
                              AppColors.error,
                            ),
                          ),
                        ),
                      ),
                    ],
                  )
                : Column(
                    key: const ValueKey('confirm_logout'),
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const _AnimatedExitBadge(signingOut: false),
                      const SizedBox(height: AppSpacing.md),
                      Text(
                        'Sign Out of ${widget.portalLabel}?',
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      Text(
                        widget.userName != null && widget.userName!.isNotEmpty
                            ? 'Signed in as ${widget.userName}. You will need to log in again to continue.'
                            : 'Are you sure you want to sign out of your account?',
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: AppColors.textSecondary,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.lg),
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton(
                              style: OutlinedButton.styleFrom(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 13,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(14),
                                ),
                              ),
                              onPressed: () => Navigator.of(context).pop(),
                              child: const Text(
                                'Cancel',
                                style: TextStyle(fontWeight: FontWeight.w700),
                              ),
                            ),
                          ),
                          const SizedBox(width: AppSpacing.sm),
                          Expanded(
                            child: DecoratedBox(
                              decoration: BoxDecoration(
                                gradient: const LinearGradient(
                                  colors: [
                                    Color(0xFFEF4444),
                                    Color(0xFFBE123C),
                                  ],
                                ),
                                borderRadius: BorderRadius.circular(14),
                                boxShadow: [
                                  BoxShadow(
                                    color: const Color(
                                      0xFFEF4444,
                                    ).withValues(alpha: 0.34),
                                    blurRadius: 12,
                                    offset: const Offset(0, 4),
                                  ),
                                ],
                              ),
                              child: FilledButton.icon(
                                style: FilledButton.styleFrom(
                                  backgroundColor: Colors.transparent,
                                  shadowColor: Colors.transparent,
                                  foregroundColor: Colors.white,
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 13,
                                  ),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(14),
                                  ),
                                ),
                                onPressed: _performAnimatedLogout,
                                icon: const AppSvgIcon(
                                  assetPath: AppSvgAssets.logout,
                                  size: 20,
                                  withShadow: false,
                                ),
                                label: const Text(
                                  'Logout',
                                  style: TextStyle(fontWeight: FontWeight.w800),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                      if (isMobileNative) ...[
                        const SizedBox(height: AppSpacing.xs),
                        TextButton.icon(
                          onPressed: () {
                            Navigator.of(context).pop();
                            SystemNavigator.pop();
                          },
                          icon: const Icon(Icons.exit_to_app_rounded, size: 18),
                          label: const Text('Exit App'),
                        ),
                      ],
                    ],
                  ),
          ),
        ),
      ),
    );
  }
}

class AnimatedLogoutButton extends StatefulWidget {
  const AnimatedLogoutButton({
    required this.onTap,
    this.compact = true,
    this.tooltip = 'Logout',
    super.key,
  });

  final VoidCallback onTap;
  final bool compact;
  final String tooltip;

  @override
  State<AnimatedLogoutButton> createState() => _AnimatedLogoutButtonState();
}

class _AnimatedLogoutButtonState extends State<AnimatedLogoutButton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  bool _hovered = false;
  bool _pressed = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1600),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final slideAnim = Tween<double>(
      begin: 0,
      end: _hovered ? 4.5 : 2.0,
    ).animate(CurvedAnimation(parent: _controller, curve: Curves.easeInOut));

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() {
        _hovered = false;
        _pressed = false;
      }),
      child: Tooltip(
        message: widget.tooltip,
        child: GestureDetector(
          onTapDown: (_) => setState(() => _pressed = true),
          onTapUp: (_) => setState(() => _pressed = false),
          onTapCancel: () => setState(() => _pressed = false),
          onTap: widget.onTap,
          child: AnimatedScale(
            scale: _pressed
                ? 0.94
                : _hovered
                ? 1.05
                : 1.0,
            duration: const Duration(milliseconds: 150),
            curve: Curves.easeOutBack,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              padding: EdgeInsets.symmetric(
                horizontal: widget.compact ? 8 : 12,
                vertical: 7,
              ),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [
                    const Color(
                      0xFFEF4444,
                    ).withValues(alpha: _hovered ? 0.24 : 0.14),
                    const Color(
                      0xFFBE123C,
                    ).withValues(alpha: _hovered ? 0.28 : 0.16),
                  ],
                ),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: const Color(
                    0xFFF43F5E,
                  ).withValues(alpha: _hovered ? 0.65 : 0.35),
                ),
                boxShadow: _hovered
                    ? [
                        BoxShadow(
                          color: const Color(
                            0xFFEF4444,
                          ).withValues(alpha: 0.26),
                          blurRadius: 12,
                          offset: const Offset(0, 3),
                        ),
                      ]
                    : null,
              ),
              child: AnimatedBuilder(
                animation: slideAnim,
                builder: (context, _) {
                  return Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Transform.translate(
                        offset: Offset(slideAnim.value, 0),
                        child: const AppSvgIcon(
                          assetPath: AppSvgAssets.logout,
                          size: 24,
                        ),
                      ),
                      if (!widget.compact) ...[
                        const SizedBox(width: 8),
                        const Text(
                          'Logout',
                          style: TextStyle(
                            color: Color(0xFFFEE2E2),
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ],
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _AnimatedExitBadge extends StatefulWidget {
  const _AnimatedExitBadge({required this.signingOut});

  final bool signingOut;

  @override
  State<_AnimatedExitBadge> createState() => _AnimatedExitBadgeState();
}

class _AnimatedExitBadgeState extends State<_AnimatedExitBadge>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: Duration(milliseconds: widget.signingOut ? 900 : 1500),
    )..repeat();
  }

  @override
  void didUpdateWidget(covariant _AnimatedExitBadge oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.signingOut != widget.signingOut) {
      _controller
        ..duration = Duration(milliseconds: widget.signingOut ? 900 : 1500)
        ..repeat();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        final wave = math.sin(_controller.value * 2 * math.pi);
        final scale = widget.signingOut
            ? 0.96 + (wave * 0.05)
            : 0.97 + (wave * 0.05);
        final slideX = widget.signingOut ? (_controller.value * 8.0) : (wave * 3.0);

        return Transform.scale(
          scale: scale,
          child: SizedBox(
            width: 80,
            height: 80,
            child: Stack(
              alignment: Alignment.center,
              children: [
                if (widget.signingOut)
                  const SizedBox(
                    width: 78,
                    height: 78,
                    child: CircularProgressIndicator(
                      strokeWidth: 3.2,
                      valueColor: AlwaysStoppedAnimation<Color>(AppColors.error),
                    ),
                  ),
                Container(
                  width: 68,
                  height: 68,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [
                        AppColors.error.withValues(alpha: 0.18),
                        AppColors.error.withValues(alpha: 0.06),
                      ],
                    ),
                    border: Border.all(
                      color: AppColors.error.withValues(alpha: 0.35),
                      width: 1.5,
                    ),
                  ),
                  child: Transform.translate(
                    offset: Offset(slideX, 0),
                    child: const Center(
                      child: AppSvgIcon(
                        assetPath: AppSvgAssets.logout,
                        size: 38,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
