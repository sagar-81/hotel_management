import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:hotel_management/app/di/injection_container.dart';
import 'package:hotel_management/core/notifications/notification_alert_service.dart';
import 'package:hotel_management/core/theme/app_colors.dart';
import 'package:hotel_management/core/theme/app_spacing.dart';
import 'package:hotel_management/core/widgets/app_button.dart';
import 'package:hotel_management/core/widgets/app_card.dart';
import 'package:hotel_management/core/widgets/app_loading_indicator.dart';
import 'package:hotel_management/core/widgets/app_state_view.dart';
import 'package:hotel_management/core/widgets/app_status_badge.dart';
import 'package:hotel_management/features/hotel_vendor/notifications/presentation/bloc/vendor_notifications_cubit.dart';

class VendorNotificationsPage extends StatefulWidget {
  const VendorNotificationsPage({super.key});

  @override
  State<VendorNotificationsPage> createState() =>
      _VendorNotificationsPageState();
}

class _VendorNotificationsPageState extends State<VendorNotificationsPage> {
  @override
  void initState() {
    super.initState();
    context.read<VendorNotificationsCubit>().loadNotifications();
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return BlocBuilder<VendorNotificationsCubit, VendorNotificationsState>(
      builder: (context, state) {
        return Padding(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Column(
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Unread Alerts: ${state.unreadCount}',
                    style: textTheme.titleSmall,
                  ),
                  Row(
                    children: [
                      AppButton(
                        label: 'Test Kitchen Sound',
                        icon: Icons.volume_up_outlined,
                        fullWidth: false,
                        onPressed: () async {
                          final alert = sl<NotificationAlertService>();
                          await alert.playKitchenOrPaymentAlert(playSound: true);
                          if (context.mounted) {
                            alert.showInAppBanner(
                              context,
                              title: 'New Order ORD-DEMO (Table 04)',
                              body: '3 item(s) • Ready for kitchen acceptance',
                            );
                          }
                        },
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      AppButton(
                        label: 'Mark All Read',
                        fullWidth: false,
                        onPressed: () => context
                            .read<VendorNotificationsCubit>()
                            .markAllRead(),
                      ),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.md),
              Expanded(
                child: state.isLoading && state.items.isEmpty
                    ? const AppLoadingIndicator(message: 'Loading alerts...')
                    : state.errorMessage != null && state.items.isEmpty
                    ? AppEmptyState(
                        icon: Icons.notifications_off_outlined,
                        title: 'Unable to load notifications',
                        message: state.errorMessage!,
                        actionLabel: 'Retry',
                        onAction: () => context
                            .read<VendorNotificationsCubit>()
                            .loadNotifications(),
                      )
                    : state.items.isEmpty
                    ? const AppEmptyState(
                        icon: Icons.notifications_none,
                        title: 'No alerts yet',
                        message:
                            'New orders (with table numbers) and payment alerts will appear here with sound.',
                      )
                    : ListView.separated(
                        itemCount: state.items.length,
                        separatorBuilder: (_, _) =>
                            const SizedBox(height: AppSpacing.xs),
                        itemBuilder: (ctx, i) {
                          final n = state.items[i];
                          final isPayment = n.type == 'PAYMENT_RECEIVED';
                          return AppCard(
                            child: ListTile(
                              leading: CircleAvatar(
                                backgroundColor: isPayment
                                    ? AppColors.successContainer
                                    : AppColors.primaryContainer,
                                child: Icon(
                                  isPayment
                                      ? Icons.payments_outlined
                                      : Icons.kitchen_outlined,
                                  color: isPayment
                                      ? AppColors.success
                                      : AppColors.primary,
                                ),
                              ),
                              title: Text(n.title, style: textTheme.titleSmall),
                              subtitle: Text(
                                '${n.body}${n.tableNumber != null ? ' • Table ${n.tableNumber}' : ''}',
                              ),
                              trailing: AppStatusBadge(
                                label: n.isRead ? 'READ' : 'NEW',
                                tone: n.isRead
                                    ? AppStatusTone.neutral
                                    : AppStatusTone.info,
                              ),
                            ),
                          );
                        },
                      ),
              ),
            ],
          ),
        );
      },
    );
  }
}
