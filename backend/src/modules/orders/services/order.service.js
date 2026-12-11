const {
  isValidOrderTransition,
  OrderStatus,
} = require('../../../core/constants/roles');
const { BadRequestError, NotFoundError } = require('../../../core/errors/AppError');
const { buildPaginationMeta } = require('../../../core/utils/response');
const { Hotel, sequelize } = require('../../../database/models');
const { getSocketIO } = require('../../../realtime/socket');
const { kotPrinterService } = require('./kot-printer.service');
const { orderRepository } = require('../repositories/order.repository');

class OrderService {
  constructor(repo = orderRepository) {
    this.repo = repo;
  }

  async listVendorOrders(hotelId, query = {}) {
    const page = Math.max(1, Number(query.page || 1));
    const limit = Math.min(100, Math.max(1, Number(query.limit || 20)));
    const { rows, count } = await this.repo.findAllByHotel(hotelId, {
      page,
      limit,
      status: query.status,
      tableId: query.tableId,
      dateFilter: query.dateFilter,
      startDate: query.startDate,
      endDate: query.endDate,
      search: query.search,
    });

    return {
      items: rows,
      meta: buildPaginationMeta(page, limit, count),
    };
  }

  async listAdminOrders(query = {}) {
    const page = Math.max(1, Number(query.page || 1));
    const limit = Math.min(100, Math.max(1, Number(query.limit || 20)));
    const { rows, count } = await this.repo.findAllAdmin({
      page,
      limit,
      hotelId: query.hotelId,
      status: query.status,
      tableId: query.tableId,
      dateFilter: query.dateFilter,
      search: query.search,
    });

    return {
      items: rows,
      meta: buildPaginationMeta(page, limit, count),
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

  async getKotPrintData(hotelId, orderId) {
    const order = await this.repo.findByIdAndHotel(orderId, hotelId);
    if (!order) {
      throw new NotFoundError('Order not found');
    }

    const hotel = await Hotel.findByPk(hotelId, {
      attributes: ['id', 'name', 'hotelCode', 'currency'],
    });

    const items = order.items || [];
    const starters = items.filter((i) => i.mealCourse === 'STARTER');
    const mainCourses = items.filter((i) => i.mealCourse !== 'STARTER');
    const tableLabel = order.table?.tableNumber
      ? `Table ${order.table.tableNumber}`
      : 'Takeaway';

    const lines = [
      `==============================`,
      `${hotel?.name || 'HotelFlow'} - KITCHEN ORDER TICKET`,
      `Order: #${order.orderNumber}   ${tableLabel}`,
      `Time : ${new Date(order.createdAt).toLocaleString()}`,
      `Status: ${order.status} | Paid: ${order.status === OrderStatus.PAID ? 'YES' : 'NO'}`,
      `------------------------------`,
    ];

    if (starters.length > 0) {
      lines.push(`[ STARTERS ]`);
      for (const s of starters) {
        lines.push(`  ${s.quantity} x ${s.productName}`);
      }
      lines.push(`------------------------------`);
    }

    if (mainCourses.length > 0) {
      lines.push(`[ LUNCH / MAIN COURSE ]`);
      for (const m of mainCourses) {
        lines.push(`  ${m.quantity} x ${m.productName}`);
      }
      lines.push(`------------------------------`);
    }

    if (order.notes) {
      lines.push(`Notes: ${order.notes}`);
      lines.push(`------------------------------`);
    }
    lines.push(`Total: ${hotel?.currency || 'INR'} ${order.totalAmount}`);
    lines.push(`==============================`);

    return {
      orderId: order.id,
      orderNumber: order.orderNumber,
      hotelName: hotel?.name || 'HotelFlow',
      tableNumber: order.table?.tableNumber || null,
      status: order.status,
      isPaid: order.status === OrderStatus.PAID,
      customerName: order.customerName || null,
      customerPhone: order.customerPhone || null,
      notes: order.notes || null,
      totalAmount: order.totalAmount,
      currency: hotel?.currency || 'INR',
      createdAt: order.createdAt,
      starters,
      mainCourses,
      printableText: lines.join('\n'),
    };
  }

  async printKotToKitchen(hotelId, orderId) {
    const kotData = await this.getKotPrintData(hotelId, orderId);
    const hotel = await Hotel.findByPk(hotelId, {
      attributes: ['id', 'kitchenPrinterIp', 'kitchenPrinterPort'],
    });
    const printResult = await kotPrinterService.sendToNetworkPrinter({
      host: hotel?.kitchenPrinterIp,
      port: hotel?.kitchenPrinterPort || 9100,
      kotData,
    });
    return {
      ...printResult,
      kot: kotData,
    };
  }
}

const orderService = new OrderService();

module.exports = {
  OrderService,
  orderService,
};
