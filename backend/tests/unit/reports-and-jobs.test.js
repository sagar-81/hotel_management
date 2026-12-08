const {
  PaymentMethod,
  PaymentStatus,
  SubscriptionHistoryAction,
  SubscriptionStatus,
  TransactionType,
} = require('../../src/core/constants/roles');
const {
  sequelize,
  Subscription,
  SubscriptionHistory,
} = require('../../src/database/models');
const {
  processExpiredSubscriptions,
} = require('../../src/jobs/subscriptionExpiry.job');
const {
  escapeCsvCell,
  ReportService,
} = require('../../src/modules/reports/services/report.service');

describe('ReportsService & SubscriptionExpiryJob Unit Tests', () => {
  it('separates platform subscription revenue from hotel order collections', async () => {
    const mockRepo = {
      getAdminRevenueMetrics: vi.fn().mockResolvedValue({
        platformSubscriptionRevenue: '199.00',
        hotelOrderCollections: '450.50',
        refundedAmount: '20.00',
        paymentStatusBreakdown: [
          { status: PaymentStatus.SUCCESS, count: 10, totalAmount: '649.50' },
        ],
        hotelOrderVolume: [],
      }),
    };

    const service = new ReportService(mockRepo);
    const report = await service.getAdminRevenueReport({ range: 'last_30_days' });

    expect(report.platformSubscriptionRevenue).toBe('199.00');
    expect(report.hotelOrderCollections).toBe('450.50');
    expect(report.period.range).toBe('last_30_days');
  });

  it('generates tenant-scoped vendor sales report', async () => {
    const mockRepo = {
      getVendorSalesMetrics: vi.fn().mockResolvedValue({
        totalOrders: 15,
        paidOrders: 12,
        cancelledOrders: 1,
        grossSales: '320.00',
        paymentMethodBreakdown: [
          { paymentMethod: PaymentMethod.CASH, count: 5, totalAmount: '120.00' },
          { paymentMethod: PaymentMethod.ONLINE_RAZORPAY, count: 7, totalAmount: '200.00' },
        ],
        bestSellingProducts: [
          { productId: 'p1', productName: 'Pasta', totalQuantity: 18, totalRevenue: '216.00' },
        ],
      }),
    };

    const service = new ReportService(mockRepo);
    const report = await service.getVendorSalesReport('hotel-1', { range: 'this_month' });

    expect(report.hotelId).toBe('hotel-1');
    expect(report.grossSales).toBe('320.00');
    expect(report.bestSellingProducts[0].productName).toBe('Pasta');
  });

  it('escapes CSV cells and prevents formula injection', () => {
    expect(escapeCsvCell('=CMD()')).toBe("'=CMD()");
    expect(escapeCsvCell('Hotel, Inc.')).toBe('"Hotel, Inc."');
  });

  it('exports transactions as CSV', async () => {
    const mockRepo = {
      findTransactionsForExport: vi.fn().mockResolvedValue([
        {
          id: 'tx-1',
          hotel: { hotelCode: 'HF-01', name: 'Grand Hotel' },
          transactionType: TransactionType.ORDER_PAYMENT,
          gateway: 'RAZORPAY',
          paymentMethod: PaymentMethod.ONLINE_RAZORPAY,
          amount: '110.00',
          taxAmount: '10.00',
          currency: 'INR',
          status: PaymentStatus.SUCCESS,
          createdAt: new Date('2026-12-08T10:00:00Z'),
        },
      ]),
    };

    const service = new ReportService(mockRepo);
    const csv = await service.exportTransactionsCsv({ range: 'today' }, null);

    expect(csv).toContain('Transaction ID,Hotel Code,Hotel Name');
    expect(csv).toContain('tx-1,HF-01,Grand Hotel,ORDER_PAYMENT,RAZORPAY');
  });

  it('expires overdue non-permanent subscriptions past grace period and records history', async () => {
    vi.spyOn(sequelize, 'transaction').mockImplementation(async (fn) => fn({}));

    const mockSub = {
      id: 'sub-expired-1',
      hotelId: 'hotel-1',
      planId: 'plan-pro',
      expiresAt: new Date('2026-12-01T00:00:00Z'),
      update: vi.fn().mockResolvedValue({}),
    };

    vi.spyOn(Subscription, 'findAll').mockResolvedValue([mockSub]);
    const historySpy = vi
      .spyOn(SubscriptionHistory, 'create')
      .mockResolvedValue({ id: 'hist-exp-1' });

    const result = await processExpiredSubscriptions(3);

    expect(result.expiredCount).toBe(1);
    expect(mockSub.update).toHaveBeenCalledWith(
      { status: SubscriptionStatus.EXPIRED },
      expect.anything(),
    );
    expect(historySpy).toHaveBeenCalledWith(
      expect.objectContaining({
        subscriptionId: 'sub-expired-1',
        action: SubscriptionHistoryAction.EXPIRED,
      }),
      expect.anything(),
    );
  });
});
