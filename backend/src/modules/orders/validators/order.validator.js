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
    paymentMethod: z.string().trim().max(30).optional().nullable(),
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

const quickOrderSchema = z
  .object({
    tableId: z.string().uuid().optional().nullable(),
    isTakeaway: z.boolean().optional().default(false),
    waiterId: z.string().uuid().optional().nullable(),
    customerName: z.string().trim().max(120).optional().nullable(),
    customerPhone: z.string().trim().max(30).optional().nullable(),
    notes: z.string().trim().max(500).optional().nullable(),
    items: z
      .array(
        z.object({
          productId: z.string().uuid(),
          quantity: z.coerce.number().int().min(1).max(99),
          variantName: z.string().trim().max(120).optional().nullable(),
          addonNames: z.array(z.string().trim().max(120)).optional().default([]),
          cookingNote: z.string().trim().max(300).optional().nullable(),
        }),
      )
      .min(1, 'Select at least one dish'),
  })
  .refine((d) => d.isTakeaway || Boolean(d.tableId), {
    message: 'Select a table or enable Takeaway / Parcel',
    path: ['tableId'],
  });

const markKhataSchema = z.object({
  customerName: z.string().trim().min(2).max(120).optional(),
  customerPhone: z.string().trim().min(10).max(20).optional(),
  note: z.string().trim().max(300).optional().nullable(),
});

const mergeOrderSchema = z.object({
  sourceOrderId: z.string().uuid('Valid sourceOrderId is required'),
});

const addPrepTimeSchema = z.object({
  extraMinutes: z.coerce.number().int().min(1).max(120),
});

const orderItemIdParamSchema = z.object({
  id: z.string().uuid('Invalid order UUID'),
  itemId: z.string().uuid('Invalid order item UUID'),
});

const adjustOrderItemSchema = z.object({
  quantity: z.coerce.number().int().min(0).max(99),
  reason: z.string().trim().min(2, 'Return or adjustment reason is required').max(200),
  restoreStock: z.boolean().optional().default(true),
});

module.exports = {
  updateOrderStatusSchema,
  assignWaiterSchema,
  transferTableSchema,
  quickOrderSchema,
  markKhataSchema,
  mergeOrderSchema,
  addPrepTimeSchema,
  orderItemIdParamSchema,
  adjustOrderItemSchema,
};
