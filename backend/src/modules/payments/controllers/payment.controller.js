const { sendCreated, sendSuccess } = require('../../../core/utils/response');
const { paymentService } = require('../services/payment.service');

class PaymentController {
  async initiateCustomerPayment(req, res, next) {
    try {
      const result = await paymentService.initiateOrderPayment(
        req.body,
        req.user,
      );
      sendCreated(res, result, 'Payment initiated successfully');
    } catch (error) {
      next(error);
    }
  }

  async verifyRazorpayPayment(req, res, next) {
    try {
      const result = await paymentService.verifyRazorpayPayment(req.body);
      sendSuccess(res, result, 'Payment verified successfully');
    } catch (error) {
      next(error);
    }
  }

  async getOrderReceipt(req, res, next) {
    try {
      const receipt = await paymentService.getOrderReceipt(String(req.params.id));
      sendSuccess(res, receipt, 'Receipt retrieved successfully');
    } catch (error) {
      next(error);
    }
  }

  async recordVendorCashPayment(req, res, next) {
    try {
      const result = await paymentService.recordVendorCashPayment(
        req.tenantId,
        req.user?.id,
        req.body,
      );
      sendCreated(res, result, 'Cash payment recorded successfully');
    } catch (error) {
      next(error);
    }
  }

  async listVendorPayments(req, res, next) {
    try {
      const result = await paymentService.listVendorPayments(
        req.tenantId,
        req.query,
      );
      sendSuccess(
        res,
        result.items,
        'Vendor payments retrieved successfully',
        200,
        result.meta,
      );
    } catch (error) {
      next(error);
    }
  }

  async listAdminTransactions(req, res, next) {
    try {
      const result = await paymentService.listAdminTransactions(req.query);
      sendSuccess(
        res,
        result.items,
        'Platform transactions retrieved successfully',
        200,
        result.meta,
      );
    } catch (error) {
      next(error);
    }
  }

  async handleRazorpayWebhook(req, res, next) {
    try {
      const signature = req.header('X-Razorpay-Signature') || '';
      const rawBody = JSON.stringify(req.body || {});
      const result = await paymentService.handleRazorpayWebhook(
        String(req.params.hotelId),
        rawBody,
        signature,
        req.body,
      );
      sendSuccess(res, result, 'Webhook processed');
    } catch (error) {
      next(error);
    }
  }
}

const paymentController = new PaymentController();

module.exports = {
  PaymentController,
  paymentController,
};
