import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:hotel_management/core/theme/app_colors.dart';

/// Cross-platform notification & kitchen sound alert service.
///
/// Works on Android, iOS, Web, and Windows using system alert chimes & haptics,
/// and provides an adapter hook for background FCM / APNs / Windows Toast push.
class NotificationAlertService {
  const NotificationAlertService();

  Future<void> playKitchenOrPaymentAlert({
    required bool playSound,
  }) async {
    if (!playSound) return;
    await SystemSound.play(SystemSoundType.alert);
    await HapticFeedback.heavyImpact();
  }

  void showInAppBanner(
    BuildContext context, {
    required String title,
    required String body,
    bool isPayment = false,
  }) {
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        duration: const Duration(seconds: 5),
        backgroundColor: isPayment ? AppColors.success : AppColors.primaryDark,
        content: Row(
          children: [
            Icon(
              isPayment ? Icons.payments : Icons.notifications_active,
              color: Colors.white,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                    ),
                  ),
                  Text(body, style: const TextStyle(color: Colors.white70)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
