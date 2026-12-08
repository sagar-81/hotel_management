const request = require('supertest');
const { createApp } = require('../../src/app');
const { OrderStatus, UserRole } = require('../../src/core/constants/roles');
const { BadRequestError, ForbiddenError, NotFoundError } = require('../../src/core/errors/AppError');
const { Hotel, sequelize } = require('../../src/database/models');
const { notificationService } = require('../../src/modules/notifications/services/notification.service');
const {
  CustomerService,
} = require('../../src/modules/customers/services/customer.service');

const HOTEL_ID = 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa';
const TABLE_ID = 'bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb';
const PRODUCT_ID = 'cccccccc-cccc-4ccc-8ccc-cccccccccccc';
const ORDER_ID = 'dddddddd-dddd-4ddd-8ddd-dddddddddddd';

describe('Public QR Menu & Customer Orders', () => {
  const app = createApp();

  it('retrieves public menu by valid QR token and rejects invalid token', async () => {
    const mockRepo = {
      findActiveQrByToken: vi
        .fn()
        .mockResolvedValueOnce({
          hotel: { id: HOTEL_ID, name: 'Grand Hotel', slug: 'grand', currency: 'USD', taxRate: '10.00' },
          table: { id: TABLE_ID, tableNumber: 'T-01', capacity: 4 },
        })
        .mockResolvedValueOnce(null),
      findPublicMenuByHotel: vi.fn().mockResolvedValue({
        categories: [{ id: 'cat-1', name: 'Mains' }],
        products: [{ id: PRODUCT_ID, name: 'Pasta', price: '12.00' }],
      }),
    };

    const service = new CustomerService(mockRepo);
    const result = await service.getPublicMenuByQrToken('valid-qr-token-123456');

    expect(result.hotel.name).toBe('Grand Hotel');
    expect(result.table.tableNumber).toBe('T-01');
    expect(result.products).toHaveLength(1);

    await expect(
      service.getPublicMenuByQrToken('invalid-qr-token-1234'),
    ).rejects.toThrow(NotFoundError);
  });

  it('computes order subtotal, variants, addons, and tax strictly on the server', async () => {
    vi.spyOn(sequelize, 'transaction').mockImplementation(async (fn) => fn({}));
    vi.spyOn(Hotel, 'update').mockResolvedValue([1]);
    const notifSpy = vi
      .spyOn(notificationService, 'notifyNewOrder')
      .mockResolvedValue({});

    const mockRepo = {
      findActiveQrByToken: vi.fn().mockResolvedValue({
        hotel: { id: HOTEL_ID, name: 'Grand Hotel', taxRate: '10.00' },
        table: { id: TABLE_ID },
      }),
      findProductsForOrder: vi.fn().mockResolvedValue([
        {
          id: PRODUCT_ID,
          name: 'Artisan Pizza',
          price: '10.00',
          variants: [{ name: 'Large', priceDelta: '5.00' }],
          addons: [{ name: 'Extra Cheese', price: '2.00' }],
        },
      ]),
      createOrderWithItems: vi.fn().mockImplementation(async (orderData, itemsData) => ({
        order: { id: ORDER_ID, ...orderData, createdAt: new Date() },
        items: itemsData,
      })),
    };

    const service = new CustomerService(mockRepo);
    const placed = await service.placeOrder(
      {
        qrToken: 'valid-qr-token-123456',
        customerName: 'Rahul Sharma',
        customerPhone: '+91 98765-43210',
        items: [
          {
            productId: PRODUCT_ID,
            quantity: 2,
            variantName: 'Large',
            addonNames: ['Extra Cheese'],
          },
        ],
      },
      null,
    );

    // Unit: 10 + 5 + 2 = 17.00; qty 2 => subtotal 34.00; 10% tax => 3.40; total => 37.40
    expect(placed.order.status).toBe(OrderStatus.PENDING);
    expect(placed.order.customerName).toBe('Rahul Sharma');
    expect(placed.order.customerPhone).toBe('+919876543210');
    expect(placed.order.subtotalAmount).toBe('34.00');
    expect(placed.order.taxAmount).toBe('3.40');
    expect(placed.order.totalAmount).toBe('37.40');
    expect(placed.items[0].unitPrice).toBe('17.00');
    expect(notifSpy).toHaveBeenCalledTimes(1);
  });

  it('requires customerName and customerPhone for web guest checkout', async () => {
    const service = new CustomerService({});
    await expect(
      service.placeOrder(
        {
          qrToken: 'valid-qr-token-123456',
          items: [{ productId: PRODUCT_ID, quantity: 1 }],
        },
        null,
      ),
    ).rejects.toThrow(BadRequestError);
  });

  it('prevents tracking guest orders without matching orderNumber or accessing another customer order', async () => {
    const mockRepo = {
      findOrderById: vi.fn().mockResolvedValue({
        id: ORDER_ID,
        hotelId: HOTEL_ID,
        customerId: 'cust-1',
        orderNumber: 'ORD-261208-ABC123',
      }),
    };

    const service = new CustomerService(mockRepo);

    await expect(
      service.trackOrder(ORDER_ID, null, 'WRONG-ORDER-NUM'),
    ).rejects.toThrow(ForbiddenError);

    await expect(
      service.trackOrder(ORDER_ID, { id: 'cust-2', role: UserRole.CUSTOMER }, null),
    ).rejects.toThrow(ForbiddenError);

    const allowed = await service.trackOrder(
      ORDER_ID,
      { id: 'cust-1', role: UserRole.CUSTOMER },
      null,
    );
    expect(allowed.id).toBe(ORDER_ID);
  });

  it('validates customer order payload at HTTP layer with 422', async () => {
    const res = await request(app)
      .post('/api/v1/customer/orders')
      .send({ items: [{ productId: PRODUCT_ID, quantity: 1 }] });

    expect(res.status).toBe(422);
    expect(res.body.success).toBe(false);
  });
});
