import 'package:flutter/material.dart';
import 'package:hotel_management/core/theme/app_colors.dart';
import 'package:hotel_management/core/theme/app_spacing.dart';
import 'package:hotel_management/core/widgets/app_card.dart';

/// Live order tracking card with a 4-step progress bar and prominent Pay Now CTA.
class OrderProgressCard extends StatelessWidget {
  const OrderProgressCard({
    required this.order,
    required this.currency,
    required this.onPayNow,
    super.key,
  });

  final Map<String, dynamic> order;
  final String currency;
  final VoidCallback onPayNow;

  int _stepIndex(String status) {
    switch (status.toUpperCase()) {
      case 'PLACED':
      case 'PENDING':
      case 'CONFIRMED':
        return 0;
      case 'PREPARING':
        return 1;
      case 'READY':
        return 2;
      case 'SERVED':
      case 'COMPLETED':
      case 'PAID':
        return 3;
      default:
        return 0;
    }
  }

  @override
  Widget build(BuildContext context) {
    final status = (order['status']?.toString() ?? 'PLACED').toUpperCase();
    final isPaid = status == 'PAID';
    final isCancelled = status == 'CANCELLED' || status == 'REJECTED';
    final step = _stepIndex(status);
    final items = (order['items'] as List<dynamic>? ?? [])
        .map((e) => e as Map<String, dynamic>)
        .toList();
    final total = order['totalAmount']?.toString() ?? '0.00';

    const steps = [
      ('Placed', Icons.receipt_long_rounded),
      ('Preparing', Icons.soup_kitchen_rounded),
      ('Ready', Icons.room_service_rounded),
      ('Served', Icons.verified_rounded),
    ];

    return AppCard(
      borderColor: isCancelled
          ? AppColors.error
          : isPaid
          ? AppColors.success
          : AppColors.primary,
      backgroundColor: isCancelled
          ? AppColors.errorContainer
          : isPaid
          ? AppColors.successContainer
          : AppColors.primaryContainer.withValues(alpha: 0.45),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              CircleAvatar(
                backgroundColor: isCancelled
                    ? AppColors.error
                    : isPaid
                    ? AppColors.success
                    : AppColors.primary,
                child: Icon(
                  isCancelled
                      ? Icons.cancel_outlined
                      : isPaid
                      ? Icons.check_rounded
                      : Icons.local_dining_rounded,
                  color: Colors.white,
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Order #${order['orderNumber'] ?? ''}',
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    Text(
                      isPaid
                          ? 'Paid & Completed • ₹$total'
                          : isCancelled
                          ? 'Order $status • ₹$total'
                          : 'Live Status: $status • ₹$total',
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (!isCancelled) ...[
            const SizedBox(height: AppSpacing.md),
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: LinearProgressIndicator(
                value: isPaid ? 1.0 : (step + 1) / steps.length,
                minHeight: 8,
                backgroundColor: Colors.white,
                valueColor: AlwaysStoppedAnimation<Color>(
                  isPaid ? AppColors.success : AppColors.primary,
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: List.generate(steps.length, (i) {
                final done = isPaid || i <= step;
                final active = !isPaid && i == step;
                return Expanded(
                  child: Column(
                    children: [
                      Icon(
                        steps[i].$2,
                        size: 20,
                        color: done
                            ? (isPaid ? AppColors.success : AppColors.primary)
                            : Colors.grey.shade400,
                      ),
                      const SizedBox(height: 2),
                      Text(
                        steps[i].$1,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight:
                              active ? FontWeight.w800 : FontWeight.w500,
                          color: done ? Colors.black87 : Colors.grey.shade500,
                        ),
                      ),
                    ],
                  ),
                );
              }),
            ),
          ],
          if (items.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.sm),
            const Divider(height: 1),
            const SizedBox(height: AppSpacing.xs),
            ...items.take(4).map(
              (item) => Padding(
                padding: const EdgeInsets.symmetric(vertical: 2),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Text(
                        '${item['quantity']} × ${item['productName'] ?? item['name'] ?? 'Item'}',
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ),
                    Text(
                      '₹${item['lineTotal'] ?? item['unitPrice'] ?? ''}',
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
          if (!isPaid && !isCancelled) ...[
            const SizedBox(height: AppSpacing.md),
            FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.success,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              onPressed: onPayNow,
              icon: const Icon(Icons.qr_code_scanner_rounded),
              label: Text(
                'Pay Now • ₹$total',
                style: const TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 15,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
