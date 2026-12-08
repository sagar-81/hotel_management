const { Router } = require('express');
const { validateRequest } = require('../../../core/middleware/validate.middleware');
const { reportController } = require('../controllers/report.controller');
const { reportQuerySchema } = require('./admin-report.routes');

const router = Router();

router.get(
  '/sales',
  validateRequest({ query: reportQuerySchema }),
  (req, res, next) => reportController.getVendorSalesReport(req, res, next),
);

router.get(
  '/sales/export',
  validateRequest({ query: reportQuerySchema }),
  (req, res, next) => reportController.exportVendorSalesCsv(req, res, next),
);

module.exports = { vendorReportRoutes: router };
