const { Router } = require('express');
const { z } = require('zod');
const {
  PaymentStatus,
  TransactionType,
} = require('../../../core/constants/roles');
const { validateRequest } = require('../../../core/middleware/validate.middleware');
const { paginationQuerySchema } = require('../../../core/validators/common.validator');
const { paymentController } = require('../controllers/payment.controller');

const router = Router();

const listAdminTransactionsQuerySchema = paginationQuerySchema.extend({
  hotelId: z.string().uuid().optional(),
  status: z.nativeEnum(PaymentStatus).optional(),
  transactionType: z.nativeEnum(TransactionType).optional(),
  gateway: z.string().trim().max(40).optional(),
});

router.get(
  '/',
  validateRequest({ query: listAdminTransactionsQuerySchema }),
  (req, res, next) => paymentController.listAdminTransactions(req, res, next),
);

module.exports = { adminTransactionRoutes: router };
