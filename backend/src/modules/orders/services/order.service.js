const { Op } = require('sequelize');
const crypto = require('crypto');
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
  AuditLog,
  DiningTable,
  Hotel,
  KhataEntry,
  KitchenStaff,
  Order,
  OrderItem,
  Product,
  Waiter,
  sequelize,
} = require('../../../database/models');
const { getSocketIO, emitHotelPendingCount } = require('../../../realtime/socket');
const { notificationService } = require('../../notifications/services/notification.service');
const { kotPrinterService } = require('./kot-printer.service');
const { orderRepository } = require('../repositories/order.repository');

class OrderService {
  constructor(repo = orderRepository) {
    this.repo = repo;
  }

  _sanitizeOrderForWaiter(record) {
    const plain = record?.toJSON ? record.toJSON() : { ...record };
    for (const moneyField of [
      'subtotalAmount',
      'discountAmount',
      'taxAmount',
      'platformFeeAmount',
      'tipAmount',
      'totalAmount',
      'paymentSplit',
      'couponCode',
    ]) {
      delete plain[moneyField];
    }
    if (Array.isArray(plain.items)) {
      plain.items = plain.items.map((item) => {
        const cleanItem = { ...item };
        delete cleanItem.unitPrice;
        delete cleanItem.lineTotal;
        return cleanItem;
      });
    }
    return plain;
  }

  async listVendorOrders(
    hotelId,
    query = {},
    actorRole = UserRole.HOTEL_VENDOR,
    actorUserId = null,
  ) {
    const page = Math.max(1, Number(query.page || 1));
    const limit = Math.min(100, Math.max(1, Number(query.limit || 20)));
    let scopedWaiterId = null;

    if (actorRole === UserRole.WAITER) {
      const waiterProfile = actorUserId
        ? await Waiter.findOne({ where: { hotelId, userId: actorUserId } })
        : null;
      if (!waiterProfile) {
        return {
          items: [],
          meta: buildPaginationMeta(page, limit, 0),
        };
      }
      scopedWaiterId = waiterProfile.id;
    }

    const { rows, count } = await this.repo.findAllByHotel(hotelId, {
      page,
      limit,
      status: query.status,
      tableId: query.tableId,
      waiterId: scopedWaiterId,
      dateFilter: query.dateFilter,
      startDate: query.startDate,
      endDate: query.endDate,
      search: query.search,
    });

    const items =
      actorRole === UserRole.WAITER
        ? rows.map((r) => this._sanitizeOrderForWaiter(r))
        : rows;

    return {
      items,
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

  async getVendorOrder(
    hotelId,
    orderId,
    actorRole = UserRole.HOTEL_VENDOR,
    actorUserId = null,
  ) {
    const order = await this.repo.findByIdAndHotel(orderId, hotelId);
    if (!order) {
      throw new NotFoundError('Order not found');
    }
    if (actorRole === UserRole.WAITER) {
      if (!actorUserId || order.waiter?.userId !== actorUserId) {
        throw new ForbiddenError('You can only view orders assigned to you');
      }
      return this._sanitizeOrderForWaiter(order);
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
      if (input.paymentMethod !== undefined) {
        updatePayload.paymentMethod = input.paymentMethod;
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
          if (!waiter.isActive || !waiter.isOnline) {
            throw new BadRequestError(
              `${waiter.name} is currently Offline and cannot be assigned an order`,
            );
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

    let fallbackWaiterId = null;
    if (!order.waiterId && targetTable.defaultWaiterId) {
      const candidateWaiter = await Waiter.findOne({
        where: {
          id: targetTable.defaultWaiterId,
          hotelId,
          isActive: true,
          isOnline: true,
        },
      });
      if (candidateWaiter) {
        fallbackWaiterId = candidateWaiter.id;
      }
    }

    await order.update({
      tableId: targetTable.id,
      ...(order.waiterId ? {} : { waiterId: fallbackWaiterId }),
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

  async addExtraPrepTime(hotelId, orderId, extraMinutes) {
    const order = await this.repo.findByIdAndHotel(orderId, hotelId);
    if (!order) {
      throw new NotFoundError('Order not found');
    }

    const addMins = Math.max(1, Math.min(120, Math.round(Number(extraMinutes) || 0)));
    const nextExtra = Number(order.extraPrepMinutes || 0) + addMins;
    const basePrep = Number(order.estimatedPrepMinutes || 10);
    const createdMs = new Date(order.createdAt || Date.now()).getTime();
    const currentReadyMs = order.estimatedReadyAt
      ? new Date(order.estimatedReadyAt).getTime()
      : createdMs + basePrep * 60000;
    const nextReadyAt = new Date(
      Math.max(Date.now(), currentReadyMs) + addMins * 60000,
    );

    await order.update({
      extraPrepMinutes: nextExtra,
      estimatedReadyAt: nextReadyAt,
    });

    const fullOrder =
      (await this.repo.findByIdAndHotel(orderId, hotelId)) || order;

    const io = getSocketIO();
    if (io) {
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
      if (!waiter.isActive || !waiter.isOnline) {
        throw new BadRequestError(
          `${waiter.name} is currently Offline and cannot be assigned an order`,
        );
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
        const localPart = s.productNameLocal ? ` / ${s.productNameLocal}` : '';
        lines.push(`  ${s.quantity} x ${s.productName}${localPart}`);
        if (s.specialInstructions) {
          lines.push(`     * Note: ${s.specialInstructions}`);
        }
      }
      lines.push(`------------------------------`);
    }

    if (mainCourses.length > 0) {
      lines.push(`[ LUNCH / MAIN COURSE ]`);
      for (const m of mainCourses) {
        const localPart = m.productNameLocal ? ` / ${m.productNameLocal}` : '';
        lines.push(`  ${m.quantity} x ${m.productName}${localPart}`);
        if (m.specialInstructions) {
          lines.push(`     * Note: ${m.specialInstructions}`);
        }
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

  async createQuickOrder(
    hotelId,
    input,
    actorRole = UserRole.HOTEL_VENDOR,
    actorUserId = null,
  ) {
    const hotel = await Hotel.findByPk(hotelId);
    if (!hotel) {
      throw new NotFoundError('Hotel not found');
    }

    let table = null;
    if (!input.isTakeaway && input.tableId) {
      table = await DiningTable.findOne({
        where: { id: input.tableId, hotelId, isActive: true },
      });
      if (!table) {
        throw new NotFoundError('Selected table not found or inactive');
      }
    }

    let assignedWaiter = null;
    if (actorRole === UserRole.WAITER && actorUserId) {
      assignedWaiter = await Waiter.findOne({
        where: { hotelId, userId: actorUserId },
      });
      if (!assignedWaiter || !assignedWaiter.isActive) {
        throw new ForbiddenError('Active waiter profile is required to place orders');
      }
    } else if (input.waiterId) {
      const candidate = await Waiter.findOne({
        where: { id: input.waiterId, hotelId },
      });
      if (!candidate) {
        throw new NotFoundError('Selected waiter not found for this hotel');
      }
      if (!candidate.isActive || !candidate.isOnline) {
        throw new BadRequestError(
          `${candidate.name} is currently Offline and cannot be assigned an order`,
        );
      }
      assignedWaiter = candidate;
    } else if (!input.isTakeaway && table?.defaultWaiterId) {
      const candidate = await Waiter.findOne({
        where: {
          id: table.defaultWaiterId,
          hotelId,
          isActive: true,
          isOnline: true,
        },
      });
      if (candidate) {
        assignedWaiter = candidate;
      }
    }

    const rawPhoneDigits = String(input.customerPhone || '').replace(/\D/g, '');
    const normalizedPhone =
      rawPhoneDigits.length >= 10 ? rawPhoneDigits.slice(-10) : null;
    const guestName =
      String(input.customerName || '').trim() ||
      (input.isTakeaway
        ? 'Counter Takeaway'
        : table?.tableNumber
          ? `Table ${table.tableNumber} Guest`
          : 'Walk-in Guest');

    const created = await sequelize.transaction(async (transaction) => {
      const productIds = [...new Set(input.items.map((i) => i.productId))];
      const products = await Product.findAll({
        where: {
          id: { [Op.in]: productIds },
          hotelId,
          isAvailable: true,
          isOutOfStock: false,
        },
        transaction,
      });
      const productMap = new Map(products.map((p) => [p.id, p]));

      let subtotalCents = 0;
      const itemsToInsert = [];
      const stockUpdates = [];

      for (const reqItem of input.items) {
        const product = productMap.get(reqItem.productId);
        if (!product) {
          throw new BadRequestError(
            `Dish ${reqItem.productId} is unavailable or out of stock`,
          );
        }

        if (
          product.stockQuantity !== null &&
          product.stockQuantity !== undefined
        ) {
          if (product.stockQuantity < reqItem.quantity) {
            throw new BadRequestError(
              `${product.name} has only ${product.stockQuantity} remaining today`,
            );
          }
          const nextStock = product.stockQuantity - reqItem.quantity;
          const nextOutOfStock = nextStock <= 0;
          await Product.update(
            { stockQuantity: nextStock, isOutOfStock: nextOutOfStock },
            { where: { id: product.id }, transaction },
          );
          stockUpdates.push({
            productId: product.id,
            hotelId,
            stockQuantity: nextStock,
            isOutOfStock: nextOutOfStock,
            isAvailable: Boolean(product.isAvailable),
          });
        }

        let unitCents = Math.round(Number(product.price) * 100);
        let selectedVariant = null;
        if (reqItem.variantName) {
          const matchedVariant = (product.variants || []).find(
            (v) => v.name === reqItem.variantName,
          );
          if (!matchedVariant) {
            throw new BadRequestError(
              `Variant "${reqItem.variantName}" is not valid for ${product.name}`,
            );
          }
          unitCents = Math.max(
            0,
            unitCents + Math.round(Number(matchedVariant.priceDelta || 0) * 100),
          );
          selectedVariant = matchedVariant;
        }

        const selectedAddons = [];
        for (const addonName of reqItem.addonNames || []) {
          const matchedAddon = (product.addons || []).find(
            (a) => a.name === addonName,
          );
          if (!matchedAddon) {
            throw new BadRequestError(
              `Addon "${addonName}" is not valid for ${product.name}`,
            );
          }
          unitCents += Math.round(Number(matchedAddon.price || 0) * 100);
          selectedAddons.push(matchedAddon);
        }

        const lineTotalCents = unitCents * reqItem.quantity;
        subtotalCents += lineTotalCents;

        const cleanNote = reqItem.cookingNote ? String(reqItem.cookingNote).trim() : null;
        itemsToInsert.push({
          hotelId,
          productId: product.id,
          productName: selectedVariant?.name
            ? `${product.name} (${selectedVariant.name})`
            : product.name,
          productNameLocal: product.nameLocal ?? null,
          specialInstructions: cleanNote || null,
          mealCourse: product.mealCourse || 'MAIN_COURSE',
          unitPrice: (unitCents / 100).toFixed(2),
          quantity: reqItem.quantity,
          lineTotal: (lineTotalCents / 100).toFixed(2),
          selectedVariant,
          selectedAddons,
        });
      }

      const gstEnabled = Boolean(hotel.gstEnabled);
      const taxRatePercent = gstEnabled
        ? Number(hotel.gstPercentage || 0)
        : Number(hotel.taxRate || 0);
      const taxCents = Math.round((subtotalCents * taxRatePercent) / 100);
      const platformFeeCents = hotel.platformFeeEnabled
        ? Math.round(Number(hotel.platformFeeAmount || 0) * 100)
        : 0;
      const totalCents = subtotalCents + taxCents + platformFeeCents;

      const d = new Date();
      const dateStr = `${d.getUTCFullYear()}${String(d.getUTCMonth() + 1).padStart(2, '0')}${String(d.getUTCDate()).padStart(2, '0')}`;
      const suffix = crypto.randomBytes(2).toString('hex').toUpperCase();
      const orderNumber = `ORD-${dateStr}-${suffix}`;

      const order = await Order.create(
        {
          hotelId,
          tableId: input.isTakeaway ? null : table?.id ?? null,
          waiterId: assignedWaiter?.id ?? null,
          isTakeaway: Boolean(input.isTakeaway),
          customerName: guestName,
          customerPhone: normalizedPhone,
          orderNumber,
          status: OrderStatus.PENDING,
          subtotalAmount: (subtotalCents / 100).toFixed(2),
          couponCode: null,
          discountAmount: '0.00',
          taxAmount: (taxCents / 100).toFixed(2),
          platformFeeAmount: (platformFeeCents / 100).toFixed(2),
          tipAmount: '0.00',
          totalAmount: (totalCents / 100).toFixed(2),
          notes: input.notes?.trim() || null,
        },
        { transaction },
      );

      const items = await OrderItem.bulkCreate(
        itemsToInsert.map((it) => ({ ...it, orderId: order.id })),
        { transaction },
      );

      await Hotel.update(
        { lastActivityAt: new Date() },
        { where: { id: hotelId }, transaction },
      );

      return { order, items, stockUpdates };
    });

    const fullOrder =
      (await this.repo.findByIdAndHotel(created.order.id, hotelId)) ||
      created.order;

    const tableNumber = table?.tableNumber ?? null;
    const hasStarter = created.items.some((i) => i.mealCourse === 'STARTER');
    const hasMain = created.items.some((i) => i.mealCourse !== 'STARTER');
    const courseLabel =
      hasStarter && hasMain ? 'Starter and Lunch' : hasStarter ? 'Starter' : 'Lunch';
    const itemsSummary = created.items
      .map((i) => `${i.quantity} ${i.productName}`)
      .join(', ');
    const tableVoice = tableNumber ? `Table ${tableNumber}` : 'Takeaway Counter';
    const voiceAnnouncement = `You have a new ${courseLabel} order for ${tableVoice}: ${itemsSummary}.`;

    await notificationService.notifyNewOrder({
      hotelId,
      orderId: created.order.id,
      orderNumber: created.order.orderNumber,
      tableNumber,
      totalAmount: created.order.totalAmount,
      itemCount: created.items.length,
      courseLabel,
      itemsSummary,
      voiceAnnouncement,
    });

    const kotData = {
      orderId: created.order.id,
      orderNumber: created.order.orderNumber,
      hotelName: hotel.name,
      tableNumber,
      status: created.order.status,
      isPaid: false,
      notes: created.order.notes ?? null,
      totalAmount: created.order.totalAmount,
      currency: hotel.currency || 'INR',
      createdAt: created.order.createdAt,
      starters: created.items.filter((i) => i.mealCourse === 'STARTER'),
      mainCourses: created.items.filter((i) => i.mealCourse !== 'STARTER'),
    };

    const io = getSocketIO();
    if (io) {
      const orderEventPayload = {
        orderId: created.order.id,
        hotelId,
        hotelName: hotel.name,
        orderNumber: created.order.orderNumber,
        tableNumber,
        waiterId: created.order.waiterId ?? null,
        waiterUserId: assignedWaiter?.userId ?? null,
        courseLabel,
        itemsSummary,
        voiceAnnouncement,
        status: created.order.status,
        totalAmount: created.order.totalAmount,
        createdAt: created.order.createdAt,
      };
      io.to(`hotel:${hotelId}`).emit('order:created', orderEventPayload);
      io.to(`hotel:${hotelId}`).emit('kot:print', kotData);
      io.to('admin:global').emit('order:created', orderEventPayload);
      void emitHotelPendingCount(hotelId);
      for (const su of created.stockUpdates || []) {
        io.to(`hotel:${hotelId}`).emit('product:stock_updated', su);
        io.to(`hotel:${hotelId}:public`).emit('product:stock_updated', su);
      }
    }

    return actorRole === UserRole.WAITER
      ? this._sanitizeOrderForWaiter(fullOrder)
      : fullOrder;
  }

  async markOrderAsKhata(hotelId, actorUserId, orderId, input = {}) {
    const result = await sequelize.transaction(async (transaction) => {
      const order = await Order.findOne({
        where: { id: orderId, hotelId },
        transaction,
      });
      if (!order) {
        throw new NotFoundError('Order not found');
      }
      if (order.status === OrderStatus.PAID) {
        throw new BadRequestError('Order is already paid or settled to Khata');
      }
      if ([OrderStatus.CANCELLED, OrderStatus.REJECTED].includes(order.status)) {
        throw new BadRequestError(`Cannot put a ${order.status} order on Khata`);
      }

      const rawName = String(
        input.customerName ?? order.customerName ?? '',
      ).trim();
      const rawDigits = String(
        input.customerPhone ?? order.customerPhone ?? '',
      ).replace(/\D/g, '');
      if (rawName.length < 2) {
        throw new BadRequestError(
          'Customer Name (at least 2 characters) is required for Khata / Udhar',
        );
      }
      if (rawDigits.length < 10) {
        throw new BadRequestError(
          'Valid 10-digit Customer Mobile Number is required for Khata / Udhar',
        );
      }
      const normalizedPhone = rawDigits.slice(-10);

      await order.update(
        {
          status: OrderStatus.PAID,
          isCredit: true,
          paymentMethod: 'KHATA',
          customerName: rawName,
          customerPhone: normalizedPhone,
        },
        { transaction },
      );

      const entry = await KhataEntry.create(
        {
          hotelId,
          orderId: order.id,
          orderNumber: order.orderNumber,
          customerName: rawName,
          customerPhone: normalizedPhone,
          entryType: 'DEBIT',
          amount: order.totalAmount,
          paymentMethod: 'KHATA',
          note:
            input.note?.trim() ||
            `Hotel Bill #${order.orderNumber}`,
          recordedByUserId: actorUserId,
        },
        { transaction },
      );

      await Hotel.update(
        { lastActivityAt: new Date() },
        { where: { id: hotelId }, transaction },
      );

      return { orderId: order.id, khataEntry: entry };
    });

    const fullOrder = await this.repo.findByIdAndHotel(result.orderId, hotelId);
    const io = getSocketIO();
    if (io && fullOrder) {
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

    return { order: fullOrder, khataEntry: result.khataEntry };
  }

  async mergeOrders(hotelId, targetOrderId, sourceOrderId) {
    if (targetOrderId === sourceOrderId) {
      throw new BadRequestError('Cannot merge an order with itself');
    }

    await sequelize.transaction(async (transaction) => {
      const [target, source] = await Promise.all([
        Order.findOne({
          where: { id: targetOrderId, hotelId },
          include: [
            { model: Hotel, as: 'hotel' },
            { model: DiningTable, as: 'table' },
          ],
          transaction,
        }),
        Order.findOne({
          where: { id: sourceOrderId, hotelId },
          include: [{ model: DiningTable, as: 'table' }],
          transaction,
        }),
      ]);

      if (!target || !source || !target.hotel) {
        throw new NotFoundError('Both target and source orders must belong to this hotel');
      }

      const terminal = [OrderStatus.PAID, OrderStatus.CANCELLED, OrderStatus.REJECTED];
      if (terminal.includes(target.status) || terminal.includes(source.status)) {
        throw new BadRequestError('Only active unpaid orders can be merged together');
      }

      await OrderItem.update(
        { orderId: target.id },
        { where: { orderId: source.id }, transaction },
      );

      const { customerService } = require('../../customers/services/customer.service');
      const tipCombined =
        Math.round(Number(target.tipAmount || 0) * 100) +
        Math.round(Number(source.tipAmount || 0) * 100);
      await customerService._recalculateAndSaveOrder(
        target,
        target.hotel,
        { tipAmountOverride: tipCombined / 100 },
        transaction,
      );

      const srcLabel = source.table?.tableNumber
        ? `Table ${source.table.tableNumber}`
        : 'Takeaway';
      const mergeTag = `Merged ${srcLabel} (#${source.orderNumber})`;
      const nextNotes = [target.notes, mergeTag].filter(Boolean).join(' • ');
      await target.update({ notes: nextNotes }, { transaction });

      await source.update(
        {
          status: OrderStatus.CANCELLED,
          rejectionReason: `Merged into Order #${target.orderNumber}`,
          subtotalAmount: '0.00',
          discountAmount: '0.00',
          taxAmount: '0.00',
          platformFeeAmount: '0.00',
          tipAmount: '0.00',
          totalAmount: '0.00',
        },
        { transaction },
      );
    });

    const [fullTarget, fullSource] = await Promise.all([
      this.repo.findByIdAndHotel(targetOrderId, hotelId),
      this.repo.findByIdAndHotel(sourceOrderId, hotelId),
    ]);

    const io = getSocketIO();
    if (io) {
      for (const ord of [fullTarget, fullSource]) {
        if (!ord) continue;
        io.to(`hotel:${hotelId}`).emit('order:status_updated', {
          orderId: ord.id,
          hotelId,
          orderNumber: ord.orderNumber,
          status: ord.status,
          waiter: ord.waiter ?? null,
          updatedAt: ord.updatedAt,
        });
        io.to(`order:${ord.id}`).emit('order:updated', {
          orderId: ord.id,
          order: ord,
        });
        io.to(`hotel:${hotelId}`).emit('order:updated', {
          orderId: ord.id,
          order: ord,
        });
      }
      void emitHotelPendingCount(hotelId);
    }

    return fullTarget;
  }

  /**
   * Reduces an order item's quantity (or deletes it if quantity === 0) on an
   * active unpaid order, optionally restores product stock, recalculates
   * order subtotal/discount/tax/total, records an AuditLog entry, and emits
   * real-time Socket.IO updates.
   */
  async adjustOrderItemQuantity(hotelId, actorUserId, orderId, itemId, input) {
    const outcome = await sequelize.transaction(async (transaction) => {
      const order = await Order.findOne({
        where: { id: orderId, hotelId },
        include: [{ model: Hotel, as: 'hotel' }],
        transaction,
      });
      if (!order || !order.hotel) {
        throw new NotFoundError('Order not found');
      }

      const blocked = [OrderStatus.PAID, OrderStatus.CANCELLED, OrderStatus.REJECTED];
      if (blocked.includes(order.status)) {
        throw new BadRequestError(
          `Cannot modify items on a ${order.status} order`,
        );
      }

      const item = await OrderItem.findOne({
        where: { id: itemId, orderId: order.id, hotelId },
        transaction,
      });
      if (!item) {
        throw new NotFoundError('Order item not found');
      }

      const prevQty = Number(item.quantity || 0);
      const nextQty = Number(input.quantity);
      if (!Number.isInteger(nextQty) || nextQty < 0) {
        throw new BadRequestError('Quantity must be 0 or a positive integer');
      }
      if (nextQty >= prevQty) {
        throw new BadRequestError(
          'Use Add Item to Bill to add more dishes; this action only reduces or removes items',
        );
      }

      const remainingCount = await OrderItem.count({
        where: { orderId: order.id },
        transaction,
      });
      if (nextQty === 0 && remainingCount <= 1) {
        throw new BadRequestError(
          'Cannot remove the last remaining item from an order; cancel the order instead',
        );
      }

      const removedQty = prevQty - nextQty;
      const oldLineTotal = item.lineTotal;

      if (nextQty === 0) {
        await item.destroy({ transaction });
      } else {
        const unitCents = Math.round(Number(item.unitPrice || 0) * 100);
        const nextLineTotal = ((unitCents * nextQty) / 100).toFixed(2);
        await item.update(
          {
            quantity: nextQty,
            lineTotal: nextLineTotal,
          },
          { transaction },
        );
      }

      let stockUpdate = null;
      if (input.restoreStock !== false && item.productId && removedQty > 0) {
        const product = await Product.findOne({
          where: { id: item.productId, hotelId },
          transaction,
        });
        if (
          product &&
          product.stockQuantity !== null &&
          product.stockQuantity !== undefined
        ) {
          const nextStock = Number(product.stockQuantity) + removedQty;
          const nextOutOfStock = nextStock <= 0 ? Boolean(product.isOutOfStock) : false;
          await product.update(
            {
              stockQuantity: nextStock,
              isOutOfStock: nextOutOfStock,
            },
            { transaction },
          );
          stockUpdate = {
            productId: product.id,
            stockQuantity: nextStock,
            isOutOfStock: nextOutOfStock,
          };
        }
      }

      const remainingItems = await OrderItem.findAll({
        where: { orderId: order.id },
        transaction,
      });
      let subtotalCents = 0;
      for (const row of remainingItems) {
        subtotalCents += Math.round(Number(row.lineTotal || 0) * 100);
      }

      let discountCents = 0;
      let nextCouponCode = order.couponCode || null;
      if (nextCouponCode && String(nextCouponCode).trim()) {
        try {
          const { couponService } = require('../../coupons/coupon.service');
          const applied = await couponService.validateAndComputeDiscount(
            hotelId,
            nextCouponCode,
            subtotalCents,
            transaction,
          );
          discountCents = applied.discountCents;
        } catch {
          discountCents = 0;
          nextCouponCode = null;
        }
      }

      const hotel = order.hotel;
      const taxableCents = Math.max(0, subtotalCents - discountCents);
      const gstEnabled = Boolean(hotel.gstEnabled);
      const taxRatePercent = gstEnabled
        ? Number(hotel.gstPercentage || 0)
        : Number(hotel.taxRate || 0);
      const taxCents = Math.round((taxableCents * taxRatePercent) / 100);
      const platformFeeCents = hotel.platformFeeEnabled
        ? Math.round(Number(hotel.platformFeeAmount || 0) * 100)
        : 0;
      const tipCents = Math.max(0, Math.round(Number(order.tipAmount || 0) * 100));
      const totalCents = taxableCents + taxCents + platformFeeCents + tipCents;

      await order.update(
        {
          couponCode: nextCouponCode,
          subtotalAmount: (subtotalCents / 100).toFixed(2),
          discountAmount: (discountCents / 100).toFixed(2),
          taxAmount: (taxCents / 100).toFixed(2),
          platformFeeAmount: (platformFeeCents / 100).toFixed(2),
          totalAmount: (totalCents / 100).toFixed(2),
        },
        { transaction },
      );

      await AuditLog.create(
        {
          adminUserId: actorUserId,
          action: nextQty === 0 ? 'ORDER_ITEM_REMOVED' : 'ORDER_ITEM_REDUCED',
          targetType: 'Order',
          targetId: order.id,
          oldValue: {
            itemId: item.id,
            productName: item.productName,
            quantity: prevQty,
            lineTotal: oldLineTotal,
          },
          newValue: {
            quantity: nextQty,
            removedQty,
            reason: input.reason,
            restoreStock: input.restoreStock !== false,
            updatedTotal: (totalCents / 100).toFixed(2),
          },
        },
        { transaction },
      );

      return { stockUpdate };
    });

    const fullOrder = await this.repo.findByIdAndHotel(orderId, hotelId);
    const io = getSocketIO();
    if (io && fullOrder) {
      io.to(`hotel:${hotelId}`).emit('order:updated', {
        orderId: fullOrder.id,
        order: fullOrder,
      });
      io.to(`order:${fullOrder.id}`).emit('order:updated', {
        orderId: fullOrder.id,
        order: fullOrder,
      });
      if (outcome.stockUpdate) {
        io.to(`hotel:${hotelId}`).emit('product:stock_updated', outcome.stockUpdate);
        io.to(`hotel:${hotelId}:public`).emit(
          'product:stock_updated',
          outcome.stockUpdate,
        );
      }
    }

    return fullOrder;
  }
}

const orderService = new OrderService();

module.exports = {
  OrderService,
  orderService,
};
