const { z } = require('zod');
const { PaymentMethod } = require('../../../core/constants/roles');

const initiatePaymentSchema = z.object({
  orderId: z.string().uuid('Valid orderId is required'),
  paymentMethod: z.nativeEnum(PaymentMethod),
  idempotencyKey: z.string().trim().min(8).max(100),
});

const verifyRazorpayPaymentSchema = z.object({
  transactionId: z.string().uuid('Valid transactionId is required'),
  gatewayOrderId: z.string().trim().min(4).max(120),
  gatewayPaymentId: z.string().trim().min(4).max(120),
  signature: z.string().trim().min(10).max(256),
});

const recordCashPaymentSchema = z.object({
  orderId: z.string().uuid('Valid orderId is required'),
  idempotencyKey: z.string().trim().min(8).max(100),
});

module.exports = {
  initiatePaymentSchema,
  verifyRazorpayPaymentSchema,
  recordCashPaymentSchema,
};
