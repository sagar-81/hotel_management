import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:hotel_management/core/services/royal_bill_service.dart';
import 'package:hotel_management/core/theme/app_colors.dart';
import 'package:hotel_management/core/theme/app_spacing.dart';
import 'package:hotel_management/core/utils/external_launcher.dart';
import 'package:hotel_management/core/widgets/app_card.dart';
import 'package:hotel_management/core/widgets/app_svg_icon.dart';
import 'package:hotel_management/core/widgets/order_date_time_badge.dart';
import 'package:hotel_management/features/customer/hotel_menu/data/models/hotel_menu_models.dart';

/// Live order tracking card with a 4-step progress bar and prominent Pay Now CTA.
class OrderProgressCard extends StatelessWidget {
  const OrderProgressCard({
    required this.order,
    required this.currency,
    required this.onPayNow,
    this.hotelName,
    this.upiId,
    this.upiPayeeName,
    this.googleReviewUrl,
    this.onAddMoreItems,
    this.onUpdateTip,
    this.onViewBill,
    this.onDownloadBill,
    super.key,
  });

  final CustomerOrder order;
  final String currency;
  final VoidCallback onPayNow;
  final String? hotelName;
  final String? upiId;
  final String? upiPayeeName;
  final String? googleReviewUrl;
  final VoidCallback? onAddMoreItems;
  final ValueChanged<double>? onUpdateTip;
  final VoidCallback? onViewBill;
  final VoidCallback? onDownloadBill;

  int _stepIndex(String status) {
    switch (status.toUpperCase()) {
      case 'PLACED':
      case 'PENDING':
      case 'ACCEPTED':
      case 'CONFIRMED':
        return 0;
      case 'PREPARING':
        return 1;
      case 'READY':
        return 2;
      case 'SERVED':
      case 'COMPLETED':
        return 3;
      case 'PAYMENT_PENDING':
      case 'PAID':
        return 4;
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
      ('Payment', Icons.payments_rounded),
    ];
    final isPaymentPending = status.toUpperCase() == 'PAYMENT_PENDING';

    final Gradient cardGradient = isCancelled
        ? const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFFFFFFFF), Color(0xFFFEE2E2)],
          )
        : isPaid
        ? const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFFFFFFFF), Color(0xFFD1FAE5)],
          )
        : const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFFFFFFFF), Color(0xFFDBEAFE)],
          );

    final Color activeAccent = isCancelled
        ? const Color(0xFFDC2626)
        : isPaid
        ? const Color(0xFF059669)
        : const Color(0xFF2563EB);

    return AppCard(
      borderColor: activeAccent,
      gradient: cardGradient,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            margin: const EdgeInsets.only(bottom: AppSpacing.sm),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: isCancelled
                    ? const [
                        Color(0xFF991B1B),
                        Color(0xFFDC2626),
                        Color(0xFFEF4444),
                      ]
                    : isPaid
                    ? const [
                        Color(0xFF065F46),
                        Color(0xFF059669),
                        Color(0xFF10B981),
                      ]
                    : const [
                        Color(0xFF1D4ED8),
                        Color(0xFF2563EB),
                        Color(0xFF3B82F6),
                      ],
              ),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Row(
              children: [
                Icon(
                  isCancelled
                      ? Icons.cancel_outlined
                      : isPaid
                      ? Icons.verified_rounded
                      : Icons.local_fire_department_rounded,
                  size: 16,
                  color: Colors.white,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    isCancelled
                        ? 'ORDER $status'
                        : isPaid
                        ? 'PAYMENT COMPLETED • PAID'
                        : 'ACTIVE ORDER • $status',
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w800,
                      fontSize: 12,
                      letterSpacing: 0.4,
                    ),
                  ),
                ),
              ],
            ),
          ),
          Row(
            children: [
              CircleAvatar(
                backgroundColor: activeAccent,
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
                          : isPaymentPending
                          ? 'Served • Ready for Payment • ₹$total'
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
                  isPaid ? const Color(0xFF059669) : const Color(0xFF2563EB),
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
                            ? (isPaid
                                  ? const Color(0xFF059669)
                                  : const Color(0xFF2563EB))
                            : Colors.grey.shade400,
                      ),
                      const SizedBox(height: 2),
                      Text(
                        steps[i].$1,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: active
                              ? FontWeight.w800
                              : FontWeight.w500,
                          color: done ? Colors.black87 : Colors.grey.shade500,
                        ),
                      ),
                    ],
                  ),
                );
              }),
            ),
            if (!isPaid &&
                !order.isCompletedOrServed &&
                status.toUpperCase() != 'READY') ...[
              const SizedBox(height: AppSpacing.md),
              _LiveWaitingTimerBanner(order: order),
            ],
          ],
          if (order.waiter != null) ...[
            const SizedBox(height: AppSpacing.md),
            _AssignedWaiterCard(waiter: order.waiter!),
          ],
          if (order.items.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.sm),
            const Divider(height: 1),
            const SizedBox(height: AppSpacing.xs),
            ...order.items.map((item) {
              final rawName = item.productName;
              final match = RegExp(r'^(.*)\s\(([^)]+)\)$').firstMatch(rawName);
              final dishName = match != null ? match.group(1)! : rawName;
              final portionTag = match?.group(2);
              return Padding(
                padding: const EdgeInsets.symmetric(vertical: 2.5),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Wrap(
                            crossAxisAlignment: WrapCrossAlignment.center,
                            spacing: 6,
                            children: [
                              Text(
                                '${item.quantity} × $dishName'
                                '${item.productNameLocal != null ? ' (${item.productNameLocal})' : ''}',
                                style: Theme.of(context).textTheme.bodySmall
                                    ?.copyWith(fontWeight: FontWeight.w600),
                              ),
                              if (portionTag != null && portionTag.isNotEmpty)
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
                                    portionTag.toUpperCase(),
                                    style: const TextStyle(
                                      fontSize: 10,
                                      fontWeight: FontWeight.w800,
                                      color: AppColors.primary,
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                        Text(
                          '₹${item.lineTotal}',
                          style: Theme.of(context).textTheme.bodySmall
                              ?.copyWith(fontWeight: FontWeight.w600),
                        ),
                      ],
                    ),
                    if (item.specialInstructions != null &&
                        item.specialInstructions!.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 2, left: 4),
                        child: Text(
                          'Note: ${item.specialInstructions}',
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: Color(0xFFB45309),
                          ),
                        ),
                      ),
                  ],
                ),
              );
            }),
            const Divider(height: 12),
            _BillLine(
              label: 'Item Subtotal',
              value: '₹${order.subtotalAmount}',
            ),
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
                  style: Theme.of(
                    context,
                  ).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w800),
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
            if (upiId != null && upiId!.trim().isNotEmpty) ...[
              const SizedBox(height: AppSpacing.sm),
              _InlineExactUpiQrBox(
                upiId: upiId!.trim(),
                hotelName: hotelName ?? 'Hotel',
                payeeName: upiPayeeName,
                amount: double.tryParse(total) ?? 0.0,
                orderNumber: order.orderNumber,
              ),
            ],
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
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [Color(0xFF059669), Color(0xFF0D9488)],
                      ),
                      borderRadius: BorderRadius.circular(14),
                      boxShadow: [
                        BoxShadow(
                          color: const Color(0xFF059669).withValues(alpha: 0.3),
                          blurRadius: 12,
                          offset: const Offset(0, 5),
                        ),
                      ],
                    ),
                    child: FilledButton.icon(
                      style: FilledButton.styleFrom(
                        backgroundColor: Colors.transparent,
                        shadowColor: Colors.transparent,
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
                ),
              ],
            ),
            if (upiId != null && upiId!.trim().isNotEmpty) ...[
              const SizedBox(height: AppSpacing.sm),
              _InlineExactUpiQrBox(
                upiId: upiId!.trim(),
                hotelName: hotelName ?? 'Hotel',
                payeeName: upiPayeeName,
                amount: double.tryParse(total) ?? 0.0,
                orderNumber: order.orderNumber,
              ),
            ],
          ],
          if (!isCancelled &&
              order.isCompletedOrServed &&
              (onViewBill != null || onDownloadBill != null)) ...[
            const SizedBox(height: AppSpacing.md),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: const Color(0xFFFFFDF7),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: const Color(0xFFD97706).withValues(alpha: 0.55),
                  width: 1.3,
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Row(
                    children: [
                      Icon(
                        Icons.workspace_premium_rounded,
                        size: 16,
                        color: Color(0xFFB45309),
                      ),
                      SizedBox(width: 6),
                      Text(
                        'Official Hotel Royal Bill Ready',
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w800,
                          color: Color(0xFF6B1D2F),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      if (onViewBill != null)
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
                            onPressed: onViewBill,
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
                      if (onViewBill != null && onDownloadBill != null)
                        const SizedBox(width: 10),
                      if (onDownloadBill != null)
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
                            onPressed: onDownloadBill,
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
              ),
            ),
            if (isPaid &&
                googleReviewUrl != null &&
                googleReviewUrl!.trim().isNotEmpty) ...[
              const SizedBox(height: 8),
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  foregroundColor: const Color(0xFFB45309),
                  side: const BorderSide(color: Color(0xFFF59E0B)),
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                onPressed: () => launchExternalContact(
                  context,
                  uriString: googleReviewUrl!.trim(),
                  displayValue: googleReviewUrl!.trim(),
                ),
                icon: const Icon(Icons.star_rounded, color: Color(0xFFF59E0B)),
                label: const Text(
                  'Loved our food? Rate Us 5★ on Google',
                  style: TextStyle(fontWeight: FontWeight.w800),
                ),
              ),
            ],
          ],
        ],
      ),
    );
  }
}

class _BillLine extends StatelessWidget {
  const _BillLine({required this.label, required this.value, this.valueColor});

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

class _AssignedWaiterCard extends StatelessWidget {
  const _AssignedWaiterCard({required this.waiter});

  final AssignedWaiter waiter;

  @override
  Widget build(BuildContext context) {
    final photo = waiter.photoUrl ?? '';
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF0F172A), Color(0xFF1E3A8A), Color(0xFF1D4ED8)],
        ),
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF1E3A8A).withValues(alpha: 0.28),
            blurRadius: 12,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            width: 50,
            height: 50,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: Colors.white.withValues(alpha: 0.2),
              border: Border.all(color: Colors.white, width: 2),
            ),
            clipBehavior: Clip.antiAlias,
            child: photo.isNotEmpty
                ? Image.network(
                    photo,
                    fit: BoxFit.cover,
                    errorBuilder: (_, _, _) => Center(
                      child: Text(
                        waiter.name.isNotEmpty
                            ? waiter.name[0].toUpperCase()
                            : 'W',
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w800,
                          fontSize: 20,
                        ),
                      ),
                    ),
                  )
                : Center(
                    child: Text(
                      waiter.name.isNotEmpty
                          ? waiter.name[0].toUpperCase()
                          : 'W',
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w800,
                        fontSize: 20,
                      ),
                    ),
                  ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.18),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: const Text(
                    'YOUR ASSIGNED WAITER',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 9.5,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.5,
                    ),
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  waiter.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w800,
                    fontSize: 15,
                  ),
                ),
                if (waiter.phone.isNotEmpty)
                  Text(
                    waiter.phone,
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.85),
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
              ],
            ),
          ),
          if (waiter.phone.isNotEmpty)
            FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: const Color(0xFF10B981),
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 10,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              onPressed: () => launchExternalContact(
                context,
                uriString: 'tel:${waiter.phone}',
                displayValue: waiter.phone,
              ),
              icon: const AppSvgIcon(
                assetPath: AppSvgAssets.call,
                size: 18,
                withShadow: false,
              ),
              label: const Text(
                'Call',
                style: TextStyle(fontWeight: FontWeight.w800),
              ),
            ),
        ],
      ),
    );
  }
}

class _InlineExactUpiQrBox extends StatefulWidget {
  const _InlineExactUpiQrBox({
    required this.upiId,
    required this.hotelName,
    required this.amount,
    required this.orderNumber,
    this.payeeName,
  });

  final String upiId;
  final String hotelName;
  final String? payeeName;
  final double amount;
  final String orderNumber;

  @override
  State<_InlineExactUpiQrBox> createState() => _InlineExactUpiQrBoxState();
}

class _InlineExactUpiQrBoxState extends State<_InlineExactUpiQrBox> {
  Future<String?>? _qrFuture;
  String? _lastUrl;

  String? get _upiUrl => RoyalBillService.buildExactUpiPayUrl(
    upiId: widget.upiId,
    hotelName: widget.hotelName,
    payeeName: widget.payeeName,
    amount: widget.amount,
    orderNumber: widget.orderNumber,
  );

  @override
  void initState() {
    super.initState();
    _ensureFuture();
  }

  @override
  void didUpdateWidget(covariant _InlineExactUpiQrBox oldWidget) {
    super.didUpdateWidget(oldWidget);
    _ensureFuture();
  }

  void _ensureFuture() {
    final url = _upiUrl;
    if (url != null && url != _lastUrl) {
      _lastUrl = url;
      _qrFuture = RoyalBillService.fetchUpiQrSvg(url);
    }
  }

  @override
  Widget build(BuildContext context) {
    final upiUrl = _upiUrl;
    if (upiUrl == null) return const SizedBox.shrink();
    final amtStr = widget.amount.toStringAsFixed(2);

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFFF0FDF4),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: const Color(0xFF10B981).withValues(alpha: 0.45),
        ),
      ),
      child: Row(
        children: [
          FutureBuilder<String?>(
            future: _qrFuture,
            builder: (_, snap) {
              if (snap.connectionState == ConnectionState.waiting) {
                return const SizedBox(
                  width: 92,
                  height: 92,
                  child: Center(
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                );
              }
              final svg = snap.data;
              if (svg == null || svg.isEmpty) {
                return const SizedBox.shrink();
              }
              return Container(
                padding: const EdgeInsets.all(5),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: const Color(0xFFA7F3D0)),
                ),
                child: SvgPicture.string(svg, width: 88, height: 88),
              );
            },
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFF047857),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    '0% FEE • EXACT ₹$amtStr LOCKED',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 10,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                const SizedBox(height: 5),
                const Text(
                  'Scan with GPay / PhonePe / Paytm',
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 12.5,
                    color: Color(0xFF065F46),
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  'UPI: ${widget.upiId}',
                  style: const TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF047857),
                  ),
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    FilledButton.icon(
                      style: FilledButton.styleFrom(
                        backgroundColor: const Color(0xFF059669),
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 6,
                        ),
                        minimumSize: Size.zero,
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                      onPressed: () => launchExternalContact(
                        context,
                        uriString: upiUrl,
                        displayValue: widget.upiId,
                      ),
                      icon: const Icon(Icons.open_in_new_rounded, size: 14),
                      label: const Text(
                        'Open UPI App',
                        style: TextStyle(fontSize: 11.5),
                      ),
                    ),
                    OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 6,
                        ),
                        minimumSize: Size.zero,
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                      onPressed: () {
                        Clipboard.setData(ClipboardData(text: widget.upiId));
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('UPI ID copied!')),
                        );
                      },
                      icon: const Icon(Icons.copy_outlined, size: 13),
                      label: const Text(
                        'Copy UPI',
                        style: TextStyle(fontSize: 11.5),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _LiveWaitingTimerBanner extends StatefulWidget {
  const _LiveWaitingTimerBanner({required this.order});

  final CustomerOrder order;

  @override
  State<_LiveWaitingTimerBanner> createState() =>
      _LiveWaitingTimerBannerState();
}

class _LiveWaitingTimerBannerState extends State<_LiveWaitingTimerBanner> {
  Timer? _ticker;
  DateTime _now = DateTime.now();

  @override
  void initState() {
    super.initState();
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() => _now = DateTime.now());
    });
  }

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final totalMins =
        widget.order.estimatedPrepMinutes + widget.order.extraPrepMinutes;
    final createdAt = widget.order.createdAt != null
        ? (DateTime.tryParse(widget.order.createdAt!)?.toLocal() ?? _now)
        : _now;
    final targetAt =
        widget.order.estimatedReadyAt?.toLocal() ??
        createdAt.add(Duration(minutes: totalMins));
    final remaining = targetAt.difference(_now);
    final totalSpanSecs = targetAt
        .difference(createdAt)
        .inSeconds
        .clamp(60, 14400);
    final elapsedSecs = _now
        .difference(createdAt)
        .inSeconds
        .clamp(0, totalSpanSecs);
    final progress = (elapsedSecs / totalSpanSecs).clamp(0.05, 1.0);
    final isOverdue = remaining.inSeconds <= 0;

    final remMins = isOverdue ? 0 : remaining.inMinutes;
    final remSecs = isOverdue ? 0 : (remaining.inSeconds % 60);
    final countdownText =
        '${remMins.toString().padLeft(2, '0')}:${remSecs.toString().padLeft(2, '0')}';

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: isOverdue
              ? AppColors.warning.withValues(alpha: 0.45)
              : const Color(0xFFBFDBFE),
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Icon(
                isOverdue ? Icons.soup_kitchen_rounded : Icons.timer_outlined,
                size: 16,
                color: isOverdue ? const Color(0xFFB45309) : AppColors.primary,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  isOverdue
                      ? 'Almost ready in kitchen'
                      : 'Wait time: ~$totalMins min'
                            '${widget.order.extraPrepMinutes > 0 ? ' (+${widget.order.extraPrepMinutes}m)' : ''}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 12.5,
                    color: AppColors.textPrimary,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: isOverdue
                      ? AppColors.warningContainer
                      : AppColors.primary,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  isOverdue ? 'Soon' : countdownText,
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 12,
                    color: isOverdue ? const Color(0xFFB45309) : Colors.white,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          ClipRRect(
            borderRadius: BorderRadius.circular(999),
            child: LinearProgressIndicator(
              value: progress,
              minHeight: 3,
              backgroundColor: AppColors.surfaceVariant,
              valueColor: AlwaysStoppedAnimation<Color>(
                isOverdue ? AppColors.warning : AppColors.primary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
