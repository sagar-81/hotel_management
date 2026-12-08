const { Op } = require('sequelize');
const { OrderStatus } = require('../../../core/constants/roles');
const { startOfDay } = require('../../../core/utils/dateRange');
const {
  DiningTable,
  Hotel,
  Order,
  OrderItem,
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

    if (options.dateFilter === 'today') {
      where.createdAt = { [Op.gte]: startOfDay(new Date()) };
    }

    if (options.search) {
      where.orderNumber = { [Op.like]: `%${options.search}%` };
    }

    return Order.findAndCountAll({
      where,
      include: [
        { model: OrderItem, as: 'items' },
        { model: DiningTable, as: 'table', attributes: ['id', 'tableNumber'] },
      ],
      limit: options.limit,
      offset: (options.page - 1) * options.limit,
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

    if (options.dateFilter === 'today') {
      where.createdAt = { [Op.gte]: startOfDay(new Date()) };
    }

    if (options.search) {
      where.orderNumber = { [Op.like]: `%${options.search}%` };
    }

    return Order.findAndCountAll({
      where,
      include: [
        { model: Hotel, as: 'hotel', attributes: ['id', 'name', 'hotelCode', 'currency'] },
        { model: OrderItem, as: 'items' },
        { model: DiningTable, as: 'table', attributes: ['id', 'tableNumber'] },
      ],
      limit: options.limit,
      offset: (options.page - 1) * options.limit,
      order: [['createdAt', 'DESC']],
    });
  }

  async findByIdAndHotel(id, hotelId) {
    return Order.findOne({
      where: { id, hotelId },
      include: [
        { model: OrderItem, as: 'items' },
        { model: DiningTable, as: 'table', attributes: ['id', 'tableNumber'] },
      ],
    });
  }

  async updateStatus(order, data, transaction) {
    return order.update(data, { transaction });
  }

  async getDashboardStatsByHotel(hotelId) {
    const todayStart = new Date();
    todayStart.setHours(0, 0, 0, 0);

    const [
      todayOrders,
      pending,
      accepted,
      preparing,
      ready,
      served,
      todaySalesRaw,
    ] = await Promise.all([
      Order.count({ where: { hotelId, createdAt: { [Op.gte]: todayStart } } }),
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
    ]);

    return {
      todayOrders,
      pending,
      accepted,
      preparing,
      ready,
      served,
      todaySales: Number(todaySalesRaw || 0).toFixed(2),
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
