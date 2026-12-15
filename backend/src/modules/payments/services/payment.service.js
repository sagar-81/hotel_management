const crypto = require('crypto');
const {
  OrderStatus,
  PaymentMethod,
  PaymentProvider,
  PaymentStatus,
  TransactionType,
} = require('../../../core/constants/roles');
const {
  BadRequestError,
  ForbiddenError,
  NotFoundError,
} = require('../../../core/errors/AppError');
const { decryptSecret } = require('../../../core/utils/encryption');
const { buildPaginationMeta } = require('../../../core/utils/response');
const { sequelize } = require('../../../database/models');
const {
  razorpayProvider,
} = require('../../payment-gateways/providers/razorpay.provider');
const { notificationService } = require('../../notifications/services/notification.service');
const { getSocketIO, emitHotelPendingCount } = require('../../../realtime/socket');
const { paymentRepository } = require('../repositories/payment.repository');

function generateReceiptNumber() {
  const datePart = new Date().toISOString().slice(2, 10).replace(/-/g, '');
  const randPart = crypto.randomBytes(3).toString('hex').toUpperCase();
  return `RCPT-${datePart}-${randPart}`;
}

class PaymentService {
  constructor(repo = paymentRepository) {
    this.repo = repo;
  }

  async initiateOrderPayment(input, authenticatedUser) {
    const existing = await this.repo.findByIdempotencyKey(input.idempotencyKey);
    if (existing) {
      return { transaction: existing, idempotentReplay: true };
    }

    const order = await this.repo.findOrderWithHotel(input.orderId);
    if (!order || !order.hotel) {
      throw new NotFoundError('Order not found');
    }

    if (
      authenticatedUser &&
      order.customerId &&
      order.customerId !== authenticatedUser.id
    ) {
      throw new ForbiddenError('Cannot initiate payment for another customer order');
    }

    if (order.status === OrderStatus.PAID) {
      throw new BadRequestError('Order is already paid');
    }
    if (
      order.status === OrderStatus.CANCELLED ||
      order.status === OrderStatus.REJECTED
    ) {
      throw new BadRequestError('Cannot pay for a cancelled or rejected order');
    }

    let gatewayOrderId = null;
    let gatewayKeyId = null;

    if (input.paymentMethod === PaymentMethod.ONLINE_RAZORPAY) {
      const gwConfig = await this.repo.findGatewayConfig(
        order.hotelId,
        PaymentProvider.RAZORPAY,
      );
      if (!gwConfig || !gwConfig.isEnabled || !gwConfig.keyId || !gwConfig.keySecretEncrypted) {
        throw new BadRequestError(
          'Online Razorpay payment is not configured or enabled for this hotel',
        );
      }
      gatewayOrderId = `order_${crypto.randomBytes(10).toString('hex')}`;
      gatewayKeyId = gwConfig.keyId;
    }

    const createdTx = await sequelize.transaction(async (transaction) => {
      const tx = await this.repo.createTransaction(
        {
          hotelId: order.hotelId,
          orderId: order.id,
          transactionType: TransactionType.ORDER_PAYMENT,
          gateway:
            input.paymentMethod === PaymentMethod.ONLINE_RAZORPAY
              ? PaymentProvider.RAZORPAY
              : 'CASH',
          paymentMethod: input.paymentMethod,
          amount: order.totalAmount,
          taxAmount: order.taxAmount,
          currency: order.hotel.currency || 'INR',
          status: PaymentStatus.PENDING,
          idempotencyKey: input.idempotencyKey,
          gatewayOrderId,
        },
        transaction,
      );

      if (order.status === OrderStatus.SERVED) {
        await order.update({ status: OrderStatus.PAYMENT_PENDING }, { transaction });
      }

      return tx;
    });

    return {
      transaction: createdTx,
      razorpay: gatewayKeyId
        ? { keyId: gatewayKeyId, gatewayOrderId }
        : undefined,
      idempotentReplay: false,
    };
  }

  async verifyRazorpayPayment(input) {
    const tx = await this.repo.findById(input.transactionId);
    if (!tx) {
      throw new NotFoundError('Payment transaction not found');
    }

    if (tx.status === PaymentStatus.SUCCESS) {
      const receipt = await this.repo.findReceiptByOrderId(tx.orderId);
      return { transaction: tx, receipt, idempotentReplay: true };
    }

    if (tx.paymentMethod !== PaymentMethod.ONLINE_RAZORPAY) {
      throw new BadRequestError('Transaction is not an online Razorpay payment');
    }

    const gwConfig = await this.repo.findGatewayConfig(
      tx.hotelId,
      PaymentProvider.RAZORPAY,
    );
    if (!gwConfig || !gwConfig.keySecretEncrypted) {
      throw new BadRequestError('Razorpay credentials are not configured');
    }

    const keySecret = decryptSecret(gwConfig.keySecretEncrypted);
    const isValid = razorpayProvider.verifyPaymentSignature({
      orderId: input.gatewayOrderId,
      paymentId: input.gatewayPaymentId,
      signature: input.signature,
      keySecret,
    });

    if (!isValid) {
      await this.repo.updateTransaction(tx, {
        status: PaymentStatus.FAILED,
        failureReason: 'Razorpay signature verification failed',
      });
      throw new BadRequestError('Invalid payment signature');
    }

    const result = await sequelize.transaction(async (transaction) => {
      const updatedTx = await this.repo.updateTransaction(
        tx,
        {
          status: PaymentStatus.SUCCESS,
          gatewayOrderId: input.gatewayOrderId,
          gatewayPaymentId: input.gatewayPaymentId,
          gatewaySignatureVerified: true,
        },
        transaction,
      );

      const order = await this.repo.findOrderWithHotel(tx.orderId, transaction);
      if (order) {
        await order.update({ status: OrderStatus.PAID }, { transaction });
      }

      const receipt = await this.ensureReceiptForOrder(order, updatedTx, transaction);

      await notificationService.notifyPaymentReceived({
        hotelId: tx.hotelId,
        orderId: tx.orderId,
        orderNumber: order?.orderNumber,
        amount: tx.amount,
        currency: tx.currency,
        paymentMethod: tx.paymentMethod,
        transaction,
      });

      return { transaction: updatedTx, receipt, idempotentReplay: false, order };
    });

    const io = getSocketIO();
    if (io && result.order) {
      const payload = {
        orderId: result.order.id,
        hotelId: tx.hotelId,
        orderNumber: result.order.orderNumber,
        status: OrderStatus.PAID,
        updatedAt: new Date().toISOString(),
      };
      io.to(`hotel:${tx.hotelId}`).emit('order:status_updated', payload);
      io.to(`order:${result.order.id}`).emit('order:status_updated', payload);
      void emitHotelPendingCount(tx.hotelId);
    }

    return {
      transaction: result.transaction,
      receipt: result.receipt,
      idempotentReplay: false,
    };
  }

  async recordVendorCashPayment(hotelId, vendorUserId, input) {
    const existing = await this.repo.findByIdempotencyKey(input.idempotencyKey);
    if (existing) {
      const receipt = await this.repo.findReceiptByOrderId(existing.orderId);
      return { transaction: existing, receipt, idempotentReplay: true };
    }

    const order = await this.repo.findOrderWithHotel(input.orderId);
    if (!order || order.hotelId !== hotelId) {
      throw new NotFoundError('Order not found for this hotel');
    }

    if (order.status === OrderStatus.PAID) {
      throw new BadRequestError('Order is already paid');
    }

    const result = await sequelize.transaction(async (transaction) => {
      const tx = await this.repo.createTransaction(
        {
          hotelId,
          orderId: order.id,
          transactionType: TransactionType.ORDER_PAYMENT,
          gateway: 'CASH',
          paymentMethod: PaymentMethod.CASH,
          amount: order.totalAmount,
          taxAmount: order.taxAmount,
          currency: order.hotel?.currency || 'INR',
          status: PaymentStatus.SUCCESS,
          idempotencyKey: input.idempotencyKey,
          recordedBy: vendorUserId,
        },
        transaction,
      );

      await order.update({ status: OrderStatus.PAID }, { transaction });
      const receipt = await this.ensureReceiptForOrder(order, tx, transaction);

      await notificationService.notifyPaymentReceived({
        hotelId,
        orderId: order.id,
        orderNumber: order.orderNumber,
        amount: tx.amount,
        currency: tx.currency,
        paymentMethod: tx.paymentMethod,
        transaction,
      });

      return { transaction: tx, receipt, idempotentReplay: false };
    });

    const io = getSocketIO();
    if (io) {
      const payload = {
        orderId: order.id,
        hotelId,
        orderNumber: order.orderNumber,
        status: OrderStatus.PAID,
        updatedAt: new Date().toISOString(),
      };
      io.to(`hotel:${hotelId}`).emit('order:status_updated', payload);
      io.to(`order:${order.id}`).emit('order:status_updated', payload);
      void emitHotelPendingCount(hotelId);
    }

    return result;
  }

  async handleRazorpayWebhook(hotelId, rawBody, signature, payload) {
    const gwConfig = await this.repo.findGatewayConfig(
      hotelId,
      PaymentProvider.RAZORPAY,
    );
    if (!gwConfig || !gwConfig.webhookSecretEncrypted) {
      throw new BadRequestError('Webhook secret is not configured for this hotel');
    }

    const webhookSecret = decryptSecret(gwConfig.webhookSecretEncrypted);
    const signatureVerified = razorpayProvider.verifyWebhookSignature({
      rawBody,
      signature,
      webhookSecret,
    });

    if (!signatureVerified) {
      throw new BadRequestError('Invalid Razorpay webhook signature');
    }

    const eventId = payload.id || crypto.randomUUID();
    const existingEvent = await this.repo.findWebhookEventByEventId(eventId);
    if (existingEvent) {
      return { processed: true, duplicate: true };
    }

    await this.repo.createWebhookEvent({
      hotelId,
      provider: PaymentProvider.RAZORPAY,
      eventId,
      eventType: payload.event || 'unknown',
      signatureVerified: true,
      payload,
      processedAt: new Date(),
    });

    return { processed: true, duplicate: false };
  }

  async ensureReceiptForOrder(order, tx, transaction) {
    if (!order) {
      return null;
    }

    const existing = await this.repo.findReceiptByOrderId(order.id, transaction);
    if (existing) {
      return existing;
    }

    return this.repo.createReceipt(
      {
        hotelId: order.hotelId,
        orderId: order.id,
        paymentTransactionId: tx.id,
        receiptNumber: generateReceiptNumber(),
        subtotalAmount: order.subtotalAmount,
        taxAmount: order.taxAmount,
        totalAmount: order.totalAmount,
        currency: tx.currency,
        paymentMethod: tx.paymentMethod,
        issuedAt: new Date(),
      },
      transaction,
    );
  }

  async getOrderReceipt(orderId) {
    const receipt = await this.repo.findReceiptByOrderId(orderId);
    if (!receipt) {
      throw new NotFoundError('Receipt not found for this order');
    }
    return receipt;
  }

  async listVendorPayments(hotelId, query) {
    const { rows, count } = await this.repo.findAllByHotel(hotelId, {
      page: query.page,
      limit: query.limit,
      status: query.status,
    });

    return {
      items: rows,
      meta: buildPaginationMeta(query.page, query.limit, count),
    };
  }

  async listAdminTransactions(query) {
    const { rows, count } = await this.repo.findAllForAdmin({
      page: query.page,
      limit: query.limit,
      hotelId: query.hotelId,
      status: query.status,
      transactionType: query.transactionType,
      gateway: query.gateway,
    });

    return {
      items: rows,
      meta: buildPaginationMeta(query.page, query.limit, count),
    };
  }
}

const paymentService = new PaymentService();

module.exports = {
  PaymentService,
  paymentService,
};
