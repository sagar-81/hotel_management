import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:hotel_management/core/constants/app_constants.dart';
import 'package:hotel_management/core/services/voice_alert_service.dart';
import 'package:hotel_management/core/theme/app_colors.dart';
import 'package:hotel_management/core/theme/app_spacing.dart';
import 'package:hotel_management/core/widgets/app_button.dart';
import 'package:hotel_management/core/widgets/app_status_badge.dart';

/// Displays a clean Kitchen Order Ticket (KOT) preview and triggers printing.
class KotPrintService {
  KotPrintService._();

  static Future<void> showKotPrintDialog(
    BuildContext context,
    Map<String, dynamic> kotData, {
    bool autoPrint = false,
  }) async {
    final starters =
        (kotData['starters'] as List<dynamic>? ?? [])
            .cast<Map<String, dynamic>>();
    final mains =
        (kotData['mainCourses'] as List<dynamic>? ?? [])
            .cast<Map<String, dynamic>>();
    final printableText = (kotData['printableText'] as String?) ?? '';
    final isPaid = kotData['isPaid'] == true;
    final tableNo = kotData['tableNumber'];

    if (autoPrint) {
      VoiceAlertService.printCurrentPage();
    }

    if (!context.mounted) return;
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Row(
          children: [
            const Icon(Icons.print_outlined, color: AppColors.primary),
            const SizedBox(width: AppSpacing.xs),
            Expanded(
              child: Text(
                'KOT #${kotData['orderNumber'] ?? ''}',
                overflow: TextOverflow.ellipsis,
              ),
            ),
            AppStatusBadge(
              label: isPaid ? 'PAID' : 'UNPAID',
              tone: isPaid ? AppStatusTone.success : AppStatusTone.warning,
            ),
          ],
        ),
        content: SizedBox(
          width: 400,
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  '${kotData['hotelName'] ?? AppConstants.appName} • ${tableNo != null ? 'Table $tableNo' : 'Takeaway'}',
                  style: Theme.of(context).textTheme.titleSmall,
                ),
                if (kotData['customerName'] != null)
                  Text(
                    'Guest: ${kotData['customerName']} (${kotData['customerPhone'] ?? ''})',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                const Divider(height: AppSpacing.md),
                if (starters.isNotEmpty) ...[
                  Text(
                    'STARTERS',
                    style: Theme.of(context).textTheme.labelLarge?.copyWith(
                      color: AppColors.warning,
                    ),
                  ),
                  const SizedBox(height: 4),
                  ...starters.map(
                    (s) {
                      final local =
                          s['productNameLocal']?.toString().trim() ?? '';
                      final note =
                          s['specialInstructions']?.toString().trim() ?? '';
                      return Padding(
                        padding: const EdgeInsets.symmetric(vertical: 3),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '${s['quantity']} × ${s['productName']}'
                              '${local.isNotEmpty ? ' ($local)' : ''}',
                              style: const TextStyle(fontWeight: FontWeight.w700),
                            ),
                            if (note.isNotEmpty)
                              Text(
                                '   Note: $note',
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: Color(0xFFB45309),
                                ),
                              ),
                          ],
                        ),
                      );
                    },
                  ),
                  const Divider(height: AppSpacing.md),
                ],
                if (mains.isNotEmpty) ...[
                  Text(
                    'LUNCH / MAIN COURSE',
                    style: Theme.of(context).textTheme.labelLarge?.copyWith(
                      color: AppColors.primary,
                    ),
                  ),
                  const SizedBox(height: 4),
                  ...mains.map(
                    (m) {
                      final local =
                          m['productNameLocal']?.toString().trim() ?? '';
                      final note =
                          m['specialInstructions']?.toString().trim() ?? '';
                      return Padding(
                        padding: const EdgeInsets.symmetric(vertical: 3),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '${m['quantity']} × ${m['productName']}'
                              '${local.isNotEmpty ? ' ($local)' : ''}',
                              style: const TextStyle(fontWeight: FontWeight.w700),
                            ),
                            if (note.isNotEmpty)
                              Text(
                                '   Note: $note',
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: Color(0xFFB45309),
                                ),
                              ),
                          ],
                        ),
                      );
                    },
                  ),
                  const Divider(height: AppSpacing.md),
                ],
                if (kotData['notes'] != null &&
                    kotData['notes'].toString().isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                    child: Text('Notes: ${kotData['notes']}'),
                  ),
                Text(
                  'Total: ${kotData['currency'] ?? 'INR'} ${kotData['totalAmount'] ?? '0.00'}',
                  style: Theme.of(context).textTheme.titleSmall,
                ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () async {
              await Clipboard.setData(ClipboardData(text: printableText));
              if (ctx.mounted) {
                ScaffoldMessenger.of(ctx).showSnackBar(
                  const SnackBar(content: Text('KOT copied for thermal printer')),
                );
              }
            },
            child: const Text('Copy Text'),
          ),
          AppButton(
            label: 'Print to Kitchen',
            icon: Icons.print,
            fullWidth: false,
            onPressed: () {
              VoiceAlertService.printCurrentPage();
              Navigator.of(ctx).pop();
            },
          ),
        ],
      ),
    );
  }
}
