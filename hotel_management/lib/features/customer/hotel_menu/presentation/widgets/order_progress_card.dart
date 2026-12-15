import 'package:flutter/material.dart';
import 'package:hotel_management/core/theme/app_colors.dart';
import 'package:hotel_management/core/theme/app_spacing.dart';
import 'package:hotel_management/core/widgets/app_card.dart';
import 'package:hotel_management/core/widgets/order_date_time_badge.dart';
import 'package:hotel_management/features/customer/hotel_menu/data/models/hotel_menu_models.dart';

/// Live order tracking card with a 4-step progress bar and prominent Pay Now CTA.
class OrderProgressCard extends StatelessWidget {
  const OrderProgressCard({
    required this.order,
    required this.currency,
    required this.onPayNow,
    this.onAddMoreItems,
    this.onUpdateTip,
    super.key,
  });

  final CustomerOrder order;
  final String currency;
  final VoidCallback onPayNow;
  final VoidCallback? onAddMoreItems;
  final ValueChanged<double>? onUpdateTip;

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
    final status = order.status;
    final isPaid = order.isPaid;
    final isCancelled = order.isCancelled;
    final step = _stepIndex(status);
    final total = order.totalAmount;
    final discountAmt = double.tryParse(order.discountAmount) ?? 0.0;
    final taxAmt = double.tryParse(order.taxAmount) ?? 0.0;
    final platformFeeAmt = double.tryParse(order.platformFeeAmount) ?? 0.0;
    final tipAmt = double.tryParse(order.tipAmount) ?? 0.0;
    final timestamp = order.createdAt ?? order.updatedAt;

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
                      'Order #${order.orderNumber}',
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
                    if (timestamp != null && timestamp.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      OrderDateTimeBadge(timestamp: timestamp, compact: true),
                    ],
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
          if (order.items.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.sm),
            const Divider(height: 1),
            const SizedBox(height: AppSpacing.xs),
            ...order.items.map(
              (item) => Padding(
                padding: const EdgeInsets.symmetric(vertical: 2),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Text(
                        '${item.quantity} × ${item.productName}',
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ),
                    Text(
                      '₹${item.lineTotal}',
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const Divider(height: 12),
            _BillLine(label: 'Item Subtotal', value: '₹${order.subtotalAmount}'),
            if (discountAmt > 0)
              _BillLine(
                label: 'Coupon (${order.couponCode ?? 'DISCOUNT'})',
                value: '- ₹${order.discountAmount}',
                valueColor: AppColors.success,
              ),
            if (taxAmt > 0) ...[
              _BillLine(
                label: 'CGST',
                value: '₹${(taxAmt / 2).toStringAsFixed(2)}',
              ),
              _BillLine(
                label: 'SGST',
                value: '₹${(taxAmt / 2).toStringAsFixed(2)}',
              ),
            ],
            if (platformFeeAmt > 0)
              _BillLine(
                label: 'Platform Fee',
                value: '₹${order.platformFeeAmount}',
              ),
            if (tipAmt > 0)
              _BillLine(
                label: 'Tip for Hotel',
                value: '₹${order.tipAmount}',
                valueColor: AppColors.success,
              ),
            const SizedBox(height: 4),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Grand Total',
                  style: Theme.of(context).textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                Text(
                  '₹$total',
                  style: Theme.of(context).textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w800,
                    color: AppColors.primary,
                  ),
                ),
              ],
            ),
          ],
          if (!isPaid && !isCancelled) ...[
            if (onUpdateTip != null) ...[
              const SizedBox(height: AppSpacing.md),
              Text(
                'Add Tip for Hotel (Optional)',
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
                      selected: tipAmt == amt,
                      onSelected: (_) => onUpdateTip!(amt),
                    ),
                ],
              ),
            ],
            const SizedBox(height: AppSpacing.md),
            Row(
              children: [
                if (onAddMoreItems != null) ...[
                  Expanded(
                    child: OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      onPressed: onAddMoreItems,
                      icon: const Icon(Icons.add_shopping_cart_rounded),
                      label: const Text(
                        'Add More Items',
                        style: TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                ],
                Expanded(
                  child: FilledButton.icon(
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
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _BillLine extends StatelessWidget {
  const _BillLine({
    required this.label,
    required this.value,
    this.valueColor,
  });

  final String label;
  final String value;
  final Color? valueColor;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 1.5),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: Theme.of(
              context,
            ).textTheme.bodySmall?.copyWith(color: AppColors.textSecondary),
          ),
          Text(
            value,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
              fontWeight: FontWeight.w600,
              color: valueColor,
            ),
          ),
        ],
      ),
    );
  }
}
