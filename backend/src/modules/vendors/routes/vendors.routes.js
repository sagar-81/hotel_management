const crypto = require('crypto');
const fs = require('fs/promises');
const path = require('path');
const { Router } = require('express');
const { UserRole } = require('../../../core/constants/roles');
const { ValidationError } = require('../../../core/errors/AppError');
const { sendCreated } = require('../../../core/utils/response');
const {
  authenticate,
  authorizeRoles,
  requireTenantAccess,
} = require('../../../core/middleware/auth.middleware');
const { validateRequest } = require('../../../core/middleware/validate.middleware');
const {
  hotelIdParamSchema,
  updateHotelSchema,
} = require('../../hotels/validators/hotels.validator');
const { categoryRoutes } = require('../../categories/routes/category.routes');
const { productRoutes } = require('../../menu/routes/product.routes');
const { vendorOrderRoutes } = require('../../orders/routes/order.routes');
const { vendorNotificationRoutes } = require('../../notifications/routes/vendor-notification.routes');
const { vendorPaymentRoutes } = require('../../payments/routes/vendor-payment.routes');
const { vendorReportRoutes } = require('../../reports/routes/vendor-report.routes');
const { vendorSupportRoutes } = require('../../support/routes/vendor-support.routes');
const { tableRoutes } = require('../../tables/routes/table.routes');
const { vendorsController } = require('../controllers/vendors.controller');

const router = Router();

router.use(
  authenticate,
  authorizeRoles(UserRole.HOTEL_VENDOR, UserRole.ADMIN),
  requireTenantAccess({ paramKey: 'hotelId' }),
);

/**
 * @swagger
 * tags:
 *   name: Vendor
 *   description: Hotel vendor tenant-scoped endpoints
 */

/**
 * @swagger
 * /vendor/dashboard:
 *   get:
 *     summary: Get vendor hotel dashboard
 *     tags: [Vendor]
 *     security:
 *       - BearerAuth: []
 *     responses:
 *       200:
 *         description: Vendor dashboard retrieved
 */
router.get('/dashboard', (req, res, next) =>
  vendorsController.getDashboard(req, res, next),
);

/**
 * @swagger
 * /vendor/profile:
 *   get:
 *     summary: Get vendor hotel profile
 *     tags: [Vendor]
 *     security:
 *       - BearerAuth: []
 *     responses:
 *       200:
 *         description: Hotel profile retrieved
 */
router.get('/profile', (req, res, next) =>
  vendorsController.getProfile(req, res, next),
);

/**
 * @swagger
 * /vendor/profile:
 *   put:
 *     summary: Update vendor hotel profile
 *     tags: [Vendor]
 *     security:
 *       - BearerAuth: []
 *     responses:
 *       200:
 *         description: Hotel profile updated
 */
router.put(
  '/profile',
  validateRequest({ body: updateHotelSchema }),
  (req, res, next) => vendorsController.updateProfile(req, res, next),
);

/**
 * @swagger
 * /vendor/hotels/{hotelId}:
 *   get:
 *     summary: Get tenant hotel by ID (enforces hotel-level tenant isolation)
 *     tags: [Vendor]
 *     security:
 *       - BearerAuth: []
 *     parameters:
 *       - in: path
 *         name: hotelId
 *         required: true
 *         schema: { type: string, format: uuid }
 *     responses:
 *       200:
 *         description: Tenant hotel retrieved
 *       403:
 *         description: Cross-tenant access denied
 */
router.get(
  '/hotels/:hotelId',
  validateRequest({ params: hotelIdParamSchema }),
  requireTenantAccess({ paramKey: 'hotelId' }),
  (req, res, next) => vendorsController.getScopedHotel(req, res, next),
);

const ALLOWED_IMAGE_EXT = {
  'image/jpeg': 'jpg',
  'image/jpg': 'jpg',
  'image/png': 'png',
  'image/webp': 'webp',
  'image/gif': 'gif',
};

router.post('/uploads/image', async (req, res, next) => {
  try {
    const mimeType = String(req.body?.mimeType || '').toLowerCase();
    const ext = ALLOWED_IMAGE_EXT[mimeType];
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

    const uploadsDir = path.resolve(__dirname, '../../../../uploads/products');
    await fs.mkdir(uploadsDir, { recursive: true });
    const fileName = `${crypto.randomUUID()}.${ext}`;
    await fs.writeFile(path.join(uploadsDir, fileName), buffer);

    const publicPath = `/uploads/products/${fileName}`;
    const fullUrl = `${req.protocol}://${req.get('host')}${publicPath}`;
    sendCreated(
      res,
      { url: fullUrl, path: publicPath, fileName },
      'Image uploaded successfully',
    );
  } catch (error) {
    next(error);
  }
});

router.use('/categories', categoryRoutes);
router.use('/products', productRoutes);
router.use('/tables', tableRoutes);
router.use('/orders', vendorOrderRoutes);
router.use('/payments', vendorPaymentRoutes);
router.use('/notifications', vendorNotificationRoutes);
router.use('/reports', vendorReportRoutes);
router.use('/', vendorSupportRoutes);

module.exports = { vendorRoutes: router };
