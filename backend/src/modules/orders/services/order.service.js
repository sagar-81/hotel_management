const { Op } = require('sequelize');
const { env } = require('../../../config/environment');
const {
  isValidOrderTransition,
  OrderStatus,
  UserRole,
} = require('../../../core/constants/roles');
const {
  BadRequestError,
  ForbiddenError,
  NotFoundError,
} = require('../../../core/errors/AppError');
const { buildPaginationMeta } = require('../../../core/utils/response');
const {
  DiningTable,
  Hotel,
  KitchenStaff,
  Waiter,
  sequelize,
} = require('../../../database/models');
const { getSocketIO, emitHotelPendingCount } = require('../../../realtime/socket');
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

  async updateVendorOrderStatus(
    hotelId,
    orderId,
    input,
    actorRole = UserRole.HOTEL_VENDOR,
    actorUserId = null,
  ) {
    const kitchenStatuses = [
      OrderStatus.ACCEPTED,
      OrderStatus.PREPARING,
      OrderStatus.READY,
      OrderStatus.REJECTED,
    ];
    const kitchenPrepStatuses = [OrderStatus.PREPARING, OrderStatus.READY];

    if (actorRole === UserRole.KITCHEN_STAFF && !kitchenStatuses.includes(input.status)) {
      throw new ForbiddenError(
        'Kitchen staff can only update orders to Accepted, Preparing, Ready, or Rejected',
      );
    }

    if (
      actorRole === UserRole.WAITER &&
      [
        OrderStatus.ACCEPTED,
        OrderStatus.PREPARING,
        OrderStatus.READY,
        OrderStatus.REJECTED,
        OrderStatus.CANCELLED,
      ].includes(input.status)
    ) {
      throw new ForbiddenError(
        'Only Kitchen Staff can update cooking steps (Accepted, Preparing, Ready)',
      );
    }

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

      // Enforce Kitchen-only updates for Preparing & Ready whenever Kitchen Staff login accounts exist
      if (
        (actorRole === UserRole.HOTEL_VENDOR || actorRole === UserRole.ADMIN) &&
        kitchenPrepStatuses.includes(input.status)
      ) {
        const activeKitchenWithLogin = await KitchenStaff.findOne({
          where: { hotelId, isActive: true, userId: { [Op.ne]: null } },
          transaction,
        });
        if (activeKitchenWithLogin) {
          throw new ForbiddenError(
            'Only Kitchen Staff can update orders to Preparing or Ready',
          );
        }
      }

      // Enforce Assigned-Waiter-only updates for SERVED (other waiters, kitchen, and owner cannot override an assigned waiter with login)
      if (input.status === OrderStatus.SERVED) {
        if (actorRole === UserRole.WAITER) {
          if (!order.waiterId) {
            throw new ForbiddenError(
              'No waiter is assigned to this order. Assign a waiter before marking Served.',
            );
          }
          if (!actorUserId || order.waiter?.userId !== actorUserId) {
            throw new ForbiddenError(
              `Only the assigned waiter (${order.waiter?.name || 'assigned staff'}) can mark this order as Served`,
            );
          }
        } else if (
          (actorRole === UserRole.HOTEL_VENDOR || actorRole === UserRole.ADMIN) &&
          order.waiter?.userId
        ) {
          throw new ForbiddenError(
            `Only the assigned waiter (${order.waiter.name}) can mark this order as Served`,
          );
        }
      }

      // When a Waiter marks PAID / PAYMENT_PENDING, restrict to assigned waiter if order has a waiter login linked
      if (
        actorRole === UserRole.WAITER &&
        (input.status === OrderStatus.PAID || input.status === OrderStatus.PAYMENT_PENDING) &&
        order.waiter?.userId &&
        actorUserId &&
        order.waiter.userId !== actorUserId
      ) {
        throw new ForbiddenError(
          `Only the assigned waiter (${order.waiter.name}) or Hotel Manager can settle this bill`,
        );
      }

      const updatePayload = { status: input.status };
      if (input.status === OrderStatus.REJECTED && input.rejectionReason) {
        updatePayload.rejectionReason = input.rejectionReason;
      }
      if (input.paymentSplit !== undefined) {
        updatePayload.paymentSplit = input.paymentSplit;
      }
      if (input.waiterId !== undefined) {
        if (input.waiterId) {
          const waiter = await Waiter.findOne({
            where: { id: input.waiterId, hotelId },
            transaction,
          });
          if (!waiter) {
            throw new NotFoundError('Selected waiter not found for this hotel');
          }
        }
        updatePayload.waiterId = input.waiterId;
      }

      const saved = await this.repo.updateStatus(order, updatePayload, transaction);

      await Hotel.update(
        { lastActivityAt: new Date() },
        { where: { id: hotelId }, transaction },
      );

      return saved;
    });

    const fullOrder =
      (await this.repo.findByIdAndHotel(orderId, hotelId)) || updatedOrder;

    const io = getSocketIO();
    if (io) {
      const payload = {
        orderId: fullOrder.id,
        hotelId,
        orderNumber: fullOrder.orderNumber,
        status: fullOrder.status,
        waiter: fullOrder.waiter ?? null,
        updatedAt: fullOrder.updatedAt,
      };
      io.to(`hotel:${hotelId}`).emit('order:status_updated', payload);
      io.to(`order:${fullOrder.id}`).emit('order:status_updated', payload);
      io.to(`hotel:${hotelId}`).emit('order:updated', {
        orderId: fullOrder.id,
        order: fullOrder,
      });
      io.to(`order:${fullOrder.id}`).emit('order:updated', {
        orderId: fullOrder.id,
        order: fullOrder,
      });
      void emitHotelPendingCount(hotelId);
    }

    return fullOrder;
  }

  async transferOrderTable(hotelId, orderId, newTableId) {
    const order = await this.repo.findByIdAndHotel(orderId, hotelId);
    if (!order) {
      throw new NotFoundError('Order not found');
    }

    const targetTable = await DiningTable.findOne({
      where: { id: newTableId, hotelId },
    });
    if (!targetTable) {
      throw new NotFoundError('Destination table not found for this hotel');
    }

    await order.update({
      tableId: targetTable.id,
      ...(order.waiterId ? {} : { waiterId: targetTable.defaultWaiterId ?? null }),
    });
    const fullOrder =
      (await this.repo.findByIdAndHotel(orderId, hotelId)) || order;

    const io = getSocketIO();
    if (io) {
      const statusPayload = {
        orderId: fullOrder.id,
        hotelId,
        orderNumber: fullOrder.orderNumber,
        status: fullOrder.status,
        waiter: fullOrder.waiter ?? null,
        updatedAt: fullOrder.updatedAt,
      };
      io.to(`hotel:${hotelId}`).emit('order:status_updated', statusPayload);
      io.to(`order:${fullOrder.id}`).emit('order:status_updated', statusPayload);
      io.to(`hotel:${hotelId}`).emit('order:updated', {
        orderId: fullOrder.id,
        order: fullOrder,
      });
      io.to(`order:${fullOrder.id}`).emit('order:updated', {
        orderId: fullOrder.id,
        order: fullOrder,
      });
    }

    return fullOrder;
  }

  async assignWaiterToOrder(hotelId, orderId, waiterId) {
    const order = await this.repo.findByIdAndHotel(orderId, hotelId);
    if (!order) {
      throw new NotFoundError('Order not found');
    }

    if (waiterId) {
      const waiter = await Waiter.findOne({
        where: { id: waiterId, hotelId },
      });
      if (!waiter) {
        throw new NotFoundError('Selected waiter not found for this hotel');
      }
    }

    await order.update({ waiterId: waiterId || null });
    const fullOrder =
      (await this.repo.findByIdAndHotel(orderId, hotelId)) || order;

    const io = getSocketIO();
    if (io) {
      const statusPayload = {
        orderId: fullOrder.id,
        hotelId,
        orderNumber: fullOrder.orderNumber,
        status: fullOrder.status,
        waiter: fullOrder.waiter ?? null,
        updatedAt: fullOrder.updatedAt,
      };
      io.to(`hotel:${hotelId}`).emit('order:status_updated', statusPayload);
      io.to(`order:${fullOrder.id}`).emit('order:status_updated', statusPayload);
      io.to(`order:${fullOrder.id}`).emit('order:updated', {
        orderId: fullOrder.id,
        order: fullOrder,
      });
      io.to(`hotel:${hotelId}`).emit('order:updated', {
        orderId: fullOrder.id,
        order: fullOrder,
      });
    }

    return fullOrder;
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
      `${hotel?.name || env.APP_NAME} - KITCHEN ORDER TICKET`,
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
      hotelName: hotel?.name || env.APP_NAME,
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
