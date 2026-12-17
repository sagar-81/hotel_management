const { Router } = require('express');
const crypto = require('crypto');
const fs = require('fs/promises');
const path = require('path');
const { z } = require('zod');
const { ValidationError } = require('../../../core/errors/AppError');
const { sendCreated } = require('../../../core/utils/response');
const { HotelStatus, OrderStatus, UserRole } = require('../../../core/constants/roles');
const {
  authenticate,
  authorizeRoles,
} = require('../../../core/middleware/auth.middleware');
const { validateRequest } = require('../../../core/middleware/validate.middleware');
const {
  paginationQuerySchema,
  uuidParamSchema,
} = require('../../../core/validators/common.validator');
const {
  createHotelSchema,
  hotelIdParamSchema,
  resetVendorPasswordSchema,
  updateHotelSchema,
  updateHotelStatusSchema,
} = require('../../hotels/validators/hotels.validator');
const { subscriptionsController } = require('../../subscriptions/controllers/subscriptions.controller');
const { subscriptionAdminRoutes } = require('../../subscriptions/routes/subscriptions.routes');
const {
  assignHotelSubscriptionSchema,
  extendSubscriptionSchema,
  updateSubscriptionStatusSchema,
} = require('../../subscriptions/validators/subscriptions.validator');
const { auditLogsAdminRoutes } = require('../../audit-logs/routes/audit-logs.routes');
const { featureController } = require('../../feature-management/controllers/feature.controller');
const { featureAdminRoutes } = require('../../feature-management/routes/feature.routes');
const { updateHotelFeatureSchema } = require('../../feature-management/validators/feature.validator');
const { paymentGatewayController } = require('../../payment-gateways/controllers/payment-gateway.controller');
const { upsertGatewayConfigSchema } = require('../../payment-gateways/validators/payment-gateway.validator');
const { adminTransactionRoutes } = require('../../payments/routes/admin-transaction.routes');
const { adminReportRoutes } = require('../../reports/routes/admin-report.routes');
const { supportController } = require('../../support/controllers/support.controller');
const {
  sendSupportMessageSchema,
  updatePlatformContactSchema,
} = require('../../support/validators/support.validator');
const { updateOrderStatusSchema } = require('../../orders/validators/order.validator');
const {
  bulkCreateTablesSchema,
  tableAnalyticsQuerySchema,
} = require('../../tables/validators/table.validator');
const { adminController } = require('../controllers/admin.controller');

const router = Router();

const listHotelsQuerySchema = paginationQuerySchema.extend({
  status: z.nativeEnum(HotelStatus).optional(),
});

const listAdminOrdersQuerySchema = paginationQuerySchema.extend({
  hotelId: z.string().uuid().optional(),
  status: z.nativeEnum(OrderStatus).optional(),
  tableId: z.string().uuid().optional(),
  dateFilter: z.enum(['today', 'all']).default('all'),
});

const listHotelOrdersQuerySchema = paginationQuerySchema.extend({
  status: z.nativeEnum(OrderStatus).optional(),
  tableId: z.string().uuid().optional(),
  dateFilter: z
    .enum(['today', 'yesterday', 'tomorrow', 'custom', 'all'])
    .default('all'),
  startDate: z.coerce.date().optional(),
  endDate: z.coerce.date().optional(),
});

const hotelOrderParamsSchema = z.object({
  id: z.string().uuid(),
  orderId: z.string().uuid(),
});

const hotelTableParamsSchema = z.object({
  id: z.string().uuid(),
  tableId: z.string().uuid(),
});

const dashboardQuerySchema = z.object({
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

router.use(authenticate, authorizeRoles(UserRole.ADMIN));

/**
 * @swagger
 * tags:
 *   name: Admin
 *   description: Platform administration endpoints
 */

router.get(
  '/dashboard',
  validateRequest({ query: dashboardQuerySchema }),
  (req, res, next) => adminController.getDashboard(req, res, next),
);

router.get(
  '/hotels',
  validateRequest({ query: listHotelsQuerySchema }),
  (req, res, next) => adminController.listHotels(req, res, next),
);

router.post(
  '/hotels',
  validateRequest({ body: createHotelSchema }),
  (req, res, next) => adminController.createHotel(req, res, next),
);

router.get(
  '/hotels/:id',
  validateRequest({ params: uuidParamSchema }),
  (req, res, next) => adminController.getHotel(req, res, next),
);

router.put(
  '/hotels/:id',
  validateRequest({ params: uuidParamSchema, body: updateHotelSchema }),
  (req, res, next) => adminController.updateHotel(req, res, next),
);

router.patch(
  '/hotels/:id/status',
  validateRequest({ params: uuidParamSchema, body: updateHotelStatusSchema }),
  (req, res, next) => adminController.updateHotelStatus(req, res, next),
);

router.patch(
  '/hotels/:id/archive',
  validateRequest({ params: uuidParamSchema }),
  (req, res, next) => adminController.archiveHotel(req, res, next),
);

router.delete(
  '/hotels/:id',
  validateRequest({ params: uuidParamSchema }),
  (req, res, next) => adminController.deleteHotel(req, res, next),
);

router.post(
  '/hotels/:id/reset-vendor-password',
  validateRequest({ params: uuidParamSchema, body: resetVendorPasswordSchema }),
  (req, res, next) => adminController.resetVendorPassword(req, res, next),
);

// Hotel Subscription Management
router.post(
  '/hotels/:id/subscription',
  validateRequest({
    params: uuidParamSchema,
    body: assignHotelSubscriptionSchema,
  }),
  (req, res, next) =>
    subscriptionsController.assignHotelSubscription(req, res, next),
);

router.patch(
  '/hotels/:id/subscription/extend',
  validateRequest({
    params: uuidParamSchema,
    body: extendSubscriptionSchema,
  }),
  (req, res, next) =>
    subscriptionsController.extendHotelSubscription(req, res, next),
);

router.patch(
  '/hotels/:id/subscription/status',
  validateRequest({
    params: uuidParamSchema,
    body: updateSubscriptionStatusSchema,
  }),
  (req, res, next) =>
    subscriptionsController.updateHotelSubscriptionStatus(req, res, next),
);

router.get(
  '/hotels/:id/subscription/history',
  validateRequest({
    params: uuidParamSchema,
    query: paginationQuerySchema,
  }),
  (req, res, next) =>
    subscriptionsController.getHotelSubscriptionHistory(req, res, next),
);

router.use('/subscriptions', subscriptionAdminRoutes);
router.use('/audit-logs', auditLogsAdminRoutes);
router.use('/features', featureAdminRoutes);
router.use('/transactions', adminTransactionRoutes);
router.use('/reports', adminReportRoutes);

// Hotel Feature Overrides
router.get(
  '/hotels/:id/features',
  validateRequest({ params: uuidParamSchema }),
  (req, res, next) => featureController.getHotelFeatures(req, res, next),
);

router.put(
  '/hotels/:id/features',
  validateRequest({ params: uuidParamSchema, body: updateHotelFeatureSchema }),
  (req, res, next) => featureController.updateHotelFeature(req, res, next),
);

// Hotel Payment Gateway Configuration (Admin-only)
router.get(
  '/hotels/:id/payment-gateway',
  validateRequest({ params: uuidParamSchema }),
  (req, res, next) => paymentGatewayController.getHotelConfigs(req, res, next),
);

router.put(
  '/hotels/:id/payment-gateway',
  validateRequest({ params: uuidParamSchema, body: upsertGatewayConfigSchema }),
  (req, res, next) => paymentGatewayController.upsertHotelConfig(req, res, next),
);

// Main Admin Platform Contact (shared with Hotel Vendors)
router.get('/settings/contact', (req, res, next) =>
  supportController.getPlatformContact(req, res, next),
);

router.put(
  '/settings/contact',
  validateRequest({ body: updatePlatformContactSchema }),
  (req, res, next) => supportController.updatePlatformContact(req, res, next),
);

// Admin <-> Hotel Vendor Live Chat
router.get(
  '/chats',
  validateRequest({ query: paginationQuerySchema }),
  (req, res, next) => supportController.listAdminVendorChats(req, res, next),
);

router.post(
  '/chats/hotels/:hotelId',
  validateRequest({ params: hotelIdParamSchema }),
  (req, res, next) => supportController.openAdminVendorChat(req, res, next),
);

router.get(
  '/chats/:id/messages',
  validateRequest({ params: uuidParamSchema }),
  (req, res, next) => supportController.getAdminChatMessages(req, res, next),
);

router.post(
  '/chats/:id/messages',
  validateRequest({ params: uuidParamSchema, body: sendSupportMessageSchema }),
  (req, res, next) => supportController.sendAdminToVendorMessage(req, res, next),
);

router.patch(
  '/chats/:id/read',
  validateRequest({ params: uuidParamSchema }),
  (req, res, next) => supportController.markAdminChatRead(req, res, next),
);

// Platform-wide & Per-Hotel Order, Table & QR Access (Full Admin Access)
router.get(
  '/hotels/:id/dashboard',
  validateRequest({ params: uuidParamSchema }),
  (req, res, next) => adminController.getHotelDashboard(req, res, next),
);

router.get(
  '/orders',
  validateRequest({ query: listAdminOrdersQuerySchema }),
  (req, res, next) => adminController.listAllOrders(req, res, next),
);

router.get(
  '/hotels/:id/orders/today-summary',
  validateRequest({ params: uuidParamSchema }),
  (req, res, next) => adminController.getHotelTodayOrdersSummary(req, res, next),
);

router.get(
  '/hotels/:id/orders',
  validateRequest({ params: uuidParamSchema, query: listHotelOrdersQuerySchema }),
  (req, res, next) => adminController.listHotelOrders(req, res, next),
);

router.get(
  '/hotels/:id/orders/:orderId/kot',
  validateRequest({ params: hotelOrderParamsSchema }),
  (req, res, next) => adminController.getHotelOrderKot(req, res, next),
);

router.patch(
  '/hotels/:id/orders/:orderId/status',
  validateRequest({ params: hotelOrderParamsSchema, body: updateOrderStatusSchema }),
  (req, res, next) => adminController.updateHotelOrderStatus(req, res, next),
);

router.get(
  '/hotels/:id/tables',
  validateRequest({ params: uuidParamSchema }),
  (req, res, next) => adminController.listHotelTables(req, res, next),
);

router.post(
  '/hotels/:id/tables/bulk',
  validateRequest({ params: uuidParamSchema, body: bulkCreateTablesSchema }),
  (req, res, next) => adminController.bulkAddHotelTables(req, res, next),
);

router.get(
  '/hotels/:id/tables/analytics',
  validateRequest({ params: uuidParamSchema, query: tableAnalyticsQuerySchema }),
  (req, res, next) => adminController.getHotelTableAnalytics(req, res, next),
);

router.get(
  '/hotels/:id/tables/:tableId/qr',
  validateRequest({ params: hotelTableParamsSchema }),
  (req, res, next) => adminController.getHotelTableLatestQr(req, res, next),
);

router.post(
  '/hotels/:id/tables/:tableId/qr',
  validateRequest({ params: hotelTableParamsSchema }),
  (req, res, next) => adminController.generateHotelTableQr(req, res, next),
);

router.get(
  '/hotels/:id/tables/:tableId/qr/download',
  validateRequest({ params: hotelTableParamsSchema }),
  (req, res, next) => adminController.downloadHotelTableQr(req, res, next),
);

// User management
router.get('/users', (req, res, next) =>
  adminController.listUsers(req, res, next),
);

router.delete(
  '/users/:id',
  validateRequest({ params: uuidParamSchema }),
  (req, res, next) => adminController.deleteUser(req, res, next),
);

const ALLOWED_HOTEL_IMAGE_EXT = {
  'image/jpeg': 'jpg',
  'image/jpg': 'jpg',
  'image/png': 'png',
  'image/webp': 'webp',
  'image/gif': 'gif',
};

router.post('/uploads/image', async (req, res, next) => {
  try {
    const mimeType = String(req.body?.mimeType || '').toLowerCase();
    const ext = ALLOWED_HOTEL_IMAGE_EXT[mimeType];
    if (!ext) {
      throw new ValidationError(
        'Only JPG, PNG, WEBP, or GIF images are supported.',
      );
    }

    const rawBase64 = String(req.body?.dataBase64 || '').replace(
      /^data:image\/\w+;base64,/,
      '',
    );
    if (!rawBase64) {
      throw new ValidationError('Image data is required.');
    }

    const buffer = Buffer.from(rawBase64, 'base64');
    if (buffer.length === 0 || buffer.length > 5 * 1024 * 1024) {
      throw new ValidationError('Image size must be between 1 byte and 5 MB.');
    }

    const uploadsDir = path.resolve(__dirname, '../../../../uploads/hotels');
    await fs.mkdir(uploadsDir, { recursive: true });
    const fileName = `${crypto.randomUUID()}.${ext}`;
    await fs.writeFile(path.join(uploadsDir, fileName), buffer);

    const publicPath = `/uploads/hotels/${fileName}`;
    const fullUrl = `${req.protocol}://${req.get('host')}${publicPath}`;
    sendCreated(
      res,
      { url: publicPath, absoluteUrl: fullUrl, path: publicPath, fileName },
      'Image uploaded successfully',
    );
  } catch (error) {
    next(error);
  }
});

module.exports = { adminRoutes: router };
