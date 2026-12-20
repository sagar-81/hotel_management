const { Op } = require('sequelize');
const { OrderStatus } = require('../../../core/constants/roles');
const {
  resolveDateRange,
  startOfDay,
} = require('../../../core/utils/dateRange');
const {
  DiningTable,
  Hotel,
  Order,
  OrderItem,
  Product,
  Waiter,
} = require('../../../database/models');

class OrderRepository {
  async findAllByHotel(hotelId, options) {
    const where = { hotelId };

    if (options.status) {
      where.status = options.status;
    }

    if (options.tableId) {
      where.tableId = options.tableId;
    }

    if (options.waiterId) {
      where.waiterId = options.waiterId;
    }

    if (options.dateFilter && options.dateFilter !== 'all') {
      const period = resolveDateRange(
        options.dateFilter,
        options.startDate,
        options.endDate,
      );
      where.createdAt = { [Op.between]: [period.from, period.to] };
    }

    if (options.search) {
      where.orderNumber = { [Op.like]: `%${options.search}%` };
    }

    const page = Math.max(1, Number.parseInt(options.page, 10) || 1);
    const limit = Math.min(100, Math.max(1, Number.parseInt(options.limit, 10) || 20));

    return Order.findAndCountAll({
      where,
      include: [
        {
          model: OrderItem,
          as: 'items',
          include: [
            {
              model: Product,
              as: 'product',
              attributes: ['id', 'preparationTimeMins'],
              required: false,
            },
          ],
        },
        { model: DiningTable, as: 'table', attributes: ['id', 'tableNumber'] },
        {
          model: Waiter,
          as: 'waiter',
          attributes: ['id', 'userId', 'name', 'phone', 'photoUrl', 'isOnline'],
        },
      ],
      limit,
      offset: (page - 1) * limit,
      order: [['createdAt', 'DESC']],
    });
  }

  async findAllAdmin(options) {
    const where = {};

    if (options.hotelId) {
      where.hotelId = options.hotelId;
    }

    if (options.status) {
      where.status = options.status;
    }

    if (options.tableId) {
      where.tableId = options.tableId;
    }

    if (options.waiterId) {
      where.waiterId = options.waiterId;
    }

    if (options.dateFilter && options.dateFilter !== 'all') {
      const period = resolveDateRange(
        options.dateFilter,
        options.startDate,
        options.endDate,
      );
      where.createdAt = { [Op.between]: [period.from, period.to] };
    }

    if (options.search) {
      where.orderNumber = { [Op.like]: `%${options.search}%` };
    }

    const page = Math.max(1, Number.parseInt(options.page, 10) || 1);
    const limit = Math.min(100, Math.max(1, Number.parseInt(options.limit, 10) || 20));

    return Order.findAndCountAll({
      where,
      include: [
        { model: Hotel, as: 'hotel', attributes: ['id', 'name', 'hotelCode', 'currency'] },
        { model: OrderItem, as: 'items' },
        { model: DiningTable, as: 'table', attributes: ['id', 'tableNumber'] },
      ],
      limit,
      offset: (page - 1) * limit,
      order: [['createdAt', 'DESC']],
    });
  }

  async findByIdAndHotel(id, hotelId) {
    return Order.findOne({
      where: { id, hotelId },
      include: [
        {
          model: OrderItem,
          as: 'items',
          include: [
            {
              model: Product,
              as: 'product',
              attributes: ['id', 'preparationTimeMins'],
              required: false,
            },
          ],
        },
        { model: DiningTable, as: 'table', attributes: ['id', 'tableNumber'] },
        {
          model: Waiter,
          as: 'waiter',
          attributes: ['id', 'userId', 'name', 'phone', 'photoUrl', 'isOnline'],
        },
      ],
    });
  }

  async updateStatus(order, data, transaction) {
    return order.update(data, { transaction });
  }

  async getDashboardStatsByHotel(hotelId) {
    const todayStart = startOfDay(new Date());
    const yesterdayStart = new Date(todayStart.getTime() - 24 * 60 * 60 * 1000);
    const yesterdayEnd = new Date(todayStart.getTime() - 1);

    const [
      todayOrders,
      yesterdayOrders,
      paidToday,
      cancelledToday,
      pending,
      accepted,
      preparing,
      ready,
      served,
      todaySalesRaw,
      yesterdaySalesRaw,
      totalSalesRaw,
      totalPaidOrders,
      totalTables,
      activeTables,
    ] = await Promise.all([
      Order.count({ where: { hotelId, createdAt: { [Op.gte]: todayStart } } }),
      Order.count({
        where: {
          hotelId,
          createdAt: { [Op.between]: [yesterdayStart, yesterdayEnd] },
        },
      }),
      Order.count({
        where: {
          hotelId,
          status: OrderStatus.PAID,
          createdAt: { [Op.gte]: todayStart },
        },
      }),
      Order.count({
        where: {
          hotelId,
          status: { [Op.in]: [OrderStatus.CANCELLED, OrderStatus.REJECTED] },
          createdAt: { [Op.gte]: todayStart },
        },
      }),
      Order.count({ where: { hotelId, status: OrderStatus.PENDING } }),
      Order.count({ where: { hotelId, status: OrderStatus.ACCEPTED } }),
      Order.count({ where: { hotelId, status: OrderStatus.PREPARING } }),
      Order.count({ where: { hotelId, status: OrderStatus.READY } }),
      Order.count({ where: { hotelId, status: OrderStatus.SERVED } }),
      Order.sum('totalAmount', {
        where: {
          hotelId,
          status: OrderStatus.PAID,
          createdAt: { [Op.gte]: todayStart },
        },
      }),
      Order.sum('totalAmount', {
        where: {
          hotelId,
          status: OrderStatus.PAID,
          createdAt: { [Op.between]: [yesterdayStart, yesterdayEnd] },
        },
      }),
      Order.sum('totalAmount', {
        where: {
          hotelId,
          status: OrderStatus.PAID,
        },
      }),
      Order.count({
        where: {
          hotelId,
          status: OrderStatus.PAID,
        },
      }),
      DiningTable.count({ where: { hotelId } }),
      DiningTable.count({ where: { hotelId, isActive: true } }),
    ]);

    return {
      todayOrders,
      yesterdayOrders,
      paidToday,
      cancelledToday,
      pending,
      accepted,
      preparing,
      ready,
      served,
      todaySales: Number(todaySalesRaw || 0).toFixed(2),
      yesterdaySales: Number(yesterdaySalesRaw || 0).toFixed(2),
      totalSales: Number(totalSalesRaw || 0).toFixed(2),
      totalPaidOrders,
      totalTables,
      activeTables,
    };
  }

  async getTodayOrdersSummary(hotelId) {
    const todayStart = startOfDay(new Date());
    const where = { hotelId, createdAt: { [Op.gte]: todayStart } };

    const [
      totalToday,
      cancelledToday,
      rejectedToday,
      paidToday,
      pendingToday,
      todayEarningsRaw,
      orders,
    ] = await Promise.all([
      Order.count({ where }),
      Order.count({ where: { ...where, status: OrderStatus.CANCELLED } }),
      Order.count({ where: { ...where, status: OrderStatus.REJECTED } }),
      Order.count({ where: { ...where, status: OrderStatus.PAID } }),
      Order.count({ where: { ...where, status: OrderStatus.PENDING } }),
      Order.sum('totalAmount', {
        where: { ...where, status: OrderStatus.PAID },
      }),
      Order.findAll({
        where,
        include: [
          { model: DiningTable, as: 'table', attributes: ['id', 'tableNumber'] },
        ],
        order: [['createdAt', 'DESC']],
        limit: 100,
      }),
    ]);

    return {
      totalToday,
      cancelledToday,
      rejectedToday,
      paidToday,
      pendingToday,
      todayEarnings: Number(todayEarningsRaw || 0).toFixed(2),
      orders,
    };
  }
}

const orderRepository = new OrderRepository();

module.exports = {
  OrderRepository,
  orderRepository,
};
