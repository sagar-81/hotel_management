const { Router } = require('express');
const {
  authenticate,
  authorizeRoles,
  optionalAuthenticate,
} = require('../../../core/middleware/auth.middleware');
const { UserRole } = require('../../../core/constants/roles');
const { validateRequest } = require('../../../core/middleware/validate.middleware');
const {
  paginationQuerySchema,
  uuidParamSchema,
} = require('../../../core/validators/common.validator');
const { customerController } = require('../controllers/customer.controller');
const {
  appendOrderItemsSchema,
  placeCustomerOrderSchema,
  rateOrderProductSchema,
  trackOrderQuerySchema,
  updateOrderTipSchema,
} = require('../validators/customer.validator');
const { paymentController } = require('../../payments/controllers/payment.controller');
const {
  initiatePaymentSchema,
  verifyRazorpayPaymentSchema,
} = require('../../payments/validators/payment.validator');
const { supportController } = require('../../support/controllers/support.controller');
const {
  createSupportTicketSchema,
  sendSupportMessageSchema,
  submitFeedbackSchema,
} = require('../../support/validators/support.validator');

const router = Router();

router.get(
  '/orders',
  authenticate,
  authorizeRoles(UserRole.CUSTOMER),
  validateRequest({ query: paginationQuerySchema }),
  (req, res, next) => customerController.getCustomerOrderHistory(req, res, next),
);

router.post(
  '/orders',
  optionalAuthenticate,
  validateRequest({ body: placeCustomerOrderSchema }),
  (req, res, next) => customerController.placeOrder(req, res, next),
);

router.get(
  '/orders/:id',
  optionalAuthenticate,
  validateRequest({ params: uuidParamSchema, query: trackOrderQuerySchema }),
  (req, res, next) => customerController.trackOrder(req, res, next),
);

router.post(
  '/orders/:id/items',
  optionalAuthenticate,
  validateRequest({ params: uuidParamSchema, body: appendOrderItemsSchema }),
  (req, res, next) => customerController.appendOrderItems(req, res, next),
);

router.patch(
  '/orders/:id/tip',
  optionalAuthenticate,
  validateRequest({ params: uuidParamSchema, body: updateOrderTipSchema }),
  (req, res, next) => customerController.updateOrderTip(req, res, next),
);

router.post(
  '/orders/:id/rate',
  optionalAuthenticate,
  validateRequest({ params: uuidParamSchema, body: rateOrderProductSchema }),
  (req, res, next) => customerController.rateOrderProduct(req, res, next),
);

router.get(
  '/orders/:id/receipt',
  optionalAuthenticate,
  validateRequest({ params: uuidParamSchema }),
  (req, res, next) => paymentController.getOrderReceipt(req, res, next),
);

router.post(
  '/payments',
  optionalAuthenticate,
  validateRequest({ body: initiatePaymentSchema }),
  (req, res, next) => paymentController.initiateCustomerPayment(req, res, next),
);

router.post(
  '/payments/verify',
  optionalAuthenticate,
  validateRequest({ body: verifyRazorpayPaymentSchema }),
  (req, res, next) => paymentController.verifyRazorpayPayment(req, res, next),
);

router.post(
  '/feedback',
  optionalAuthenticate,
  validateRequest({ body: submitFeedbackSchema }),
  (req, res, next) => supportController.submitFeedback(req, res, next),
);

router.post(
  '/support/tickets',
  optionalAuthenticate,
  validateRequest({ body: createSupportTicketSchema }),
  (req, res, next) => supportController.createCustomerTicket(req, res, next),
);

router.get(
  '/support/tickets/:id/messages',
  optionalAuthenticate,
  validateRequest({ params: uuidParamSchema }),
  (req, res, next) =>
    supportController.getCustomerTicketMessages(req, res, next),
);

router.post(
  '/support/tickets/:id/messages',
  optionalAuthenticate,
  validateRequest({ params: uuidParamSchema, body: sendSupportMessageSchema }),
  (req, res, next) => supportController.sendCustomerMessage(req, res, next),
);

router.patch(
  '/support/tickets/:id/read',
  optionalAuthenticate,
  validateRequest({ params: uuidParamSchema }),
  (req, res, next) => supportController.markCustomerTicketRead(req, res, next),
);

module.exports = { customerRoutes: router };
