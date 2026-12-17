const { OrderStatus, UserRole } = require('../../src/core/constants/roles');
const { BadRequestError, ForbiddenError } = require('../../src/core/errors/AppError');
const { Waiter } = require('../../src/database/models');
const { OrderService } = require('../../src/modules/orders/services/order.service');

const HOTEL_ID = 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa';
const WAITER_USER_ID = '33333333-3333-4333-8333-333333333333';
const WAITER_ID = '44444444-4444-4444-8444-444444444444';
const OTHER_WAITER_USER_ID = '55555555-5555-4555-8555-555555555555';
const ORDER_ID = '11111111-1111-4111-8111-111111111111';

describe('Waiter Portal Rules (Assigned-Only View, No Amounts, Offline Guard)', () => {
  afterEach(() => {
    vi.restoreAllMocks();
  });

  it('scopes listVendorOrders to only the logged-in waiter and strips monetary amounts', async () => {
    vi.spyOn(Waiter, 'findOne').mockResolvedValue({
      id: WAITER_ID,
      hotelId: HOTEL_ID,
      userId: WAITER_USER_ID,
    });

    const mockRepo = {
      findAllByHotel: vi.fn().mockResolvedValue({
        rows: [
          {
            id: ORDER_ID,
            orderNumber: 'ORD-501',
            status: OrderStatus.READY,
            waiterId: WAITER_ID,
            subtotalAmount: '300.00',
            taxAmount: '15.00',
            totalAmount: '315.00',
            items: [
              { id: 'i1', productName: 'Paneer Tikka', quantity: 2, unitPrice: '150.00', lineTotal: '300.00' },
            ],
          },
        ],
        count: 1,
      }),
    };

    const service = new OrderService(mockRepo);
    const result = await service.listVendorOrders(
      HOTEL_ID,
      { page: 1, limit: 20 },
      UserRole.WAITER,
      WAITER_USER_ID,
    );

    expect(mockRepo.findAllByHotel).toHaveBeenCalledWith(
      HOTEL_ID,
      expect.objectContaining({ waiterId: WAITER_ID }),
    );
    expect(result.items).toHaveLength(1);
    expect(result.items[0].totalAmount).toBeUndefined();
    expect(result.items[0].subtotalAmount).toBeUndefined();
    expect(result.items[0].items[0].unitPrice).toBeUndefined();
    expect(result.items[0].items[0].lineTotal).toBeUndefined();
    expect(result.items[0].items[0].productName).toBe('Paneer Tikka');
  });

  it('blocks a waiter from viewing another waiter order in getVendorOrder', async () => {
    const mockRepo = {
      findByIdAndHotel: vi.fn().mockResolvedValue({
        id: ORDER_ID,
        hotelId: HOTEL_ID,
        waiter: { id: 'other-waiter', userId: OTHER_WAITER_USER_ID },
      }),
    };

    const service = new OrderService(mockRepo);
    await expect(
      service.getVendorOrder(HOTEL_ID, ORDER_ID, UserRole.WAITER, WAITER_USER_ID),
    ).rejects.toThrow(ForbiddenError);
  });

  it('rejects assigning an OFFLINE waiter to an order', async () => {
    const mockRepo = {
      findByIdAndHotel: vi.fn().mockResolvedValue({
        id: ORDER_ID,
        hotelId: HOTEL_ID,
        status: OrderStatus.PENDING,
        update: vi.fn(),
      }),
    };

    vi.spyOn(Waiter, 'findOne').mockResolvedValue({
      id: WAITER_ID,
      hotelId: HOTEL_ID,
      name: 'Ramesh',
      isActive: true,
      isOnline: false,
    });

    const service = new OrderService(mockRepo);
    await expect(
      service.assignWaiterToOrder(HOTEL_ID, ORDER_ID, WAITER_ID),
    ).rejects.toThrow(BadRequestError);
  });
});
