const { Router } = require('express');
const { z } = require('zod');
const { DietaryType } = require('../../../core/constants/roles');
const { validateRequest } = require('../../../core/middleware/validate.middleware');
const {
  paginationQuerySchema,
  uuidParamSchema,
} = require('../../../core/validators/common.validator');
const { productController } = require('../controllers/product.controller');
const {
  createProductSchema,
  updateAvailabilitySchema,
  updateProductSchema,
  updateProductVisibilitySchema,
} = require('../validators/product.validator');

const router = Router();

const listProductsQuerySchema = paginationQuerySchema.extend({
  categoryId: z.string().uuid().optional(),
  dietaryType: z.nativeEnum(DietaryType).optional(),
  isAvailable: z
    .enum(['true', 'false'])
    .optional()
    .transform((v) => (v === undefined ? undefined : v === 'true')),
});

router.get(
  '/',
  validateRequest({ query: listProductsQuerySchema }),
  (req, res, next) => productController.list(req, res, next),
);

router.post(
  '/',
  validateRequest({ body: createProductSchema }),
  (req, res, next) => productController.create(req, res, next),
);

router.put(
  '/:id',
  validateRequest({ params: uuidParamSchema, body: updateProductSchema }),
  (req, res, next) => productController.update(req, res, next),
);

router.patch(
  '/:id/availability',
  validateRequest({ params: uuidParamSchema, body: updateAvailabilitySchema }),
  (req, res, next) => productController.update(req, res, next),
);

router.patch(
  '/:id/visibility',
  validateRequest({ params: uuidParamSchema, body: updateProductVisibilitySchema }),
  (req, res, next) => productController.update(req, res, next),
);

router.delete(
  '/:id',
  validateRequest({ params: uuidParamSchema }),
  (req, res, next) => productController.remove(req, res, next),
);

module.exports = { productRoutes: router };
