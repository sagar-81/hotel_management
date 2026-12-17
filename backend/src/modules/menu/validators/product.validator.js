const { z } = require('zod');
const { DietaryType, MealCourse, SpiceLevel } = require('../../../core/constants/roles');

const decimalString = z
  .string()
  .regex(/^\d{1,8}(\.\d{1,2})?$/, 'Must be a valid decimal price (e.g. 12.50)');

const signedDecimalString = z
  .string()
  .regex(/^-?\d{1,8}(\.\d{1,2})?$/, 'Must be a valid decimal price adjustment (e.g. 60.00 or -60.00)');

const variantSchema = z.object({
  name: z.string().trim().min(1).max(80),
  priceDelta: signedDecimalString.default('0.00'),
  isDefault: z.boolean().default(false),
});

const addonSchema = z.object({
  name: z.string().trim().min(1).max(80),
  price: decimalString.default('0.00'),
});

const createProductSchema = z.object({
  categoryId: z.string().uuid('Valid categoryId is required'),
  name: z.string().trim().min(1).max(150),
  nameLocal: z.string().trim().max(150).optional().nullable(),
  dietaryType: z.nativeEnum(DietaryType),
  mealCourse: z.nativeEnum(MealCourse).default(MealCourse.MAIN_COURSE),
  price: decimalString,

  // Optional rich hotel/restaurant details
  description: z.string().trim().max(1000).optional().nullable(),
  spiceLevel: z.nativeEnum(SpiceLevel).optional().nullable(),
  imageUrl: z.string().trim().max(512).optional().nullable(),
  images: z.array(z.string().trim().min(1).max(512)).max(5).default([]),
  preparationVideoUrl: z.string().trim().url().max(512).optional().nullable(),
  ingredients: z.array(z.string().trim().min(1).max(80)).default([]),
  preparationTimeMins: z.coerce.number().int().min(1).max(240).optional().nullable(),
  variants: z.array(variantSchema).default([]),
  addons: z.array(addonSchema).default([]),

  // Visibility toggles (vendor controls what customers see)
  showIngredients: z.boolean().default(true),
  showVideo: z.boolean().default(true),
  showRatings: z.boolean().default(true),

  isAvailable: z.boolean().default(true),
  isOutOfStock: z.boolean().default(false),
  stockQuantity: z.coerce.number().int().min(0).max(10000).optional().nullable(),
});

const updateProductSchema = createProductSchema.partial();

const updateAvailabilitySchema = z.object({
  isAvailable: z.boolean().optional(),
  isOutOfStock: z.boolean().optional(),
  stockQuantity: z.coerce.number().int().min(0).max(10000).optional().nullable(),
});

const updateProductVisibilitySchema = z.object({
  showIngredients: z.boolean().optional(),
  showVideo: z.boolean().optional(),
  showRatings: z.boolean().optional(),
});

module.exports = {
  createProductSchema,
  updateProductSchema,
  updateAvailabilitySchema,
  updateProductVisibilitySchema,
};
