const { z } = require('zod');
const { OrderStatus } = require('../../../core/constants/roles');

const updateOrderStatusSchema = z
  .object({
    status: z.enum([
      OrderStatus.ACCEPTED,
      OrderStatus.REJECTED,
      OrderStatus.PREPARING,
      OrderStatus.READY,
      OrderStatus.SERVED,
      OrderStatus.PAYMENT_PENDING,
      OrderStatus.PAID,
      OrderStatus.CANCELLED,
    ]),
    rejectionReason: z.string().trim().min(3).max(500).optional(),
    waiterId: z.string().uuid().optional().nullable(),
    paymentSplit: z
      .object({
        cashAmount: z.coerce.number().min(0).optional(),
        upiAmount: z.coerce.number().min(0).optional(),
        splitCount: z.coerce.number().int().min(1).max(20).optional(),
        note: z.string().trim().max(200).optional(),
      })
      .optional()
      .nullable(),
  })
  .refine(
    (data) =>
      data.status !== OrderStatus.REJECTED || Boolean(data.rejectionReason),
    {
      message: 'rejectionReason is required when rejecting an order',
      path: ['rejectionReason'],
    },
  );

const assignWaiterSchema = z.object({
  waiterId: z.string().uuid().nullable(),
});

const transferTableSchema = z.object({
  tableId: z.string().uuid('Valid destination tableId is required'),
});

module.exports = {
  updateOrderStatusSchema,
  assignWaiterSchema,
  transferTableSchema,
};
