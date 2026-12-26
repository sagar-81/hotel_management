const { z } = require('zod');

const orderItemInputSchema = z.object({
  productId: z.string().uuid('Valid productId is required'),
  quantity: z.coerce.number().int().min(1).max(50),
  variantName: z.string().trim().max(80).optional().nullable(),
  addonNames: z.array(z.string().trim().max(80)).default([]),
  cookingNote: z.string().trim().max(300).optional().nullable(),
});

const placeCustomerOrderSchema = z
  .object({
    qrToken: z.string().trim().min(16).max(64).optional(),
    hotelSlug: z.string().trim().min(2).max(160).optional(),
    customerName: z.string().trim().min(2).max(120).optional(),
    customerPhone: z.string().trim().min(6).max(30).optional(),
    guestName: z.string().trim().min(2).max(120).optional(),
    guestPhone: z.string().trim().min(6).max(30).optional(),
    couponCode: z.string().trim().max(32).optional().nullable(),
    tipAmount: z.coerce.number().min(0).max(50000).optional().default(0),
    isTakeaway: z.boolean().optional().default(false),
    customerLat: z.coerce.number().min(-90).max(90).optional().nullable(),
    customerLng: z.coerce.number().min(-180).max(180).optional().nullable(),
    items: z.array(orderItemInputSchema).min(1, 'At least one item is required').max(50),
    notes: z.string().trim().max(500).optional().nullable(),
  })
  .refine((data) => Boolean(data.qrToken || data.hotelSlug), {
    message: 'Either qrToken or hotelSlug is required to identify the hotel',
  });

const trackOrderQuerySchema = z.object({
  orderNumber: z.string().trim().min(3).max(32).optional(),
});

const rateOrderProductSchema = z.object({
  productId: z.string().uuid('Valid productId is required'),
  rating: z.coerce.number().int().min(1).max(5),
  review: z.string().trim().max(1000).optional().nullable(),
  orderNumber: z.string().trim().min(3).max(32).optional(),
});

const appendOrderItemsSchema = z.object({
  items: z.array(orderItemInputSchema).min(1, 'At least one item is required').max(50),
  tipAmount: z.coerce.number().min(0).max(50000).optional(),
});

const updateOrderTipSchema = z.object({
  tipAmount: z.coerce.number().min(0).max(50000),
});

module.exports = {
  orderItemInputSchema,
  placeCustomerOrderSchema,
  appendOrderItemsSchema,
  updateOrderTipSchema,
  trackOrderQuerySchema,
  rateOrderProductSchema,
};
