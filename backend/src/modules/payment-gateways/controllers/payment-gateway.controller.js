const { sendSuccess } = require('../../../core/utils/response');
const { paymentGatewayService } = require('../services/payment-gateway.service');

class PaymentGatewayController {
  async getHotelConfigs(req, res, next) {
    try {
      const configs = await paymentGatewayService.getHotelGatewayConfigs(
        String(req.params.id),
      );
      sendSuccess(res, configs, 'Hotel payment gateway configurations retrieved');
    } catch (error) {
      next(error);
    }
  }

  async upsertHotelConfig(req, res, next) {
    try {
      const config = await paymentGatewayService.upsertHotelGatewayConfig(
        String(req.params.id),
        req.body,
        {
          adminUserId: req.user?.id,
          ipAddress: req.ip,
          requestId: req.requestId,
        },
      );
      sendSuccess(res, config, 'Payment gateway configuration saved securely');
    } catch (error) {
      next(error);
    }
  }
}

const paymentGatewayController = new PaymentGatewayController();

module.exports = {
  PaymentGatewayController,
  paymentGatewayController,
};
