import 'package:flutter/material.dart';
import 'package:hotel_management/app/di/injection_container.dart';
import 'package:hotel_management/core/errors/exceptions.dart';
import 'package:hotel_management/core/theme/app_spacing.dart';
import 'package:hotel_management/core/widgets/app_button.dart';
import 'package:hotel_management/core/widgets/app_text_field.dart';
import 'package:hotel_management/features/support/data/datasources/support_remote_datasource.dart';

class ProductRatingDialog extends StatefulWidget {
  const ProductRatingDialog({
    required this.orderId,
    required this.productId,
    required this.productName,
    this.orderNumber,
    super.key,
  });

  final String orderId;
  final String productId;
  final String productName;
  final String? orderNumber;

  @override
  State<ProductRatingDialog> createState() => _ProductRatingDialogState();
}

class _ProductRatingDialogState extends State<ProductRatingDialog> {
  int _rating = 5;
  final _reviewCtrl = TextEditingController();
  bool _submitting = false;

  @override
  void dispose() {
    _reviewCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text('Rate ${widget.productName}'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: List.generate(5, (i) {
              final star = i + 1;
              return IconButton(
                icon: Icon(
                  star <= _rating ? Icons.star : Icons.star_border,
                  color: Colors.amber,
                  size: 32,
                ),
                onPressed: () => setState(() => _rating = star),
              );
            }),
          ),
          const SizedBox(height: AppSpacing.sm),
          AppTextField(
            controller: _reviewCtrl,
            label: 'Write a review (Optional)',
            maxLines: 3,
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        AppButton(
          label: _submitting ? 'Submitting...' : 'Submit Rating',
          fullWidth: false,
          onPressed: _submitting
              ? null
              : () async {
                  setState(() => _submitting = true);
                  try {
                    await sl<SupportRemoteDataSource>().rateOrderProduct(
                      widget.orderId,
                      {
                        'productId': widget.productId,
                        'rating': _rating,
                        if (_reviewCtrl.text.trim().isNotEmpty)
                          'review': _reviewCtrl.text.trim(),
                        if (widget.orderNumber != null)
                          'orderNumber': widget.orderNumber,
                      },
                    );
                    if (context.mounted) Navigator.of(context).pop(true);
                  } catch (e) {
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(
                            'Failed to submit rating: ${formatErrorMessage(e)}',
                          ),
                        ),
                      );
                    }
                  } finally {
                    if (mounted) setState(() => _submitting = false);
                  }
                },
        ),
      ],
    );
  }
}
