const { col, fn, Op } = require('sequelize');
const {
  OrderStatus,
  PaymentStatus,
  TransactionType,
} = require('../../../core/constants/roles');
const {
  DiningTable,
  Hotel,
  Order,
  OrderItem,
  PaymentTransaction,
  Waiter,
} = require('../../../database/models');

class ReportRepository {
  async getAdminRevenueMetrics(from, to) {
    const periodWhere = { createdAt: { [Op.between]: [from, to] } };

    const [
      subscriptionRevenueRaw,
      hotelOrderCollectionsRaw,
      refundedRaw,
      statusBreakdownRaw,
      hotelOrderVolumeRaw,
    ] = await Promise.all([
      PaymentTransaction.sum('amount', {
        where: {
          ...periodWhere,
          transactionType: TransactionType.SUBSCRIPTION_PAYMENT,
          status: PaymentStatus.SUCCESS,
        },
      }),
      PaymentTransaction.sum('amount', {
        where: {
          ...periodWhere,
          transactionType: TransactionType.ORDER_PAYMENT,
          status: PaymentStatus.SUCCESS,
        },
      }),
      PaymentTransaction.sum('amount', {
        where: {
          ...periodWhere,
          status: {
            [Op.in]: [PaymentStatus.REFUNDED, PaymentStatus.PARTIALLY_REFUNDED],
          },
        },
      }),
      PaymentTransaction.findAll({
        attributes: [
          'status',
          [fn('COUNT', col('id')), 'count'],
          [fn('SUM', col('amount')), 'totalAmount'],
        ],
        where: periodWhere,
        group: ['status'],
        raw: true,
      }),
      Order.findAll({
        attributes: [
          'hotelId',
          [fn('COUNT', col('Order.id')), 'orderCount'],
          [fn('SUM', col('Order.total_amount')), 'totalOrderValue'],
        ],
        where: {
          ...periodWhere,
          status: OrderStatus.PAID,
        },
        include: [
          {
            model: Hotel,
            as: 'hotel',
            attributes: ['name', 'hotelCode'],
          },
        ],
        group: ['hotelId', 'hotel.id'],
        order: [[fn('COUNT', col('Order.id')), 'DESC']],
        limit: 10,
        raw: true,
        nest: true,
      }),
    ]);

    return {
      platformSubscriptionRevenue: Number(subscriptionRevenueRaw || 0).toFixed(2),
      hotelOrderCollections: Number(hotelOrderCollectionsRaw || 0).toFixed(2),
      refundedAmount: Number(refundedRaw || 0).toFixed(2),
      paymentStatusBreakdown: statusBreakdownRaw.map((row) => ({
        status: row.status,
        count: Number(row.count),
        totalAmount: Number(row.totalAmount || 0).toFixed(2),
      })),
      hotelOrderVolume: hotelOrderVolumeRaw.map((row) => ({
        hotelId: row.hotelId,
        hotelName: row.hotel?.name ?? 'Unknown',
        hotelCode: row.hotel?.hotelCode ?? '',
        orderCount: Number(row.orderCount),
        totalOrderValue: Number(row.totalOrderValue || 0).toFixed(2),
      })),
    };
  }

  async getVendorSalesMetrics(hotelId, from, to) {
    const orderWhere = { hotelId, createdAt: { [Op.between]: [from, to] } };
    const txWhere = {
      hotelId,
      transactionType: TransactionType.ORDER_PAYMENT,
      status: PaymentStatus.SUCCESS,
      createdAt: { [Op.between]: [from, to] },
    };

    const [
      totalOrders,
      paidOrders,
      cancelledOrders,
      grossSalesRaw,
      methodBreakdownRaw,
      bestSellingRaw,
      periodOrders,
    ] = await Promise.all([
      Order.count({ where: orderWhere }),
      Order.count({ where: { ...orderWhere, status: OrderStatus.PAID } }),
      Order.count({
        where: {
          ...orderWhere,
          status: { [Op.in]: [OrderStatus.CANCELLED, OrderStatus.REJECTED] },
        },
      }),
      Order.sum('totalAmount', {
        where: { ...orderWhere, status: OrderStatus.PAID },
      }),
      PaymentTransaction.findAll({
        attributes: [
          'paymentMethod',
          [fn('COUNT', col('id')), 'count'],
          [fn('SUM', col('amount')), 'totalAmount'],
        ],
        where: txWhere,
        group: ['paymentMethod'],
        raw: true,
      }),
      OrderItem.findAll({
        attributes: [
          'productId',
          'productName',
          [fn('SUM', col('OrderItem.quantity')), 'totalQuantity'],
          [fn('SUM', col('OrderItem.line_total')), 'totalRevenue'],
        ],
        where: { hotelId },
        include: [
          {
            model: Order,
            as: 'order',
            attributes: [],
            where: {
              ...orderWhere,
              status: OrderStatus.PAID,
            },
          },
        ],
        group: ['productId', 'productName'],
        order: [[fn('SUM', col('OrderItem.quantity')), 'DESC']],
        limit: 10,
        raw: true,
      }),
      Order.findAll({
        where: orderWhere,
        attributes: [
          'id',
          'status',
          'totalAmount',
          'taxAmount',
          'tipAmount',
          'discountAmount',
          'waiterId',
          'createdAt',
        ],
        include: [
          { model: Waiter, as: 'waiter', attributes: ['id', 'name'] },
        ],
        order: [['createdAt', 'ASC']],
      }),
    ]);

    let taxCents = 0;
    let tipCents = 0;
    let discountCents = 0;
    const hourMap = new Map();
    const dayMap = new Map();
    const waiterMap = new Map();

    for (const o of periodOrders) {
      const isPaid = o.status === OrderStatus.PAID;
      const amtCents = Math.round(Number(o.totalAmount || 0) * 100);
      if (isPaid) {
        taxCents += Math.round(Number(o.taxAmount || 0) * 100);
        tipCents += Math.round(Number(o.tipAmount || 0) * 100);
        discountCents += Math.round(Number(o.discountAmount || 0) * 100);
      }

      const d = new Date(o.createdAt);
      const hour = d.getHours();
      const hourEntry = hourMap.get(hour) || { hour, orders: 0, paidRevenueCents: 0 };
      hourEntry.orders += 1;
      if (isPaid) hourEntry.paidRevenueCents += amtCents;
      hourMap.set(hour, hourEntry);

      const dayKey = d.toISOString().slice(0, 10);
      const dayEntry = dayMap.get(dayKey) || { date: dayKey, orders: 0, paidOrders: 0, revenueCents: 0 };
      dayEntry.orders += 1;
      if (isPaid) {
        dayEntry.paidOrders += 1;
        dayEntry.revenueCents += amtCents;
      }
      dayMap.set(dayKey, dayEntry);

      if (o.waiter) {
        const wKey = o.waiter.id;
        const wEntry = waiterMap.get(wKey) || {
          waiterId: o.waiter.id,
          name: o.waiter.name,
          ordersCount: 0,
          revenueCents: 0,
        };
        wEntry.ordersCount += 1;
        if (isPaid) wEntry.revenueCents += amtCents;
        waiterMap.set(wKey, wEntry);
      }
    }

    const avgOrderValue =
      paidOrders > 0 ? Number(grossSalesRaw || 0) / paidOrders : 0;

    return {
      totalOrders,
      paidOrders,
      cancelledOrders,
      grossSales: Number(grossSalesRaw || 0).toFixed(2),
      averageOrderValue: avgOrderValue.toFixed(2),
      totalTaxCollected: (taxCents / 100).toFixed(2),
      totalTipsCollected: (tipCents / 100).toFixed(2),
      totalDiscountsGiven: (discountCents / 100).toFixed(2),
      paymentMethodBreakdown: methodBreakdownRaw.map((row) => ({
        paymentMethod: row.paymentMethod,
        count: Number(row.count),
        totalAmount: Number(row.totalAmount || 0).toFixed(2),
      })),
      bestSellingProducts: bestSellingRaw.map((row) => ({
        productId: row.productId,
        productName: row.productName,
        totalQuantity: Number(row.totalQuantity),
        totalRevenue: Number(row.totalRevenue || 0).toFixed(2),
      })),
      peakHours: Array.from(hourMap.values())
        .sort((a, b) => a.hour - b.hour)
        .map((h) => ({
          hour: h.hour,
          label: `${String(h.hour).padStart(2, '0')}:00`,
          orders: h.orders,
          revenue: (h.paidRevenueCents / 100).toFixed(2),
        })),
      dailyTrend: Array.from(dayMap.values())
        .sort((a, b) => a.date.localeCompare(b.date))
        .map((d) => ({
          date: d.date,
          orders: d.orders,
          paidOrders: d.paidOrders,
          revenue: (d.revenueCents / 100).toFixed(2),
        })),
      waiterPerformance: Array.from(waiterMap.values())
        .sort((a, b) => b.ordersCount - a.ordersCount)
        .map((w) => ({
          waiterId: w.waiterId,
          name: w.name,
          ordersCount: w.ordersCount,
          revenue: (w.revenueCents / 100).toFixed(2),
        })),
    };
  }

  async findOrdersForExport(from, to, hotelId) {
    return Order.findAll({
      where: {
        hotelId,
        createdAt: { [Op.between]: [from, to] },
      },
      include: [
        { model: DiningTable, as: 'table', attributes: ['tableNumber'] },
        { model: Waiter, as: 'waiter', attributes: ['name'] },
      ],
      order: [['createdAt', 'DESC']],
      limit: 5000,
    });
  }

  async findTransactionsForExport(from, to, hotelId) {
    const where = { createdAt: { [Op.between]: [from, to] } };
    if (hotelId) {
      where.hotelId = hotelId;
    }

    return PaymentTransaction.findAll({
      where,
      include: [{ model: Hotel, as: 'hotel', attributes: ['name', 'hotelCode'] }],
      order: [['createdAt', 'DESC']],
      limit: 5000,
    });
  }
}

const reportRepository = new ReportRepository();

module.exports = {
  ReportRepository,
  reportRepository,
};
