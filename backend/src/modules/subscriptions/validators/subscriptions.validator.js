const { z } = require('zod');
const {
  BillingCycle,
  PlanType,
  SubscriptionStatus,
  SubscriptionType,
} = require('../../../core/constants/roles');

const decimalString = z
  .string()
  .regex(/^\d{1,8}(\.\d{1,2})?$/, 'Must be a valid decimal amount (e.g. 29.00)');

const createPlanSchema = z.object({
  name: z.string().trim().min(2).max(100),
  code: z
    .string()
    .trim()
    .min(2)
    .max(50)
    .toUpperCase()
    .regex(/^[A-Z0-9_]+$/, 'Code must be uppercase alphanumeric with underscores'),
  description: z.string().trim().max(1000).optional().nullable(),
  planType: z.nativeEnum(PlanType),
  monthlyPrice: decimalString.default('0.00'),
  yearlyPrice: decimalString.default('0.00'),
  trialDays: z.coerce.number().int().min(0).max(365).default(0),
  durationDays: z.coerce.number().int().min(1).max(3650).optional().nullable(),
  maxHotels: z.coerce.number().int().min(1).default(1),
  maxMenuItems: z.coerce.number().int().min(1).default(25),
  maxStaffAccounts: z.coerce.number().int().min(0).default(2),
  maxTables: z.coerce.number().int().min(1).default(5),
  features: z.record(z.boolean()).default({}),
  isActive: z.boolean().default(true),
});

const updatePlanSchema = createPlanSchema.partial().omit({ code: true });

const updatePlanStatusSchema = z.object({
  isActive: z.boolean(),
});

const assignHotelSubscriptionSchema = z.object({
  planId: z.string().uuid('Valid planId is required'),
  subscriptionType: z.nativeEnum(SubscriptionType).optional(),
  billingCycle: z.nativeEnum(BillingCycle).default(BillingCycle.MONTHLY),
  isPermanent: z.boolean().default(false),
  startsAt: z.coerce.date().optional(),
  expiresAt: z.coerce.date().optional().nullable(),
  priceAmount: decimalString.optional(),
  notes: z.string().trim().max(1000).optional().nullable(),
});

const extendSubscriptionSchema = z.object({
  extendDays: z.coerce.number().int().min(1).max(3650).optional(),
  newExpiresAt: z.coerce.date().optional(),
  reason: z.string().trim().max(500).optional(),
}).refine((data) => Boolean(data.extendDays || data.newExpiresAt), {
  message: 'Either extendDays or newExpiresAt must be provided',
});

const updateSubscriptionStatusSchema = z.object({
  status: z.enum([
    SubscriptionStatus.ACTIVE,
    SubscriptionStatus.SUSPENDED,
    SubscriptionStatus.CANCELLED,
  ]),
  reason: z.string().trim().max(500).optional(),
});

module.exports = {
  createPlanSchema,
  updatePlanSchema,
  updatePlanStatusSchema,
  assignHotelSubscriptionSchema,
  extendSubscriptionSchema,
  updateSubscriptionStatusSchema,
};
