const { Router } = require('express');
const { z } = require('zod');
const { validateRequest } = require('../../../core/middleware/validate.middleware');
const { paginationQuerySchema } = require('../../../core/validators/common.validator');
const { auditLogsController } = require('../controllers/audit-logs.controller');

const router = Router();

const listAuditLogsQuerySchema = paginationQuerySchema.extend({
  action: z.string().trim().max(100).optional(),
  targetType: z.string().trim().max(60).optional(),
  adminUserId: z.string().uuid().optional(),
});

router.get(
  '/',
  validateRequest({ query: listAuditLogsQuerySchema }),
  (req, res, next) => auditLogsController.listAuditLogs(req, res, next),
);

module.exports = { auditLogsAdminRoutes: router };
