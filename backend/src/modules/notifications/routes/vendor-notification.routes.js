const { Router } = require('express');
const { z } = require('zod');
const { validateRequest } = require('../../../core/middleware/validate.middleware');
const {
  paginationQuerySchema,
  uuidParamSchema,
} = require('../../../core/validators/common.validator');
const { notificationController } = require('../controllers/notification.controller');

const router = Router();

const listNotificationsQuerySchema = paginationQuerySchema.extend({
  isRead: z
    .enum(['true', 'false'])
    .optional()
    .transform((v) => (v === undefined ? undefined : v === 'true')),
});

router.get(
  '/',
  validateRequest({ query: listNotificationsQuerySchema }),
  (req, res, next) => notificationController.list(req, res, next),
);

router.patch('/read-all', (req, res, next) =>
  notificationController.markAllRead(req, res, next),
);

router.patch(
  '/:id/read',
  validateRequest({ params: uuidParamSchema }),
  (req, res, next) => notificationController.markRead(req, res, next),
);

module.exports = { vendorNotificationRoutes: router };
