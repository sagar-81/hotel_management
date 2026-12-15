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

module.exports = { updateOrderStatusSchema, assignWaiterSchema };
