import 'package:flutter/material.dart';
import 'package:hotel_management/core/theme/app_colors.dart';

/// Formats an ISO-8601 timestamp (or DateTime) into a readable local date & time
/// string, e.g. "Today, 11 Dec 2026 • 09:10 AM" or "10 Dec 2026 • 08:45 PM".
String formatOrderDateTime(dynamic raw) {
  DateTime? dt;
  if (raw is DateTime) {
    dt = raw.toLocal();
  } else if (raw != null) {
    final s = raw.toString().trim();
    if (s.isNotEmpty) {
      dt = DateTime.tryParse(s)?.toLocal();
    }
  }
  if (dt == null) return '';

  const months = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];

  final now = DateTime.now();
  final isToday =
      dt.year == now.year && dt.month == now.month && dt.day == now.day;
  final datePart = '${dt.day.toString().padLeft(2, '0')} ${months[dt.month - 1]} ${dt.year}';
  final hour12 = dt.hour % 12 == 0 ? 12 : dt.hour % 12;
  final minute = dt.minute.toString().padLeft(2, '0');
  final period = dt.hour >= 12 ? 'PM' : 'AM';
  final timePart = '${hour12.toString().padLeft(2, '0')}:$minute $period';

  return isToday ? 'Today, $datePart • $timePart' : '$datePart • $timePart';
}

/// Picks the best available timestamp from an order map (`placedAt`, `createdAt`, `updatedAt`).
String? extractOrderTimestamp(Map<String, dynamic> order) {
  for (final key in const ['placedAt', 'createdAt', 'updatedAt']) {
    final val = order[key]?.toString().trim();
    if (val != null && val.isNotEmpty) return val;
  }
  return null;
}

/// Highlighted pill badge displaying an order's local date and time.
class OrderDateTimeBadge extends StatelessWidget {
  const OrderDateTimeBadge({
    required this.timestamp,
    this.compact = false,
    super.key,
  });

  final dynamic timestamp;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final label = formatOrderDateTime(timestamp);
    if (label.isEmpty) return const SizedBox.shrink();

    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 8 : 10,
        vertical: compact ? 4 : 5,
      ),
      decoration: BoxDecoration(
        color: AppColors.primaryContainer.withValues(alpha: 0.75),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: AppColors.primary.withValues(alpha: 0.25),
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.schedule_rounded,
            size: compact ? 13 : 14,
            color: AppColors.primary,
          ),
          const SizedBox(width: 5),
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: compact ? 11 : 12,
                fontWeight: FontWeight.w700,
                color: AppColors.primary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
