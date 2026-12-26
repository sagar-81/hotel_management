const crypto = require('crypto');
const { OrderStatus, UserRole } = require('../../../core/constants/roles');
const {
  BadRequestError,
  ConflictError,
  ForbiddenError,
  NotFoundError,
} = require('../../../core/errors/AppError');
const { normalizePhone } = require('../../../core/utils/phone');
const { buildPaginationMeta } = require('../../../core/utils/response');
const {
  DiningTable,
  Hotel,
  HotelFaq,
  Order,
  OrderItem,
  Product,
  sequelize,
  User,
} = require('../../../database/models');
const { getSocketIO, emitHotelPendingCount } = require('../../../realtime/socket');
const { notificationService } = require('../../notifications/services/notification.service');
const { kotPrinterService } = require('../../orders/services/kot-printer.service');
const { customerRepository } = require('../repositories/customer.repository');

function toPublicProductDto(product) {
  return {
    id: product.id,
    categoryId: product.categoryId,
    name: product.name,
    nameLocal: product.nameLocal ?? null,
    description: product.description ?? null,
    dietaryType: product.dietaryType,
    spiceLevel: product.spiceLevel ?? null,
    price: String(product.price),
    mealCourse: product.mealCourse || 'MAIN_COURSE',
    imageUrl: product.imageUrl ?? null,
    images:
      Array.isArray(product.images) && product.images.length > 0
        ? product.images
        : product.imageUrl
          ? [product.imageUrl]
          : [],
    preparationVideoUrl: product.showVideo
      ? product.preparationVideoUrl ?? null
      : null,
    ingredients: product.showIngredients ? product.ingredients || [] : [],
    showIngredients: Boolean(product.showIngredients),
    showVideo: Boolean(product.showVideo),
    showRatings: Boolean(product.showRatings),
    averageRating: product.showRatings ? String(product.averageRating || '0.00') : null,
    ratingCount: product.showRatings ? Number(product.ratingCount || 0) : null,
    isAvailable: product.isAvailable,
    isOutOfStock: product.isOutOfStock,
    stockQuantity: product.stockQuantity ?? null,
    preparationTimeMins: product.preparationTimeMins ?? null,
    variants: product.variants || [],
    addons: product.addons || [],
  };
}

function parseHhMmToMinutes(hhmm) {
  if (!hhmm || typeof hhmm !== 'string') return null;
  const m = /^([01]?\d|2[0-3]):([0-5]\d)$/.exec(hhmm.trim());
  if (!m) return null;
  return Number(m[1]) * 60 + Number(m[2]);
}

function formatMinutes12h(totalMins) {
  const normalized = ((totalMins % 1440) + 1440) % 1440;
  const h24 = Math.floor(normalized / 60);
  const mins = normalized % 60;
  const period = h24 >= 12 ? 'PM' : 'AM';
  const h12 = h24 % 12 === 0 ? 12 : h24 % 12;
  return `${h12}:${String(mins).padStart(2, '0')} ${period}`;
}

function evaluateHotelTimingStatus(hotel, now = new Date()) {
  const openMins = parseHhMmToMinutes(hotel?.openTime);
  const closeMins = parseHhMmToMinutes(hotel?.closeTime);

  if (openMins === null || closeMins === null || openMins === closeMins) {
    return {
      hasHours: false,
      isOpen: true,
      isClosingSoon: false,
      status: 'OPEN',
      minsToClose: null,
      openTimeLabel: openMins !== null ? formatMinutes12h(openMins) : null,
      closeTimeLabel: closeMins !== null ? formatMinutes12h(closeMins) : null,
      message: null,
    };
  }

  const nowMins = now.getHours() * 60 + now.getMinutes();
  let withinWindow;
  let minsToClose = 0;

  if (openMins < closeMins) {
    withinWindow = nowMins >= openMins && nowMins < closeMins;
    minsToClose = withinWindow ? closeMins - nowMins : 0;
  } else {
    withinWindow = nowMins >= openMins || nowMins < closeMins;
    if (withinWindow) {
      minsToClose = nowMins >= openMins ? 1440 - nowMins + closeMins : closeMins - nowMins;
    }
  }

  const alertWindow = Math.max(0, Number(hotel?.closingAlertMinutes ?? 30));
  const cutoffWindow = Math.max(0, Number(hotel?.lastOrderCutoffMinutes ?? 0));
  const openLabel = formatMinutes12h(openMins);
  const closeLabel = formatMinutes12h(closeMins);

  if (!withinWindow) {
    return {
      hasHours: true,
      isOpen: false,
      isClosingSoon: false,
      status: 'CLOSED',
      minsToClose: 0,
      openTimeLabel: openLabel,
      closeTimeLabel: closeLabel,
      message: `Hotel is currently closed. Hours: ${openLabel} – ${closeLabel}.`,
    };
  }

  if (cutoffWindow > 0 && minsToClose <= cutoffWindow) {
    const cutoffLabel = formatMinutes12h(closeMins - cutoffWindow);
    return {
      hasHours: true,
      isOpen: false,
      isClosingSoon: false,
      status: 'CLOSED_CUTOFF',
      minsToClose,
      openTimeLabel: openLabel,
      closeTimeLabel: closeLabel,
      message: `Hotel is closed for new orders (last orders closed at ${cutoffLabel}, ${cutoffWindow} min before ${closeLabel} closing).`,
    };
  }

  if (alertWindow > 0 && minsToClose <= alertWindow) {
    return {
      hasHours: true,
      isOpen: true,
      isClosingSoon: true,
      status: 'CLOSING_SOON',
      minsToClose,
      openTimeLabel: openLabel,
      closeTimeLabel: closeLabel,
      message: `Hurry! Hotel closes soon at ${closeLabel} (${minsToClose} min remaining).`,
    };
  }

  return {
    hasHours: true,
    isOpen: true,
    isClosingSoon: false,
    status: 'OPEN',
    minsToClose,
    openTimeLabel: openLabel,
    closeTimeLabel: closeLabel,
    message: null,
  };
}

function toPublicHotelSummary(hotel) {
  const timingState = evaluateHotelTimingStatus(hotel);
  return {
    id: hotel.id,
    name: hotel.name,
    slug: hotel.slug,
    currency: hotel.currency,
    taxRate: String(hotel.taxRate),
    ownerName: hotel.ownerName ?? null,
    ownerMobile: hotel.ownerMobile ?? null,
    contactEmail: hotel.email ?? null,
    contactPhone: hotel.phone ?? hotel.ownerMobile ?? null,
    address: hotel.address ?? null,
    city: hotel.city ?? null,
    state: hotel.state ?? null,
    country: hotel.country ?? null,
    postalCode: hotel.postalCode ?? null,
    logoUrl: hotel.logoUrl ?? null,
    coverImageUrl: hotel.coverImageUrl ?? null,
    images:
      Array.isArray(hotel.images) && hotel.images.length > 0
        ? hotel.images
        : [],
    category: hotel.category ?? null,
    paymentMode: hotel.paymentMode ?? 'DIRECT_UPI',
    upiId: hotel.upiId ?? null,
    upiPayeeName: hotel.upiPayeeName ?? null,
    googleReviewUrl: hotel.googleReviewUrl ?? null,
    gstEnabled: Boolean(hotel.gstEnabled),
    gstPercentage: String(hotel.gstPercentage ?? '5.00'),
    platformFeeEnabled: Boolean(hotel.platformFeeEnabled),
    platformFeeAmount: String(hotel.platformFeeAmount ?? '0.00'),
    openTime: hotel.openTime ?? null,
    closeTime: hotel.closeTime ?? null,
    closingAlertMinutes: Number(hotel.closingAlertMinutes ?? 30),
    lastOrderCutoffMinutes: Number(hotel.lastOrderCutoffMinutes ?? 0),
    requireCustomerLocation: Boolean(hotel.requireCustomerLocation),
    orderRadiusMeters: Number(hotel.orderRadiusMeters ?? 200),
    hasHotelLocation: hotel.latitude != null && hotel.longitude != null,
    timingState,
    termsAndConditions: hotel.termsAndConditions ?? null,
    privacyPolicy: hotel.privacyPolicy ?? null,
  };
}

function calculateDistanceMeters(lat1, lng1, lat2, lng2) {
  const toRad = (deg) => (deg * Math.PI) / 180;
  const R = 6371000;
  const dLat = toRad(lat2 - lat1);
  const dLng = toRad(lng2 - lng1);
  const a =
    Math.sin(dLat / 2) * Math.sin(dLat / 2) +
    Math.cos(toRad(lat1)) *
      Math.cos(toRad(lat2)) *
      Math.sin(dLng / 2) *
      Math.sin(dLng / 2);
  const c = 2 * Math.atan2(Math.sqrt(a), Math.sqrt(1 - a));
  return R * c;
}

function generateOrderNumber() {
  const datePart = new Date().toISOString().slice(2, 10).replace(/-/g, '');
  const randPart = crypto.randomBytes(3).toString('hex').toUpperCase();
  return `ORD-${datePart}-${randPart}`;
}

class CustomerService {
  constructor(repo = customerRepository) {
    this.repo = repo;
  }

  async getPublicMenuByQrToken(publicToken, query = {}) {
    const qr = await this.repo.findActiveQrByToken(publicToken);
    if (!qr || !qr.hotel || !qr.table) {
      throw new NotFoundError('Invalid or inactive QR code');
    }

    const menuOptions =
      query.limit !== undefined
        ? { page: query.page || 1, limit: query.limit }
        : {};

    const [menu, faqs] = await Promise.all([
      this.repo.findPublicMenuByHotel(qr.hotel.id, menuOptions),
      HotelFaq.findAll({
        where: { hotelId: qr.hotel.id, isActive: true },
        order: [
          ['sortOrder', 'ASC'],
          ['createdAt', 'ASC'],
        ],
      }),
    ]);

    return {
      hotel: toPublicHotelSummary(qr.hotel),
      table: {
        id: qr.table.id,
        tableNumber: qr.table.tableNumber,
        capacity: qr.table.capacity,
      },
      categories: menu.categories,
      products: menu.products.map(toPublicProductDto),
      productsPagination: menu.pagination,
      faqs,
    };
  }

  async getPublicMenuByHotelSlug(slug, query = {}) {
    const hotel = await this.repo.findActiveHotelBySlug(slug);
    if (!hotel) {
      throw new NotFoundError('Hotel not found or unavailable');
    }

    const menuOptions =
      query.limit !== undefined
        ? { page: query.page || 1, limit: query.limit }
        : {};

    const [menu, faqs] = await Promise.all([
      this.repo.findPublicMenuByHotel(hotel.id, menuOptions),
      HotelFaq.findAll({
        where: { hotelId: hotel.id, isActive: true },
        order: [
          ['sortOrder', 'ASC'],
          ['createdAt', 'ASC'],
        ],
      }),
    ]);

    return {
      hotel: toPublicHotelSummary(hotel),
      categories: menu.categories,
      products: menu.products.map(toPublicProductDto),
      productsPagination: menu.pagination,
      faqs,
    };
  }

  async searchPublicProducts(hotelId, query = {}) {
    const result = await this.repo.searchPublicProductsByHotel(hotelId, {
      q: typeof query.q === 'string' ? query.q : '',
      categoryId:
        typeof query.categoryId === 'string' ? query.categoryId : '',
      dietary: typeof query.dietary === 'string' ? query.dietary : '',
      sort: typeof query.sort === 'string' ? query.sort : '',
      page: query.page ?? 1,
      limit: query.limit ?? 12,
    });
    return {
      products: result.products.map(toPublicProductDto),
      pagination: result.pagination,
    };
  }

  async placeOrder(input, authenticatedUser) {
    const rawPhone = input.customerPhone ?? input.guestPhone;
    const rawName = input.customerName ?? input.guestName;
    const normalizedPhone = normalizePhone(rawPhone);
    const guestName = rawName?.trim() || null;

    if (!authenticatedUser) {
      if (!guestName || !normalizedPhone) {
        throw new BadRequestError(
          'customerName and customerPhone are required for guest checkout',
        );
      }
    }

    let hotel = null;
    let tableId = null;
    let tableNumber = null;
    let defaultWaiterId = null;
    let defaultWaiterUserId = null;

    if (input.qrToken) {
      const qr = await this.repo.findActiveQrByToken(input.qrToken);
      if (!qr || !qr.hotel || !qr.table) {
        throw new NotFoundError('Invalid or inactive QR code');
      }
      hotel = qr.hotel;
      tableId = qr.table.id;
      tableNumber = qr.table.tableNumber ?? null;
      if (qr.table.defaultWaiterId && !input.isTakeaway) {
        const candidateWaiter = await Waiter.findOne({
          where: {
            id: qr.table.defaultWaiterId,
            hotelId: hotel.id,
            isActive: true,
            isOnline: true,
          },
          attributes: ['id', 'userId'],
        });
        if (candidateWaiter) {
          defaultWaiterId = candidateWaiter.id;
          defaultWaiterUserId = candidateWaiter.userId ?? null;
        }
      }
    } else if (input.hotelSlug) {
      hotel = await this.repo.findActiveHotelBySlug(input.hotelSlug);
      if (!hotel) {
        throw new NotFoundError('Hotel not found or unavailable');
      }
    }

    const timing = evaluateHotelTimingStatus(hotel);
    if (timing.hasHours && !timing.isOpen) {
      throw new BadRequestError(
        timing.message || 'Hotel is currently closed and not accepting new orders',
      );
    }

    if (
      hotel.requireCustomerLocation &&
      hotel.latitude != null &&
      hotel.longitude != null
    ) {
      const custLat = Number(input.customerLat);
      const custLng = Number(input.customerLng);
      if (
        input.customerLat == null ||
        input.customerLng == null ||
        !Number.isFinite(custLat) ||
        !Number.isFinite(custLng)
      ) {
        throw new BadRequestError(
          'Location permission is required by this hotel to place an order. Please enable GPS/Location and try again.',
        );
      }
      const radiusMeters = Number(hotel.orderRadiusMeters || 200);
      const distMeters = calculateDistanceMeters(
        Number(hotel.latitude),
        Number(hotel.longitude),
        custLat,
        custLng,
      );
      if (distMeters > radiusMeters) {
        const distLabel =
          distMeters >= 1000
            ? `${(distMeters / 1000).toFixed(2)} km`
            : `${Math.round(distMeters)} m`;
        const radLabel =
          radiusMeters >= 1000
            ? `${(radiusMeters / 1000).toFixed(1)} km`
            : `${radiusMeters} m`;
        throw new BadRequestError(
          `You are ${distLabel} away from ${hotel.name}. Orders are only allowed within ${radLabel} of the hotel.`,
        );
      }
    }

    const created = await sequelize.transaction(async (transaction) => {
      const productIds = [...new Set(input.items.map((i) => i.productId))];
      const products = await this.repo.findProductsForOrder(
        hotel.id,
        productIds,
        transaction,
      );

      const productMap = new Map(products.map((p) => [p.id, p]));

      let subtotalCents = 0;
      let maxItemPrepMins = 0;
      const itemsToInsert = [];
      const stockUpdates = [];

      for (const reqItem of input.items) {
        const product = productMap.get(reqItem.productId);
        if (!product) {
          throw new BadRequestError(
            `Product ${reqItem.productId} is unavailable or out of stock`,
          );
        }
        const itemPrep = Number(product.preparationTimeMins || 8);
        if (itemPrep > maxItemPrepMins) maxItemPrepMins = itemPrep;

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
          product.stockQuantity = nextStock;
          product.isOutOfStock = nextOutOfStock;
          await Product.update(
            { stockQuantity: nextStock, isOutOfStock: nextOutOfStock },
            { where: { id: product.id }, transaction },
          );
          stockUpdates.push({
            productId: product.id,
            hotelId: hotel.id,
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
          hotelId: hotel.id,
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

      let couponCode = null;
      let discountCents = 0;
      if (input.couponCode && String(input.couponCode).trim()) {
        const { couponService } = require('../../coupons/coupon.service');
        const applied = await couponService.validateAndComputeDiscount(
          hotel.id,
          input.couponCode,
          subtotalCents,
          transaction,
        );
        couponCode = applied.coupon.code;
        discountCents = applied.discountCents;
      }

      const taxableCents = Math.max(0, subtotalCents - discountCents);
      const gstEnabled = Boolean(hotel.gstEnabled);
      const taxRatePercent = gstEnabled
        ? Number(hotel.gstPercentage || 0)
        : Number(hotel.taxRate || 0);
      const taxCents = Math.round((taxableCents * taxRatePercent) / 100);
      const platformFeeCents = hotel.platformFeeEnabled
        ? Math.round(Number(hotel.platformFeeAmount || 0) * 100)
        : 0;
      const tipCents = Math.max(0, Math.round(Number(input.tipAmount || 0) * 100));
      const totalCents = taxableCents + taxCents + platformFeeCents + tipCents;

      const orderNumber = generateOrderNumber();

      const distinctCount = productIds.length;
      const basePrepMins =
        (maxItemPrepMins > 0 ? maxItemPrepMins : 8) +
        (distinctCount > 1 ? Math.min(8, (distinctCount - 1) * 2) : 0);
      const estimatedReadyAt = new Date(Date.now() + basePrepMins * 60000);

      const result = await this.repo.createOrderWithItems(
        {
          hotelId: hotel.id,
          tableId,
          waiterId: input.isTakeaway ? null : defaultWaiterId,
          isTakeaway: Boolean(input.isTakeaway),
          customerId:
            authenticatedUser?.role === UserRole.CUSTOMER
              ? authenticatedUser.id
              : null,
          customerName: guestName,
          customerPhone: normalizedPhone,
          orderNumber,
          status: OrderStatus.PENDING,
          subtotalAmount: (subtotalCents / 100).toFixed(2),
          couponCode,
          discountAmount: (discountCents / 100).toFixed(2),
          taxAmount: (taxCents / 100).toFixed(2),
          platformFeeAmount: (platformFeeCents / 100).toFixed(2),
          tipAmount: (tipCents / 100).toFixed(2),
          totalAmount: (totalCents / 100).toFixed(2),
          notes: input.notes ?? null,
          estimatedPrepMinutes: basePrepMins,
          extraPrepMinutes: 0,
          estimatedReadyAt,
        },
        itemsToInsert,
        transaction,
      );

      await Hotel.update(
        { lastActivityAt: new Date() },
        { where: { id: hotel.id }, transaction },
      );

      return {
        ...result,
        stockUpdates,
      };
    });

    const hasStarter = created.items.some((i) => i.mealCourse === 'STARTER');
    const hasMain = created.items.some((i) => i.mealCourse !== 'STARTER');
    const courseLabel =
      hasStarter && hasMain
        ? 'Starter and Lunch'
        : hasStarter
          ? 'Starter'
          : 'Lunch';
    const itemsSummary = created.items
      .map((i) => `${i.quantity} ${i.productName}`)
      .join(', ');
    const tableVoice = tableNumber ? `Table ${tableNumber}` : 'Takeaway Counter';
    const voiceAnnouncement = `You have a new ${courseLabel} order for ${tableVoice}: ${itemsSummary}.`;

    await notificationService.notifyNewOrder({
      hotelId: hotel.id,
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
      tableNumber: tableNumber ?? null,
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
        hotelId: hotel.id,
        hotelName: hotel.name,
        orderNumber: created.order.orderNumber,
        tableNumber: tableNumber ?? null,
        waiterId: created.order.waiterId ?? null,
        waiterUserId: defaultWaiterUserId,
        courseLabel,
        itemsSummary,
        voiceAnnouncement,
        status: created.order.status,
        totalAmount: created.order.totalAmount,
        createdAt: created.order.createdAt,
      };
      io.to(`hotel:${hotel.id}`).emit('order:created', orderEventPayload);
      io.to(`hotel:${hotel.id}`).emit('kot:print', kotData);
      io.to('admin:global').emit('order:created', orderEventPayload);
      void emitHotelPendingCount(hotel.id);
      for (const su of created.stockUpdates || []) {
        io.to(`hotel:${hotel.id}`).emit('product:stock_updated', su);
        io.to(`hotel:${hotel.id}:public`).emit('product:stock_updated', su);
        io.to('admin:global').emit('product:stock_updated', su);
      }
    }

    if (hotel.autoPrintKot && hotel.kitchenPrinterIp) {
      kotPrinterService
        .sendToNetworkPrinter({
          host: hotel.kitchenPrinterIp,
          port: hotel.kitchenPrinterPort || 9100,
          kotData,
        })
        .catch(() => {});
    }

    return {
      order: created.order,
      items: created.items,
    };
  }

  async trackOrder(orderId, authenticatedUser, orderNumber) {
    const order = await this.repo.findOrderById(orderId);
    if (!order) {
      throw new NotFoundError('Order not found');
    }

    if (!authenticatedUser) {
      if (!orderNumber || order.orderNumber !== orderNumber) {
        throw new ForbiddenError(
          'Valid orderNumber is required to track a guest order',
        );
      }
    } else if (
      authenticatedUser.role === UserRole.CUSTOMER &&
      order.customerId &&
      order.customerId !== authenticatedUser.id
    ) {
      throw new ForbiddenError('Cannot access another customer order');
    } else if (
      authenticatedUser.role === UserRole.HOTEL_VENDOR &&
      order.hotelId !== authenticatedUser.hotelId
    ) {
      throw new ForbiddenError('Cross-tenant access denied');
    }

    const ratings = await this.repo.findRatingsForOrder(order.id);
    const productRatings = {};
    for (const r of ratings) {
      productRatings[r.productId] = Number(r.rating);
    }

    const plain = typeof order.toJSON === 'function' ? order.toJSON() : order;
    return {
      ...plain,
      productRatings,
    };
  }

  async rateOrderProduct(orderId, input, authenticatedUser) {
    const order = await this.repo.findOrderById(orderId);
    if (!order) {
      throw new NotFoundError('Order not found');
    }

    if (authenticatedUser) {
      if (
        authenticatedUser.role === UserRole.CUSTOMER &&
        order.customerId &&
        order.customerId !== authenticatedUser.id
      ) {
        throw new ForbiddenError('Cannot rate items for another customer order');
      }
    } else if (!input.orderNumber || order.orderNumber !== input.orderNumber) {
      throw new ForbiddenError(
        'Valid orderNumber is required to rate a guest order',
      );
    }

    const ratableStatuses = [
      OrderStatus.SERVED,
      OrderStatus.PAYMENT_PENDING,
      OrderStatus.PAID,
    ];
    if (!ratableStatuses.includes(order.status)) {
      throw new BadRequestError(
        'Products can only be rated after the order has been served or paid',
      );
    }

    return sequelize.transaction(async (transaction) => {
      const orderItem = await this.repo.findOrderItem(
        order.id,
        input.productId,
        transaction,
      );
      if (!orderItem) {
        throw new BadRequestError(
          'This product was not part of the specified order',
        );
      }

      const existing = await this.repo.findExistingRating(
        order.id,
        input.productId,
        transaction,
      );
      if (existing) {
        throw new ConflictError('You have already rated this product for this order');
      }

      const created = await this.repo.createRating(
        {
          hotelId: order.hotelId,
          productId: input.productId,
          orderId: order.id,
          customerId: authenticatedUser?.id ?? order.customerId ?? null,
          rating: input.rating,
          review: input.review ?? null,
          isVisible: true,
        },
        transaction,
      );

      const stats = await this.repo.recomputeProductRatingStats(
        input.productId,
        transaction,
      );

      return { rating: created, productStats: stats };
    });
  }

  async getPublicProductRatings(productId) {
    const product = await this.repo.findPublicProductById(productId);
    if (!product) {
      throw new NotFoundError('Product not found');
    }

    if (!product.showRatings) {
      return {
        ratingsHidden: true,
        averageRating: null,
        ratingCount: null,
        items: [],
      };
    }

    const items = await this.repo.findVisibleRatingsForProduct(productId);
    return {
      ratingsHidden: false,
      averageRating: String(product.averageRating || '0.00'),
      ratingCount: Number(product.ratingCount || 0),
      items,
    };
  }

  async getCustomerOrderHistory(customerId, query) {
    const user = await User.findByPk(customerId);
    const normalizedPhone = normalizePhone(user?.phone);

    const { rows, count } = await this.repo.findCustomerOrderHistory(
      customerId,
      normalizedPhone,
      { page: query.page, limit: query.limit },
    );

    return {
      items: rows,
      meta: buildPaginationMeta(query.page, query.limit, count),
    };
  }

  async _recalculateAndSaveOrder(order, hotel, { tipAmountOverride }, transaction) {
    const items = await OrderItem.findAll({
      where: { orderId: order.id },
      transaction,
    });
    let subtotalCents = 0;
    for (const item of items) {
      subtotalCents += Math.round(Number(item.lineTotal || 0) * 100);
    }

    let discountCents = 0;
    if (order.couponCode && String(order.couponCode).trim()) {
      try {
        const { couponService } = require('../../coupons/coupon.service');
        const applied = await couponService.validateAndComputeDiscount(
          hotel.id,
          order.couponCode,
          subtotalCents,
          transaction,
        );
        discountCents = applied.discountCents;
      } catch {
        discountCents = Math.round(Number(order.discountAmount || 0) * 100);
      }
    }

    const taxableCents = Math.max(0, subtotalCents - discountCents);
    const gstEnabled = Boolean(hotel.gstEnabled);
    const taxRatePercent = gstEnabled
      ? Number(hotel.gstPercentage || 0)
      : Number(hotel.taxRate || 0);
    const taxCents = Math.round((taxableCents * taxRatePercent) / 100);
    const platformFeeCents = hotel.platformFeeEnabled
      ? Math.round(Number(hotel.platformFeeAmount || 0) * 100)
      : 0;
    const tipCents =
      tipAmountOverride !== undefined
        ? Math.max(0, Math.round(Number(tipAmountOverride || 0) * 100))
        : Math.max(0, Math.round(Number(order.tipAmount || 0) * 100));
    const totalCents = taxableCents + taxCents + platformFeeCents + tipCents;

    await order.update(
      {
        subtotalAmount: (subtotalCents / 100).toFixed(2),
        discountAmount: (discountCents / 100).toFixed(2),
        taxAmount: (taxCents / 100).toFixed(2),
        platformFeeAmount: (platformFeeCents / 100).toFixed(2),
        tipAmount: (tipCents / 100).toFixed(2),
        totalAmount: (totalCents / 100).toFixed(2),
      },
      { transaction },
    );
  }

  async appendItemsToOrder(orderId, input, { hotelId = null, isVendor = false } = {}) {
    const outcome = await sequelize.transaction(async (transaction) => {
      const where = hotelId ? { id: orderId, hotelId } : { id: orderId };
      const order = await Order.findOne({
        where,
        include: [
          { model: Hotel, as: 'hotel' },
          { model: DiningTable, as: 'table' },
        ],
        transaction,
      });

      if (!order || !order.hotel) {
        throw new NotFoundError('Order not found');
      }
      if (
        [OrderStatus.PAID, OrderStatus.CANCELLED, OrderStatus.REJECTED].includes(
          order.status,
        )
      ) {
        throw new BadRequestError(
          `Cannot add items to an order with status ${order.status}`,
        );
      }

      const hotel = order.hotel;
      const productIds = [...new Set(input.items.map((i) => i.productId))];
      const products = await this.repo.findProductsForOrder(
        hotel.id,
        productIds,
        transaction,
      );
      const productMap = new Map(products.map((p) => [p.id, p]));

      const existingItems = await OrderItem.findAll({
        where: { orderId: order.id },
        transaction,
      });
      const stockUpdates = [];
      const addedItemsSummary = [];

      for (const reqItem of input.items) {
        const product = productMap.get(reqItem.productId);
        if (!product) {
          throw new BadRequestError(
            `Product ${reqItem.productId} is unavailable or out of stock`,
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
          product.stockQuantity = nextStock;
          product.isOutOfStock = nextOutOfStock;
          await Product.update(
            { stockQuantity: nextStock, isOutOfStock: nextOutOfStock },
            { where: { id: product.id }, transaction },
          );
          stockUpdates.push({
            productId: product.id,
            hotelId: hotel.id,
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

        const cleanNote = reqItem.cookingNote ? String(reqItem.cookingNote).trim() : null;
        const matchedExisting = existingItems.find(
          (ei) =>
            ei.productId === product.id &&
            (ei.selectedVariant?.name || null) ===
              (selectedVariant?.name || null) &&
            (ei.specialInstructions || null) === (cleanNote || null),
        );

        if (matchedExisting) {
          const newQty = Number(matchedExisting.quantity) + reqItem.quantity;
          const newLineTotal = ((unitCents * newQty) / 100).toFixed(2);
          await matchedExisting.update(
            {
              quantity: newQty,
              unitPrice: (unitCents / 100).toFixed(2),
              lineTotal: newLineTotal,
            },
            { transaction },
          );
        } else {
          const lineTotalCents = unitCents * reqItem.quantity;
          await OrderItem.create(
            {
              orderId: order.id,
              hotelId: hotel.id,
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
              selectedAddons: [],
            },
            { transaction },
          );
        }

        addedItemsSummary.push({
          productName: selectedVariant?.name
            ? `${product.name} (${selectedVariant.name})`
            : product.name,
          quantity: reqItem.quantity,
        });
      }

      if (
        !isVendor &&
        (order.status === OrderStatus.READY || order.status === OrderStatus.SERVED)
      ) {
        await order.update({ status: OrderStatus.PENDING }, { transaction });
      }

      await this._recalculateAndSaveOrder(
        order,
        hotel,
        { tipAmountOverride: input.tipAmount },
        transaction,
      );

      await Hotel.update(
        { lastActivityAt: new Date() },
        { where: { id: hotel.id }, transaction },
      );

      const refreshed = await Order.findByPk(order.id, {
        include: [
          { model: OrderItem, as: 'items' },
          { model: DiningTable, as: 'table' },
        ],
        transaction,
      });

      return { order: refreshed, hotel, stockUpdates, addedItemsSummary };
    });

    const io = getSocketIO();
    if (io) {
      const payload = {
        orderId: outcome.order.id,
        hotelId: outcome.hotel.id,
        orderNumber: outcome.order.orderNumber,
        status: outcome.order.status,
        order: outcome.order,
        addedItems: outcome.addedItemsSummary,
      };
      io.to(`hotel:${outcome.hotel.id}`).emit('order:updated', payload);
      io.to(`order:${outcome.order.id}`).emit('order:updated', payload);
      for (const su of outcome.stockUpdates) {
        io.to(`hotel:${outcome.hotel.id}`).emit('product:stock_updated', su);
        io.to(`hotel:${outcome.hotel.id}:public`).emit(
          'product:stock_updated',
          su,
        );
      }
    }

    return outcome.order;
  }

  async updateOrderTip(orderId, tipAmount) {
    const updated = await sequelize.transaction(async (transaction) => {
      const order = await Order.findByPk(orderId, {
        include: [{ model: Hotel, as: 'hotel' }],
        transaction,
      });
      if (!order || !order.hotel) {
        throw new NotFoundError('Order not found');
      }
      if (
        [OrderStatus.PAID, OrderStatus.CANCELLED, OrderStatus.REJECTED].includes(
          order.status,
        )
      ) {
        throw new BadRequestError('Cannot update tip on a closed order');
      }

      await this._recalculateAndSaveOrder(
        order,
        order.hotel,
        { tipAmountOverride: tipAmount },
        transaction,
      );

      return Order.findByPk(order.id, {
        include: [
          { model: OrderItem, as: 'items' },
          { model: DiningTable, as: 'table' },
        ],
        transaction,
      });
    });

    const io = getSocketIO();
    if (io) {
      const payload = {
        orderId: updated.id,
        hotelId: updated.hotelId,
        orderNumber: updated.orderNumber,
        status: updated.status,
        order: updated,
      };
      io.to(`hotel:${updated.hotelId}`).emit('order:updated', payload);
      io.to(`order:${updated.id}`).emit('order:updated', payload);
    }

    return updated;
  }

  async getUpsellSuggestions(hotelId, excludeProductIds = []) {
    const { Product } = require('../../../database/models');
    const cleanExclude = Array.isArray(excludeProductIds)
      ? excludeProductIds.filter(Boolean)
      : [];
    const where = {
      hotelId,
      isAvailable: true,
      isOutOfStock: false,
      ...(cleanExclude.length > 0 ? { id: { [Op.notIn]: cleanExclude } } : {}),
    };

    const candidates = await Product.findAll({
      where,
      order: [
        ['ratingCount', 'DESC'],
        ['averageRating', 'DESC'],
        ['price', 'ASC'],
      ],
      limit: 12,
    });

    const preferredKeywords = [
      'roti',
      'naan',
      'bhakri',
      'rice',
      'jeera',
      'papad',
      'raita',
      'lassi',
      'chaas',
      'tea',
      'chai',
      'coffee',
      'water',
      'gulab',
      'sweet',
      'salad',
    ];
    candidates.sort((a, b) => {
      const aHit = preferredKeywords.some((k) =>
        String(a.name || '').toLowerCase().includes(k),
      );
      const bHit = preferredKeywords.some((k) =>
        String(b.name || '').toLowerCase().includes(k),
      );
      if (aHit !== bHit) return aHit ? -1 : 1;
      return Number(b.ratingCount || 0) - Number(a.ratingCount || 0);
    });

    return candidates.slice(0, 4).map(toPublicProductDto);
  }
}

const customerService = new CustomerService();

module.exports = {
  CustomerService,
  customerService,
  toPublicProductDto,
};
