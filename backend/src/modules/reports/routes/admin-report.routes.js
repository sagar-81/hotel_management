const { Router } = require('express');
const { z } = require('zod');
const { validateRequest } = require('../../../core/middleware/validate.middleware');
const { reportController } = require('../controllers/report.controller');

const reportQuerySchema = z.object({
  range: z
    .enum([
      'today',
      'yesterday',
      'last_7_days',
      'last_30_days',
      'this_month',
      'previous_month',
      'custom',
    ])
    .default('last_30_days'),
  startDate: z.coerce.date().optional(),
  endDate: z.coerce.date().optional(),
});

const router = Router();

router.get(
  '/revenue',
  validateRequest({ query: reportQuerySchema }),
  (req, res, next) => reportController.getAdminRevenueReport(req, res, next),
);

router.get(
  '/transactions/export',
  validateRequest({ query: reportQuerySchema }),
  (req, res, next) => reportController.exportAdminTransactionsCsv(req, res, next),
);

module.exports = {
  adminReportRoutes: router,
  reportQuerySchema,
};
