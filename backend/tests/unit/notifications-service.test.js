const { NotificationType } = require('../../src/core/constants/roles');
const { NotFoundError } = require('../../src/core/errors/AppError');
const {
  NotificationService,
} = require('../../src/modules/notifications/services/notification.service');

describe('NotificationService Unit Tests', () => {
  it('creates NEW_ORDER kitchen notification with Table No. and playSound=true', async () => {
    const mockRepo = {
      create: vi.fn().mockImplementation(async (data) => ({
        id: 'notif-1',
        ...data,
        createdAt: new Date(),
      })),
    };

    const service = new NotificationService(mockRepo);
    const notif = await service.notifyNewOrder({
      hotelId: 'hotel-1',
      orderId: 'order-1',
      orderNumber: 'ORD-261208-001',
      tableNumber: '07',
      totalAmount: '45.00',
      itemCount: 3,
    });

    expect(notif.type).toBe(NotificationType.NEW_ORDER);
    expect(notif.title).toContain('Table 07');
    expect(notif.metadata.tableNumber).toBe('07');
    expect(notif.metadata.soundType).toBe('kitchen_bell');
    expect(notif.playSound).toBe(true);
  });

  it('creates PAYMENT_RECEIVED vendor notification with amount and paymentMethod', async () => {
    const mockRepo = {
      create: vi.fn().mockImplementation(async (data) => ({
        id: 'notif-2',
        ...data,
        createdAt: new Date(),
      })),
    };

    const service = new NotificationService(mockRepo);
    const notif = await service.notifyPaymentReceived({
      hotelId: 'hotel-1',
      orderId: 'order-1',
      orderNumber: 'ORD-261208-001',
      tableNumber: '07',
      amount: '45.00',
      currency: 'INR',
      paymentMethod: 'ONLINE_RAZORPAY',
    });

    expect(notif.type).toBe(NotificationType.PAYMENT_RECEIVED);
    expect(notif.title).toContain('45.00 INR');
    expect(notif.body).toContain('ONLINE_RAZORPAY');
    expect(notif.playSound).toBe(true);
  });

  it('enforces tenant isolation when marking a notification as read', async () => {
    const mockRepo = {
      findByIdAndHotel: vi.fn().mockResolvedValue(null),
    };

    const service = new NotificationService(mockRepo);
    await expect(
      service.markAsRead('hotel-other', 'notif-1'),
    ).rejects.toThrow(NotFoundError);
  });
});
