const {
  isValidOrderTransition,
  OrderStatus,
} = require('../../../core/constants/roles');
const { BadRequestError, NotFoundError } = require('../../../core/errors/AppError');
const { buildPaginationMeta } = require('../../../core/utils/response');
const { Hotel, sequelize } = require('../../../database/models');
const { getSocketIO } = require('../../../realtime/socket');
const { orderRepository } = require('../repositories/order.repository');

class OrderService {
  constructor(repo = orderRepository) {
    this.repo = repo;
  }

  async listVendorOrders(hotelId, query) {
    const { rows, count } = await this.repo.findAllByHotel(hotelId, {
      page: query.page,
      limit: query.limit,
      status: query.status,
      tableId: query.tableId,
      dateFilter: query.dateFilter,
      search: query.search,
    });

    return {
      items: rows,
      meta: buildPaginationMeta(query.page, query.limit, count),
    };
  }

  async listAdminOrders(query) {
    const { rows, count } = await this.repo.findAllAdmin({
      page: query.page,
      limit: query.limit,
      hotelId: query.hotelId,
      status: query.status,
      tableId: query.tableId,
      dateFilter: query.dateFilter,
      search: query.search,
    });

    return {
      items: rows,
      meta: buildPaginationMeta(query.page, query.limit, count),
    };
  }

  async getTodayOrdersSummary(hotelId) {
    return this.repo.getTodayOrdersSummary(hotelId);
  }

  async getVendorOrder(hotelId, orderId) {
    const order = await this.repo.findByIdAndHotel(orderId, hotelId);
    if (!order) {
      throw new NotFoundError('Order not found');
    }
    return order;
  }

  async updateVendorOrderStatus(hotelId, orderId, input) {
    const updatedOrder = await sequelize.transaction(async (transaction) => {
      const order = await this.repo.findByIdAndHotel(orderId, hotelId);
      if (!order) {
        throw new NotFoundError('Order not found');
      }

      if (!isValidOrderTransition(order.status, input.status)) {
        throw new BadRequestError(
          `Invalid order status transition from ${order.status} to ${input.status}`,
        );
      }

      const updatePayload = { status: input.status };
      if (input.status === OrderStatus.REJECTED && input.rejectionReason) {
        updatePayload.rejectionReason = input.rejectionReason;
      }

      const saved = await this.repo.updateStatus(order, updatePayload, transaction);

      await Hotel.update(
        { lastActivityAt: new Date() },
        { where: { id: hotelId }, transaction },
      );

      return saved;
    });

    const io = getSocketIO();
    if (io) {
      const payload = {
        orderId: updatedOrder.id,
        hotelId,
        orderNumber: updatedOrder.orderNumber,
        status: updatedOrder.status,
        updatedAt: updatedOrder.updatedAt,
      };
      io.to(`hotel:${hotelId}`).emit('order:status_updated', payload);
      io.to(`order:${updatedOrder.id}`).emit('order:status_updated', payload);
    }

    return updatedOrder;
  }
}

const orderService = new OrderService();

module.exports = {
  OrderService,
  orderService,
};
