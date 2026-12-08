const { Router } = require('express');
const { validateRequest } = require('../../../core/middleware/validate.middleware');
const { uuidParamSchema } = require('../../../core/validators/common.validator');
const { categoryController } = require('../controllers/category.controller');
const {
  createCategorySchema,
  updateCategorySchema,
} = require('../validators/category.validator');

const router = Router();

router.get('/', (req, res, next) => categoryController.list(req, res, next));

router.post(
  '/',
  validateRequest({ body: createCategorySchema }),
  (req, res, next) => categoryController.create(req, res, next),
);

router.put(
  '/:id',
  validateRequest({ params: uuidParamSchema, body: updateCategorySchema }),
  (req, res, next) => categoryController.update(req, res, next),
);

router.delete(
  '/:id',
  validateRequest({ params: uuidParamSchema }),
  (req, res, next) => categoryController.remove(req, res, next),
);

module.exports = { categoryRoutes: router };
