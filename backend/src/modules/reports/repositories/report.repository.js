const { col, fn, Op } = require('sequelize');
const {
  OrderStatus,
  PaymentStatus,
  TransactionType,
} = require('../../../core/constants/roles');
const {
  Hotel,
  Order,
  OrderItem,
  PaymentTransaction,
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
    ] = await Promise.all([
      Order.count({ where: orderWhere }),
      Order.count({ where: { ...orderWhere, status: OrderStatus.PAID } }),
      Order.count({
        where: {
          ...orderWhere,
          status: { [Op.in]: [OrderStatus.CANCELLED, OrderStatus.REJECTED] },
        },
      }),
      PaymentTransaction.sum('amount', { where: txWhere }),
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
    ]);

    return {
      totalOrders,
      paidOrders,
      cancelledOrders,
      grossSales: Number(grossSalesRaw || 0).toFixed(2),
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
    };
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
