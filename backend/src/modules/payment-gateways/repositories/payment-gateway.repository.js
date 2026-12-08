const { HotelPaymentGatewayConfig } = require('../../../database/models');

class PaymentGatewayRepository {
  async findByHotelAndProvider(hotelId, provider) {
    return HotelPaymentGatewayConfig.findOne({
      where: { hotelId, provider },
    });
  }

  async findAllByHotel(hotelId) {
    return HotelPaymentGatewayConfig.findAll({
      where: { hotelId },
      order: [['provider', 'ASC']],
    });
  }

  async create(data) {
    return HotelPaymentGatewayConfig.create(data);
  }

  async update(config, data) {
    return config.update(data);
  }
}

const paymentGatewayRepository = new PaymentGatewayRepository();

module.exports = {
  PaymentGatewayRepository,
  paymentGatewayRepository,
};
