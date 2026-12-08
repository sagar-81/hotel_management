const { Router } = require('express');
const { z } = require('zod');
const { PaymentStatus } = require('../../../core/constants/roles');
const { validateRequest } = require('../../../core/middleware/validate.middleware');
const { paginationQuerySchema } = require('../../../core/validators/common.validator');
const { paymentController } = require('../controllers/payment.controller');
const { recordCashPaymentSchema } = require('../validators/payment.validator');

const router = Router();

const listVendorPaymentsQuerySchema = paginationQuerySchema.extend({
  status: z.nativeEnum(PaymentStatus).optional(),
});

router.get(
  '/',
  validateRequest({ query: listVendorPaymentsQuerySchema }),
  (req, res, next) => paymentController.listVendorPayments(req, res, next),
);

router.post(
  '/cash',
  validateRequest({ body: recordCashPaymentSchema }),
  (req, res, next) => paymentController.recordVendorCashPayment(req, res, next),
);

module.exports = { vendorPaymentRoutes: router };
