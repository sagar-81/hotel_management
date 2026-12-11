import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:hotel_management/core/theme/app_colors.dart';
import 'package:hotel_management/core/theme/app_spacing.dart';

/// Shows an animated Logout & Exit confirmation dialog across all portals.
Future<void> showLogoutConfirmationDialog(
  BuildContext context, {
  required VoidCallback onLogout,
  String portalLabel = 'HotelFlow',
  String? userName,
}) async {
  final isMobileNative =
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);

  await showGeneralDialog<void>(
    context: context,
    barrierDismissible: true,
    barrierLabel: 'Logout confirmation',
    transitionDuration: const Duration(milliseconds: 240),
    pageBuilder: (ctx, _, _) => const SizedBox.shrink(),
    transitionBuilder: (ctx, anim, _, _) {
      final curved = CurvedAnimation(parent: anim, curve: Curves.easeOutBack);
      return ScaleTransition(
        scale: Tween<double>(begin: 0.88, end: 1.0).animate(curved),
        child: FadeTransition(
          opacity: anim,
          child: AlertDialog(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(20),
            ),
            contentPadding: const EdgeInsets.fromLTRB(24, 24, 24, 16),
            content: SizedBox(
              width: 360,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const _AnimatedExitBadge(),
                  const SizedBox(height: AppSpacing.md),
                  Text(
                    'Sign Out of $portalLabel?',
                    textAlign: TextAlign.center,
                    style: Theme.of(ctx).textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    userName != null && userName.isNotEmpty
                        ? 'Signed in as $userName. You will need to log in again to continue.'
                        : 'Are you sure you want to sign out of your account?',
                    textAlign: TextAlign.center,
                    style: Theme.of(ctx).textTheme.bodyMedium?.copyWith(
                      color: AppColors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          style: OutlinedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(vertical: 12),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          onPressed: () => Navigator.of(ctx).pop(),
                          child: const Text('Cancel'),
                        ),
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      Expanded(
                        child: FilledButton.icon(
                          style: FilledButton.styleFrom(
                            backgroundColor: AppColors.error,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(vertical: 12),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          onPressed: () {
                            Navigator.of(ctx).pop();
                            onLogout();
                          },
                          icon: const Icon(Icons.logout_rounded, size: 18),
                          label: const Text('Logout'),
                        ),
                      ),
                    ],
                  ),
                  if (isMobileNative) ...[
                    const SizedBox(height: AppSpacing.xs),
                    TextButton.icon(
                      onPressed: () {
                        Navigator.of(ctx).pop();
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
    },
  );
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
    final slideAnim = Tween<double>(begin: 0, end: _hovered ? 4.0 : 2.0).animate(
      CurvedAnimation(parent: _controller, curve: Curves.easeInOut),
    );

    return MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: Tooltip(
        message: widget.tooltip,
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: widget.onTap,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            padding: EdgeInsets.symmetric(
              horizontal: widget.compact ? 8 : 12,
              vertical: 8,
            ),
            decoration: BoxDecoration(
              color: _hovered
                  ? AppColors.error.withValues(alpha: 0.14)
                  : AppColors.error.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: _hovered
                    ? AppColors.error.withValues(alpha: 0.45)
                    : AppColors.error.withValues(alpha: 0.2),
              ),
            ),
            child: AnimatedBuilder(
              animation: slideAnim,
              builder: (context, _) {
                return Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Transform.translate(
                      offset: Offset(slideAnim.value, 0),
                      child: const Icon(
                        Icons.logout_rounded,
                        size: 20,
                        color: AppColors.error,
                      ),
                    ),
                    if (!widget.compact) ...[
                      const SizedBox(width: 8),
                      const Text(
                        'Logout',
                        style: TextStyle(
                          color: AppColors.error,
                          fontWeight: FontWeight.w600,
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
    );
  }
}

class _AnimatedExitBadge extends StatefulWidget {
  const _AnimatedExitBadge();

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
      duration: const Duration(milliseconds: 1400),
    )..repeat(reverse: true);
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
        final scale = 0.95 + (_controller.value * 0.1);
        final slideX = _controller.value * 4.0;
        return Transform.scale(
          scale: scale,
          child: Container(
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
              child: const Icon(
                Icons.logout_rounded,
                size: 32,
                color: AppColors.error,
              ),
            ),
          ),
        );
      },
    );
  }
}
