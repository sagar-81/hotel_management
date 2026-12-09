const request = require('supertest');
const { createApp } = require('../../src/app');
const { OrderStatus, UserRole } = require('../../src/core/constants/roles');
const { BadRequestError, NotFoundError } = require('../../src/core/errors/AppError');
const { signAccessToken } = require('../../src/core/utils/jwt');
const { Hotel, sequelize } = require('../../src/database/models');
const { ProductService } = require('../../src/modules/menu/services/product.service');
const { OrderService } = require('../../src/modules/orders/services/order.service');
const { TableService } = require('../../src/modules/tables/services/table.service');

const HOTEL_A_ID = 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa';
const ORDER_1_ID = '11111111-1111-4111-8111-111111111111';

const vendorAToken = signAccessToken({
  sub: '22222222-2222-4222-8222-222222222222',
  email: 'vendor.a@hotelflow.local',
  role: UserRole.HOTEL_VENDOR,
  hotelId: HOTEL_A_ID,
});

describe('Vendor Operations (Menu, Tables/QR, Orders)', () => {
  const app = createApp();

  it('prevents creating a product under a category from another hotel', async () => {
    const mockProductRepo = { create: vi.fn() };
    const mockCategoryRepo = {
      findByIdAndHotel: vi.fn().mockResolvedValue(null),
    };

    const service = new ProductService(mockProductRepo, mockCategoryRepo);

    await expect(
      service.createProduct(HOTEL_A_ID, {
        categoryId: 'bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb',
        name: 'Truffle Pasta',
        price: '18.50',
      }),
    ).rejects.toThrow(BadRequestError);
    expect(mockProductRepo.create).not.toHaveBeenCalled();
  });

  it('generates opaque publicToken QR code and deactivates previous ones', async () => {
    vi.spyOn(sequelize, 'transaction').mockImplementation(async (fn) => fn({}));

    const mockTableRepo = {
      findByIdAndHotel: vi.fn().mockResolvedValue({ id: 'table-1', hotelId: HOTEL_A_ID }),
      deactivateTableQrCodes: vi.fn().mockResolvedValue(undefined),
      createQrCode: vi.fn().mockImplementation(async (data) => ({ id: 'qr-1', ...data })),
    };

    const service = new TableService(mockTableRepo);
    const qr = await service.generateQrCode(HOTEL_A_ID, 'table-1');

    expect(qr.publicToken).toHaveLength(32);
    expect(qr.publicToken).not.toBe('table-1');
    expect(qr.isActive).toBe(true);
    expect(mockTableRepo.deactivateTableQrCodes).toHaveBeenCalledWith(
      'table-1',
      expect.anything(),
    );
  });

  it('validates order status transitions and blocks invalid jumps', async () => {
    vi.spyOn(sequelize, 'transaction').mockImplementation(async (fn) => fn({}));
    vi.spyOn(Hotel, 'update').mockResolvedValue([1]);

    const pendingOrder = {
      id: ORDER_1_ID,
      hotelId: HOTEL_A_ID,
      orderNumber: 'ORD-001',
      status: OrderStatus.PENDING,
    };

    const mockOrderRepo = {
      findByIdAndHotel: vi.fn().mockResolvedValue(pendingOrder),
      updateStatus: vi.fn().mockImplementation(async (order, data) => ({
        ...order,
        ...data,
        updatedAt: new Date(),
      })),
    };

    const service = new OrderService(mockOrderRepo);

    // Valid transition: PENDING -> ACCEPTED
    const accepted = await service.updateVendorOrderStatus(
      HOTEL_A_ID,
      ORDER_1_ID,
      { status: OrderStatus.ACCEPTED },
    );
    expect(accepted.status).toBe(OrderStatus.ACCEPTED);

    // Invalid transition: PENDING -> READY (skipping ACCEPTED & PREPARING)
    await expect(
      service.updateVendorOrderStatus(HOTEL_A_ID, ORDER_1_ID, {
        status: OrderStatus.READY,
      }),
    ).rejects.toThrow(BadRequestError);
  });

  it('blocks vendor from accessing an order belonging to another hotel', async () => {
    const mockOrderRepo = {
      findByIdAndHotel: vi.fn().mockResolvedValue(null),
    };
    const service = new OrderService(mockOrderRepo);

    await expect(
      service.getVendorOrder(HOTEL_A_ID, ORDER_1_ID),
    ).rejects.toThrow(NotFoundError);
  });

  it('rejects REJECTED order status without rejectionReason via HTTP 422', async () => {
    const res = await request(app)
      .patch(`/api/v1/vendor/orders/${ORDER_1_ID}/status`)
      .set('Authorization', `Bearer ${vendorAToken}`)
      .send({ status: OrderStatus.REJECTED });

    expect(res.status).toBe(422);
    expect(res.body.success).toBe(false);
    expect(res.body.message).toBe('Validation failed');
  });

  it('bulk-creates non-conflicting tables and returns latest QR SVG', async () => {
    vi.spyOn(sequelize, 'transaction').mockImplementation(async (fn) => fn({}));

    const mockTableRepo = {
      findAllByHotel: vi.fn().mockResolvedValue([
        { id: 't1', tableNumber: 'T-01', capacity: 4, isActive: true },
      ]),
      bulkCreateTables: vi.fn().mockImplementation(async (rows) => rows),
      findByIdAndHotel: vi.fn().mockResolvedValue({
        id: 't1',
        hotelId: HOTEL_A_ID,
        tableNumber: 'T-01',
      }),
      findLatestQrByTable: vi.fn().mockResolvedValue({
        id: 'qr-latest',
        hotelId: HOTEL_A_ID,
        tableId: 't1',
        publicToken: 'abcdef1234567890abcdef1234567890',
        isActive: true,
        createdAt: new Date(),
      }),
    };

    const service = new TableService(mockTableRepo);
    const created = await service.bulkAddTables(HOTEL_A_ID, {
      prefix: 'T-',
      startNumber: 1,
      count: 2,
      capacity: 6,
    });

    expect(created).toHaveLength(2);
    expect(created[0].tableNumber).toBe('T-02');
    expect(created[1].tableNumber).toBe('T-03');

    const svgResult = await service.getDownloadableQrSvg(HOTEL_A_ID, 't1');
    expect(svgResult.filename).toBe('table-T-01-qr.svg');
    expect(svgResult.svg).toContain('Table T-01');
    expect(svgResult.svg).toContain('/qr/abcdef1234567890abcdef1234567890');
  });

  it('computes table-wise analytics ranking top table by orders and earnings', async () => {
    const now = new Date();
    const mockTableRepo = {
      findAllByHotel: vi.fn().mockResolvedValue([
        { id: 't1', tableNumber: 'T-01', capacity: 4, isActive: true },
        { id: 't2', tableNumber: 'T-02', capacity: 4, isActive: true },
      ]),
      findOrdersForAnalytics: vi.fn().mockResolvedValue([
        { id: 'o1', tableId: 't2', status: OrderStatus.PAID, totalAmount: '50.00', createdAt: now },
        { id: 'o2', tableId: 't2', status: OrderStatus.PAID, totalAmount: '30.00', createdAt: now },
        { id: 'o3', tableId: 't2', status: OrderStatus.CANCELLED, totalAmount: '20.00', createdAt: now },
        { id: 'o4', tableId: 't1', status: OrderStatus.PAID, totalAmount: '25.00', createdAt: now },
      ]),
    };

    const service = new TableService(mockTableRepo);
    const analytics = await service.getTableWiseAnalytics(HOTEL_A_ID, {
      range: 'today',
    });

    expect(analytics.topTable.tableNumber).toBe('T-02');
    expect(analytics.topTable.totalOrders).toBe(3);
    expect(analytics.topTable.paidOrders).toBe(2);
    expect(analytics.topTable.cancelledOrders).toBe(1);
    expect(analytics.topTable.totalEarnings).toBe('80.00');
    expect(analytics.topTable.todayEarnings).toBe('80.00');
  });

  it('lists platform-wide orders for Super Admin with optional hotelId and dateFilter', async () => {
    const mockOrderRepo = {
      findAllAdmin: vi.fn().mockResolvedValue({
        rows: [{ id: 'ord-1', hotelId: HOTEL_A_ID, status: OrderStatus.PAID }],
        count: 1,
      }),
    };

    const service = new OrderService(mockOrderRepo);
    const result = await service.listAdminOrders({
      page: 1,
      limit: 20,
      hotelId: HOTEL_A_ID,
      dateFilter: 'today',
    });

    expect(mockOrderRepo.findAllAdmin).toHaveBeenCalledWith({
      page: 1,
      limit: 20,
      hotelId: HOTEL_A_ID,
      status: undefined,
      tableId: undefined,
      dateFilter: 'today',
      search: undefined,
    });
    expect(result.items).toHaveLength(1);
    expect(result.meta.totalItems).toBe(1);
  });
});
