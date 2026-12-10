const {
  NotificationType,
  UserRole,
} = require('../../../core/constants/roles');
const { NotFoundError } = require('../../../core/errors/AppError');
const { buildPaginationMeta } = require('../../../core/utils/response');
const { getSocketIO } = require('../../../realtime/socket');
const { notificationRepository } = require('../repositories/notification.repository');

class NotificationService {
  constructor(repo = notificationRepository) {
    this.repo = repo;
  }

  async notifyNewOrder({
    hotelId,
    orderId,
    orderNumber,
    tableNumber,
    totalAmount,
    itemCount,
    courseLabel,
    itemsSummary,
    voiceAnnouncement,
    transaction,
  }) {
    const tableLabel = tableNumber ? `Table ${tableNumber}` : 'Takeaway / Counter';
    const courseText = courseLabel ? `${courseLabel} Order` : 'New Order';
    const notification = await this.repo.create(
      {
        hotelId,
        recipientRole: UserRole.HOTEL_VENDOR,
        type: NotificationType.NEW_ORDER,
        title: `${courseText} ${orderNumber} (${tableLabel})`,
        body:
          voiceAnnouncement ||
          `${itemCount} item(s) • Total ${totalAmount} • Ready for kitchen acceptance`,
        metadata: {
          orderId,
          orderNumber,
          tableNumber: tableNumber ?? null,
          totalAmount,
          itemCount,
          courseLabel: courseLabel ?? 'Lunch',
          itemsSummary: itemsSummary ?? '',
          voiceAnnouncement: voiceAnnouncement ?? '',
          soundType: 'kitchen_bell',
        },
        playSound: true,
      },
      transaction,
    );

    this.emitToHotel(hotelId, notification);
    return notification;
  }

  async notifyPaymentReceived({
    hotelId,
    orderId,
    orderNumber,
    tableNumber,
    amount,
    currency,
    paymentMethod,
    transaction,
  }) {
    const tableLabel = tableNumber ? `Table ${tableNumber}` : 'Order';
    const notification = await this.repo.create(
      {
        hotelId,
        recipientRole: UserRole.HOTEL_VENDOR,
        type: NotificationType.PAYMENT_RECEIVED,
        title: `Payment Received — ${amount} ${currency}`,
        body: `${tableLabel} (${orderNumber || orderId}) paid via ${paymentMethod}`,
        metadata: {
          orderId,
          orderNumber: orderNumber ?? null,
          tableNumber: tableNumber ?? null,
          amount,
          currency,
          paymentMethod,
          soundType: 'payment_chime',
        },
        playSound: true,
      },
      transaction,
    );

    this.emitToHotel(hotelId, notification);
    return notification;
  }

  emitToHotel(hotelId, notification) {
    const io = getSocketIO();
    if (!io) return;

    const payload = {
      id: notification.id,
      hotelId,
      type: notification.type,
      title: notification.title,
      body: notification.body,
      metadata: notification.metadata,
      playSound: notification.playSound,
      createdAt: notification.createdAt,
    };

    io.to(`hotel:${hotelId}`).emit('notification:new', payload);
    if (notification.type === NotificationType.NEW_ORDER) {
      io.to(`hotel:${hotelId}`).emit('kitchen:new_order', payload);
    }
  }

  async listVendorNotifications(hotelId, query) {
    const [{ rows, count }, unreadCount] = await Promise.all([
      this.repo.findAllByHotel(hotelId, {
        page: query.page,
        limit: query.limit,
        isRead: query.isRead,
      }),
      this.repo.countUnreadByHotel(hotelId),
    ]);

    return {
      items: rows,
      meta: {
        ...buildPaginationMeta(query.page, query.limit, count),
        unreadCount,
      },
    };
  }

  async markAsRead(hotelId, notificationId) {
    const notification = await this.repo.findByIdAndHotel(
      notificationId,
      hotelId,
    );
    if (!notification) {
      throw new NotFoundError('Notification not found');
    }

    return notification.update({ isRead: true, readAt: new Date() });
  }

  async markAllAsRead(hotelId) {
    const markedCount = await this.repo.markAllReadByHotel(hotelId);
    return { markedCount };
  }
}

const notificationService = new NotificationService();

module.exports = {
  NotificationService,
  notificationService,
};
