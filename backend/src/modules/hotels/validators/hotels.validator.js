const { z } = require('zod');
const {
  BillingCycle,
  HotelStatus,
  SubscriptionType,
} = require('../../../core/constants/roles');

const createHotelSchema = z.object({
  hotelCode: z
    .string()
    .trim()
    .min(3)
    .max(32)
    .toUpperCase()
    .regex(/^[A-Z0-9_-]+$/, 'Hotel code must be alphanumeric')
    .optional(),
  name: z.string().trim().min(2).max(150),
  slug: z
    .string()
    .trim()
    .min(2)
    .max(160)
    .regex(
      /^[a-z0-9-]+$/,
      'Slug must contain lowercase letters, numbers, and hyphens only',
    ),
  ownerName: z.string().trim().min(2).max(150).optional().nullable(),
  ownerEmail: z.string().trim().email().toLowerCase().optional().nullable(),
  ownerMobile: z.string().trim().max(30).optional().nullable(),
  email: z.string().trim().email().optional().nullable(),
  phone: z.string().trim().max(30).optional().nullable(),
  address: z.string().trim().max(500).optional().nullable(),
  city: z.string().trim().max(100).optional().nullable(),
  state: z.string().trim().max(100).optional().nullable(),
  country: z.string().trim().max(100).optional().nullable(),
  postalCode: z.string().trim().max(20).optional().nullable(),
  logoUrl: z.string().trim().max(512).optional().nullable(),
  coverImageUrl: z.string().trim().max(512).optional().nullable(),
  images: z.array(z.string().trim().min(1).max(512)).max(5).optional(),
  category: z.string().trim().max(80).optional().nullable(),
  currency: z.string().trim().length(3).toUpperCase().default('INR'),
  taxRate: z
    .string()
    .regex(/^\d{1,3}(\.\d{1,2})?$/, 'Tax rate must be a valid decimal (e.g. 8.50)')
    .default('0.00'),
  status: z.nativeEnum(HotelStatus).default(HotelStatus.ACTIVE),
  vendorUser: z
    .object({
      email: z.string().trim().email().toLowerCase(),
      password: z.string().min(8).max(128),
      fullName: z.string().trim().min(2).max(150),
      phone: z.string().trim().max(30).optional().nullable(),
    })
    .optional(),
  subscription: z
    .object({
      planId: z.string().uuid(),
      subscriptionType: z.nativeEnum(SubscriptionType).optional(),
      billingCycle: z.nativeEnum(BillingCycle).default(BillingCycle.MONTHLY),
      isPermanent: z.boolean().default(false),
      startsAt: z.coerce.date().optional(),
      expiresAt: z.coerce.date().optional().nullable(),
      notes: z.string().trim().max(500).optional().nullable(),
    })
    .optional(),
});

const updateHotelSchema = z.object({
  name: z.string().trim().min(2).max(150).optional(),
  ownerName: z.string().trim().min(2).max(150).optional().nullable(),
  ownerEmail: z.string().trim().email().toLowerCase().optional().nullable(),
  ownerMobile: z.string().trim().max(30).optional().nullable(),
  email: z.string().trim().email().optional().nullable(),
  phone: z.string().trim().max(30).optional().nullable(),
  address: z.string().trim().max(500).optional().nullable(),
  city: z.string().trim().max(100).optional().nullable(),
  state: z.string().trim().max(100).optional().nullable(),
  country: z.string().trim().max(100).optional().nullable(),
  postalCode: z.string().trim().max(20).optional().nullable(),
  logoUrl: z.string().trim().max(512).optional().nullable(),
  coverImageUrl: z.string().trim().max(512).optional().nullable(),
  images: z.array(z.string().trim().min(1).max(512)).max(5).optional(),
  category: z.string().trim().max(80).optional().nullable(),
  currency: z.string().trim().length(3).toUpperCase().optional(),
  taxRate: z
    .string()
    .regex(/^\d{1,3}(\.\d{1,2})?$/, 'Tax rate must be a valid decimal')
    .optional(),
  kitchenPrinterIp: z.string().trim().max(64).optional().nullable(),
  kitchenPrinterPort: z.coerce.number().int().min(1).max(65535).optional(),
  autoPrintKot: z.boolean().optional(),
  upiId: z.string().trim().max(120).optional().nullable(),
  upiPayeeName: z.string().trim().max(150).optional().nullable(),
  googleReviewUrl: z.string().trim().max(512).optional().nullable(),
  paymentMode: z.enum(['DIRECT_UPI', 'RAZORPAY']).optional(),
  openTime: z
    .string()
    .trim()
    .regex(/^([01]\d|2[0-3]):[0-5]\d$/, 'Open time must be HH:mm (e.g. 09:00)')
    .optional()
    .nullable(),
  closeTime: z
    .string()
    .trim()
    .regex(/^([01]\d|2[0-3]):[0-5]\d$/, 'Close time must be HH:mm (e.g. 21:00)')
    .optional()
    .nullable(),
  closingAlertMinutes: z.coerce.number().int().min(0).max(180).optional(),
  lastOrderCutoffMinutes: z.coerce.number().int().min(0).max(120).optional(),
  latitude: z.coerce.number().min(-90).max(90).optional().nullable(),
  longitude: z.coerce.number().min(-180).max(180).optional().nullable(),
  orderRadiusMeters: z.coerce.number().int().min(20).max(50000).optional(),
  requireCustomerLocation: z.boolean().optional(),
});

const updateHotelStatusSchema = z.object({
  status: z.nativeEnum(HotelStatus),
});

const hotelIdParamSchema = z.object({
  hotelId: z.string().uuid('Invalid hotel ID format'),
});

const resetVendorPasswordSchema = z.object({
  newPassword: z
    .string()
    .min(8, 'Password must be at least 8 characters')
    .max(128, 'Password must be at most 128 characters'),
});

module.exports = {
  createHotelSchema,
  updateHotelSchema,
  updateHotelStatusSchema,
  hotelIdParamSchema,
  resetVendorPasswordSchema,
};
