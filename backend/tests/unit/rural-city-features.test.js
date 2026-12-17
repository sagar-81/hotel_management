const { OrderStatus, UserRole } = require('../../src/core/constants/roles');
const {
  Hotel,
  KhataEntry,
  Order,
  OrderItem,
  Product,
  sequelize,
} = require('../../src/database/models');
const { OrderService } = require('../../src/modules/orders/services/order.service');
const { KotPrinterService } = require('../../src/modules/orders/services/kot-printer.service');
const { KhataService } = require('../../src/modules/khata/khata.service');
const { notificationService } = require('../../src/modules/notifications/services/notification.service');

const HOTEL_ID = 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa';
const ORDER_TARGET_ID = '11111111-1111-4111-8111-111111111111';
const ORDER_SOURCE_ID = '22222222-2222-4222-8222-222222222222';
const PROD_1_ID = '33333333-3333-4333-8333-333333333333';

describe('Rural & City Hotel Features (Quick Order, Dual-Language KOT, Khata, Merge, Cooking Notes)', () => {
  afterEach(() => {
    vi.restoreAllMocks();
  });

  it('builds ESC/POS thermal KOT with dual-language Marathi/Hindi names and item cooking notes', () => {
    const printer = new KotPrinterService();
    const buf = printer.buildEscPosBuffer({
      hotelName: 'Hotel Sahyadri',
      tableNumber: 'T-04',
      orderNumber: 'ORD-701',
      status: 'PENDING',
      isPaid: false,
      starters: [
        {
          productName: 'Paneer Tikka',
          productNameLocal: 'पनीर टिक्का',
          specialInstructions: 'Jain (No Onion-Garlic)',
          quantity: 1,
        },
      ],
      mainCourses: [
        {
          productName: 'Paneer Tikka',
          productNameLocal: 'पनीर टिक्का',
          specialInstructions: 'Extra Spicy',
          quantity: 1,
        },
      ],
    });
    const text = buf.toString('utf8');
    expect(text).toContain('Paneer Tikka (पनीर टिक्का)');
    expect(text).toContain('Note: Jain (No Onion-Garlic)');
    expect(text).toContain('Note: Extra Spicy');
  });

  it('records Khata/Udhar order debit and customer statement balance accurately', async () => {
    vi.spyOn(sequelize, 'transaction').mockImplementation(async (fn) => fn({}));
    vi.spyOn(Hotel, 'update').mockResolvedValue([1]);

    const orderRecord = {
      id: ORDER_TARGET_ID,
      hotelId: HOTEL_ID,
      orderNumber: 'ORD-801',
      status: OrderStatus.SERVED,
      customerName: 'Suresh Patil',
      customerPhone: '9876543210',
      totalAmount: '450.00',
      update: vi.fn().mockResolvedValue(true),
    };
    vi.spyOn(Order, 'findOne').mockResolvedValue(orderRecord);
    const createSpy = vi.spyOn(KhataEntry, 'create').mockResolvedValue({
      id: 'k-1',
      orderNumber: 'ORD-801',
      entryType: 'DEBIT',
      amount: '450.00',
    });

    const mockRepo = {
      findByIdAndHotel: vi.fn().mockResolvedValue({ ...orderRecord, status: OrderStatus.PAID, isCredit: true }),
    };
    const service = new OrderService(mockRepo);

    const res = await service.markOrderAsKhata(HOTEL_ID, 'user-1', ORDER_TARGET_ID, {});
    expect(orderRecord.update).toHaveBeenCalledWith(
      expect.objectContaining({
        status: OrderStatus.PAID,
        isCredit: true,
        paymentMethod: 'KHATA',
      }),
      expect.any(Object),
    );
    expect(createSpy).toHaveBeenCalledWith(
      expect.objectContaining({
        entryType: 'DEBIT',
        amount: '450.00',
        customerPhone: '9876543210',
      }),
      expect.any(Object),
    );
    expect(res.order.isCredit).toBe(true);
  });

  it('computes Khata customer balance across debits and credits', async () => {
    vi.spyOn(KhataEntry, 'findAll').mockResolvedValue([
      {
        id: '1',
        customerName: 'Ramesh',
        customerPhone: '9876543210',
        orderNumber: 'ORD-10',
        entryType: 'DEBIT',
        amount: '500.00',
        createdAt: new Date('2026-12-16T10:00:00Z'),
      },
      {
        id: '2',
        customerName: 'Ramesh',
        customerPhone: '9876543210',
        orderNumber: null,
        entryType: 'CREDIT',
        amount: '200.00',
        paymentMethod: 'CASH',
        createdAt: new Date('2026-12-17T08:00:00Z'),
      },
    ]);

    const khata = new KhataService();
    const ledger = await khata.listVendorKhata(HOTEL_ID);
    expect(ledger.summary.totalPendingAmount).toBe('300.00');
    expect(ledger.customers).toHaveLength(1);
    expect(ledger.customers[0].balance).toBe('300.00');
    expect(ledger.customers[0].entries).toHaveLength(2);
  });

  it('creates Quick Order without customer phone and stores cooking notes', async () => {
    vi.spyOn(sequelize, 'transaction').mockImplementation(async (fn) => fn({}));
    vi.spyOn(Hotel, 'findByPk').mockResolvedValue({
      id: HOTEL_ID,
      name: 'Hotel Gramin',
      currency: 'INR',
      gstEnabled: false,
      taxRate: 0,
      platformFeeEnabled: false,
    });
    vi.spyOn(Hotel, 'update').mockResolvedValue([1]);
    vi.spyOn(notificationService, 'notifyNewOrder').mockResolvedValue({});
    vi.spyOn(Product, 'findAll').mockResolvedValue([
      {
        id: PROD_1_ID,
        name: 'Misal Pav',
        nameLocal: 'मिसळ पाव',
        price: '80.00',
        mealCourse: 'MAIN_COURSE',
        variants: [],
        addons: [],
        stockQuantity: null,
        isAvailable: true,
      },
    ]);
    vi.spyOn(Order, 'create').mockResolvedValue({
      id: ORDER_TARGET_ID,
      orderNumber: 'ORD-QUICK-1',
      status: OrderStatus.PENDING,
      totalAmount: '160.00',
      createdAt: new Date(),
    });
    const bulkSpy = vi.spyOn(OrderItem, 'bulkCreate').mockResolvedValue([
      {
        productName: 'Misal Pav',
        productNameLocal: 'मिसळ पाव',
        specialInstructions: 'Less Spicy',
        quantity: 2,
        mealCourse: 'MAIN_COURSE',
      },
    ]);

    const service = new OrderService({
      findByIdAndHotel: vi.fn().mockResolvedValue({ id: ORDER_TARGET_ID, orderNumber: 'ORD-QUICK-1' }),
    });
    const created = await service.createQuickOrder(
      HOTEL_ID,
      {
        isTakeaway: true,
        items: [{ productId: PROD_1_ID, quantity: 2, cookingNote: 'Less Spicy' }],
      },
      UserRole.HOTEL_VENDOR,
      'vendor-1',
    );

    expect(bulkSpy).toHaveBeenCalledWith(
      expect.arrayContaining([
        expect.objectContaining({
          productNameLocal: 'मिसळ पाव',
          specialInstructions: 'Less Spicy',
        }),
      ]),
      expect.any(Object),
    );
    expect(created.orderNumber).toBe('ORD-QUICK-1');
  });

  it('merges source table order into target bill cleanly', async () => {
    vi.spyOn(sequelize, 'transaction').mockImplementation(async (fn) => fn({}));
    const target = {
      id: ORDER_TARGET_ID,
      hotelId: HOTEL_ID,
      orderNumber: 'ORD-T1',
      status: OrderStatus.SERVED,
      tipAmount: '10.00',
      notes: null,
      hotel: { id: HOTEL_ID, gstEnabled: false, taxRate: 0, platformFeeEnabled: false },
      table: { tableNumber: 'T-01' },
      update: vi.fn().mockResolvedValue(true),
    };
    const source = {
      id: ORDER_SOURCE_ID,
      hotelId: HOTEL_ID,
      orderNumber: 'ORD-T2',
      status: OrderStatus.SERVED,
      tipAmount: '20.00',
      table: { tableNumber: 'T-02' },
      update: vi.fn().mockResolvedValue(true),
    };
    vi.spyOn(Order, 'findOne')
      .mockResolvedValueOnce(target)
      .mockResolvedValueOnce(source);
    const moveSpy = vi.spyOn(OrderItem, 'update').mockResolvedValue([2]);
    vi.spyOn(OrderItem, 'findAll').mockResolvedValue([
      { lineTotal: '200.00' },
      { lineTotal: '150.00' },
    ]);

    const service = new OrderService({
      findByIdAndHotel: vi
        .fn()
        .mockResolvedValueOnce({ ...target, totalAmount: '380.00' })
        .mockResolvedValueOnce({ ...source, status: OrderStatus.CANCELLED }),
    });
    const merged = await service.mergeOrders(HOTEL_ID, ORDER_TARGET_ID, ORDER_SOURCE_ID);

    expect(moveSpy).toHaveBeenCalledWith(
      { orderId: ORDER_TARGET_ID },
      expect.objectContaining({ where: { orderId: ORDER_SOURCE_ID } }),
    );
    expect(source.update).toHaveBeenCalledWith(
      expect.objectContaining({ status: OrderStatus.CANCELLED, totalAmount: '0.00' }),
      expect.any(Object),
    );
    expect(merged.totalAmount).toBe('380.00');
  });
});
