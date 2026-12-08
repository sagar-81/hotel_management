const {
  Hotel,
  HotelPaymentGatewayConfig,
  Order,
  PaymentTransaction,
  PaymentWebhookEvent,
  Receipt,
} = require('../../../database/models');

class PaymentRepository {
  async findByIdempotencyKey(idempotencyKey) {
    return PaymentTransaction.findOne({ where: { idempotencyKey } });
  }

  async findById(id) {
    return PaymentTransaction.findByPk(id);
  }

  async findByGatewayOrderId(gatewayOrderId) {
    return PaymentTransaction.findOne({ where: { gatewayOrderId } });
  }

  async findOrderWithHotel(orderId, transaction) {
    return Order.findByPk(orderId, {
      include: [{ model: Hotel, as: 'hotel' }],
      transaction,
    });
  }

  async findGatewayConfig(hotelId, provider) {
    return HotelPaymentGatewayConfig.findOne({
      where: { hotelId, provider },
    });
  }

  async createTransaction(data, transaction) {
    return PaymentTransaction.create(data, { transaction });
  }

  async updateTransaction(tx, data, transaction) {
    return tx.update(data, { transaction });
  }

  async findReceiptByOrderId(orderId, transaction) {
    return Receipt.findOne({ where: { orderId }, transaction });
  }

  async createReceipt(data, transaction) {
    return Receipt.create(data, { transaction });
  }

  async findWebhookEventByEventId(eventId) {
    return PaymentWebhookEvent.findOne({ where: { eventId } });
  }

  async createWebhookEvent(data, transaction) {
    return PaymentWebhookEvent.create(data, { transaction });
  }

  async findAllByHotel(hotelId, options) {
    const where = { hotelId };
    if (options.status) {
      where.status = options.status;
    }

    return PaymentTransaction.findAndCountAll({
      where,
      limit: options.limit,
      offset: (options.page - 1) * options.limit,
      order: [['createdAt', 'DESC']],
    });
  }

  async findAllForAdmin(options) {
    const where = {};
    if (options.hotelId) where.hotelId = options.hotelId;
    if (options.status) where.status = options.status;
    if (options.transactionType) where.transactionType = options.transactionType;
    if (options.gateway) where.gateway = options.gateway;

    return PaymentTransaction.findAndCountAll({
      where,
      include: [
        { model: Hotel, as: 'hotel', attributes: ['id', 'name', 'hotelCode'] },
      ],
      limit: options.limit,
      offset: (options.page - 1) * options.limit,
      order: [['createdAt', 'DESC']],
    });
  }
}

const paymentRepository = new PaymentRepository();

module.exports = {
  PaymentRepository,
  paymentRepository,
};
