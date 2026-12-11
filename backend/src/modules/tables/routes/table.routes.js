const { Router } = require('express');
const { validateRequest } = require('../../../core/middleware/validate.middleware');
const { uuidParamSchema } = require('../../../core/validators/common.validator');
const { tableController } = require('../controllers/table.controller');
const {
  bulkCreateTablesSchema,
  createTableSchema,
  tableAnalyticsQuerySchema,
  updateTableSchema,
} = require('../validators/table.validator');

const router = Router();

router.get('/', (req, res, next) => tableController.list(req, res, next));

router.get(
  '/analytics',
  validateRequest({ query: tableAnalyticsQuerySchema }),
  (req, res, next) => tableController.getAnalytics(req, res, next),
);

router.post(
  '/',
  validateRequest({ body: createTableSchema }),
  (req, res, next) => tableController.create(req, res, next),
);

router.post(
  '/bulk',
  validateRequest({ body: bulkCreateTablesSchema }),
  (req, res, next) => tableController.bulkCreate(req, res, next),
);

router.put(
  '/:id',
  validateRequest({ params: uuidParamSchema, body: updateTableSchema }),
  (req, res, next) => tableController.update(req, res, next),
);

router.delete(
  '/:id',
  validateRequest({ params: uuidParamSchema }),
  (req, res, next) => tableController.delete(req, res, next),
);

router.get(
  '/:id/qr',
  validateRequest({ params: uuidParamSchema }),
  (req, res, next) => tableController.getLatestQr(req, res, next),
);

router.post(
  '/:id/qr',
  validateRequest({ params: uuidParamSchema }),
  (req, res, next) => tableController.generateQr(req, res, next),
);

router.get(
  '/:id/qr/download',
  validateRequest({ params: uuidParamSchema }),
  (req, res, next) => tableController.downloadQr(req, res, next),
);

module.exports = { tableRoutes: router };
