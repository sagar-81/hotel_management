const crypto = require('crypto');
const fs = require('fs/promises');
const path = require('path');
const { Router } = require('express');
const { UserRole } = require('../../../core/constants/roles');
const { NotFoundError, ValidationError } = require('../../../core/errors/AppError');
const { sendCreated, sendSuccess } = require('../../../core/utils/response');
const { Hotel, KitchenStaff, Waiter } = require('../../../database/models');
const { couponService } = require('../../coupons/coupon.service');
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

// Dynamic Billing Settings (GST toggle & Platform Fee)
router.get('/billing-settings', async (req, res, next) => {
  try {
    const hotel = await Hotel.findByPk(req.tenantId);
    if (!hotel) throw new NotFoundError('Hotel not found');
    sendSuccess(
      res,
      {
        gstEnabled: Boolean(hotel.gstEnabled),
        gstPercentage: String(hotel.gstPercentage ?? '5.00'),
        platformFeeEnabled: Boolean(hotel.platformFeeEnabled),
        platformFeeAmount: String(hotel.platformFeeAmount ?? '0.00'),
      },
      'Billing settings retrieved successfully',
    );
  } catch (error) {
    next(error);
  }
});

router.put('/billing-settings', async (req, res, next) => {
  try {
    const hotel = await Hotel.findByPk(req.tenantId);
    if (!hotel) throw new NotFoundError('Hotel not found');

    const gstEnabled = Boolean(req.body?.gstEnabled);
    const gstPercentage = Number(req.body?.gstPercentage ?? hotel.gstPercentage ?? 5);
    const platformFeeEnabled = Boolean(req.body?.platformFeeEnabled);
    const platformFeeAmount = Number(
      req.body?.platformFeeAmount ?? hotel.platformFeeAmount ?? 0,
    );

    if (!Number.isFinite(gstPercentage) || gstPercentage < 0 || gstPercentage > 50) {
      throw new ValidationError('GST percentage must be between 0 and 50.');
    }
    if (!Number.isFinite(platformFeeAmount) || platformFeeAmount < 0 || platformFeeAmount > 1000) {
      throw new ValidationError('Platform fee must be between 0 and 1000.');
    }

    await hotel.update({
      gstEnabled,
      gstPercentage: gstPercentage.toFixed(2),
      taxRate: gstEnabled ? gstPercentage.toFixed(2) : '0.00',
      platformFeeEnabled,
      platformFeeAmount: platformFeeAmount.toFixed(2),
    });

    sendSuccess(
      res,
      {
        gstEnabled: Boolean(hotel.gstEnabled),
        gstPercentage: String(hotel.gstPercentage),
        platformFeeEnabled: Boolean(hotel.platformFeeEnabled),
        platformFeeAmount: String(hotel.platformFeeAmount),
      },
      'Billing settings updated successfully',
    );
  } catch (error) {
    next(error);
  }
});

// Hotel Coupons CRUD
router.get('/coupons', async (req, res, next) => {
  try {
    const coupons = await couponService.listByHotel(req.tenantId);
    sendSuccess(res, coupons, 'Coupons retrieved successfully');
  } catch (error) {
    next(error);
  }
});

router.post('/coupons', async (req, res, next) => {
  try {
    const coupon = await couponService.create(req.tenantId, req.body);
    sendCreated(res, coupon, 'Coupon created successfully');
  } catch (error) {
    next(error);
  }
});

router.put('/coupons/:id', async (req, res, next) => {
  try {
    const coupon = await couponService.update(
      req.tenantId,
      String(req.params.id),
      req.body,
    );
    sendSuccess(res, coupon, 'Coupon updated successfully');
  } catch (error) {
    next(error);
  }
});

router.delete('/coupons/:id', async (req, res, next) => {
  try {
    const result = await couponService.remove(
      req.tenantId,
      String(req.params.id),
    );
    sendSuccess(res, result, 'Coupon deleted successfully');
  } catch (error) {
    next(error);
  }
});

// Kitchen Staff CRUD (name + 10-digit mobile number, no photo required)
router.get('/kitchen-staff', async (req, res, next) => {
  try {
    const list = await KitchenStaff.findAll({
      where: { hotelId: req.tenantId },
      order: [['createdAt', 'ASC']],
    });
    sendSuccess(res, list, 'Kitchen staff retrieved successfully');
  } catch (error) {
    next(error);
  }
});

router.post('/kitchen-staff', async (req, res, next) => {
  try {
    const name = String(req.body?.name || '').trim();
    const digits = String(req.body?.phone || '').replace(/\D/g, '');
    const roleLabel =
      String(req.body?.roleLabel || '').trim() || 'Kitchen Staff';

    if (name.length < 2) {
      throw new ValidationError('Staff name must be at least 2 characters.');
    }
    if (digits.length < 10) {
      throw new ValidationError('Valid 10-digit mobile number is required.');
    }
    const phone = digits.slice(-10);

    const created = await KitchenStaff.create({
      hotelId: req.tenantId,
      name,
      phone,
      roleLabel,
      isActive: true,
    });
    sendCreated(res, created, 'Kitchen staff added successfully');
  } catch (error) {
    next(error);
  }
});

router.put('/kitchen-staff/:id', async (req, res, next) => {
  try {
    const staff = await KitchenStaff.findOne({
      where: { id: String(req.params.id), hotelId: req.tenantId },
    });
    if (!staff) {
      throw new NotFoundError('Kitchen staff member not found');
    }

    const patch = {};
    if (req.body?.name !== undefined) {
      const name = String(req.body.name).trim();
      if (name.length < 2) {
        throw new ValidationError('Staff name must be at least 2 characters.');
      }
      patch.name = name;
    }
    if (req.body?.phone !== undefined) {
      const digits = String(req.body.phone).replace(/\D/g, '');
      if (digits.length < 10) {
        throw new ValidationError('Valid 10-digit mobile number is required.');
      }
      patch.phone = digits.slice(-10);
    }
    if (req.body?.roleLabel !== undefined) {
      patch.roleLabel = String(req.body.roleLabel).trim() || 'Kitchen Staff';
    }
    if (req.body?.isActive !== undefined) {
      patch.isActive = Boolean(req.body.isActive);
    }

    await staff.update(patch);
    sendSuccess(res, staff, 'Kitchen staff updated successfully');
  } catch (error) {
    next(error);
  }
});

router.delete('/kitchen-staff/:id', async (req, res, next) => {
  try {
    const deleted = await KitchenStaff.destroy({
      where: { id: String(req.params.id), hotelId: req.tenantId },
    });
    if (!deleted) {
      throw new NotFoundError('Kitchen staff member not found');
    }
    sendSuccess(res, { deleted: true }, 'Kitchen staff removed successfully');
  } catch (error) {
    next(error);
  }
});

// Waiters CRUD (optional photo, name, 10-digit mobile number)
router.get('/waiters', async (req, res, next) => {
  try {
    const list = await Waiter.findAll({
      where: { hotelId: req.tenantId },
      order: [['createdAt', 'ASC']],
    });
    sendSuccess(res, list, 'Waiters retrieved successfully');
  } catch (error) {
    next(error);
  }
});

router.post('/waiters', async (req, res, next) => {
  try {
    const name = String(req.body?.name || '').trim();
    const digits = String(req.body?.phone || '').replace(/\D/g, '');
    const photoUrl = req.body?.photoUrl
      ? String(req.body.photoUrl).trim()
      : null;

    if (name.length < 2) {
      throw new ValidationError('Waiter name must be at least 2 characters.');
    }
    if (digits.length < 10) {
      throw new ValidationError('Valid 10-digit mobile number is required.');
    }
    const phone = digits.slice(-10);

    const created = await Waiter.create({
      hotelId: req.tenantId,
      name,
      phone,
      photoUrl: photoUrl || null,
      isActive: req.body?.isActive !== false,
    });
    sendCreated(res, created, 'Waiter added successfully');
  } catch (error) {
    next(error);
  }
});

router.put('/waiters/:id', async (req, res, next) => {
  try {
    const waiter = await Waiter.findOne({
      where: { id: String(req.params.id), hotelId: req.tenantId },
    });
    if (!waiter) {
      throw new NotFoundError('Waiter not found');
    }

    const patch = {};
    if (req.body?.name !== undefined) {
      const name = String(req.body.name).trim();
      if (name.length < 2) {
        throw new ValidationError('Waiter name must be at least 2 characters.');
      }
      patch.name = name;
    }
    if (req.body?.phone !== undefined) {
      const digits = String(req.body.phone).replace(/\D/g, '');
      if (digits.length < 10) {
        throw new ValidationError('Valid 10-digit mobile number is required.');
      }
      patch.phone = digits.slice(-10);
    }
    if (req.body?.photoUrl !== undefined) {
      patch.photoUrl = req.body.photoUrl
        ? String(req.body.photoUrl).trim()
        : null;
    }
    if (req.body?.isActive !== undefined) {
      patch.isActive = Boolean(req.body.isActive);
    }

    await waiter.update(patch);
    sendSuccess(res, waiter, 'Waiter updated successfully');
  } catch (error) {
    next(error);
  }
});

router.delete('/waiters/:id', async (req, res, next) => {
  try {
    const deleted = await Waiter.destroy({
      where: { id: String(req.params.id), hotelId: req.tenantId },
    });
    if (!deleted) {
      throw new NotFoundError('Waiter not found');
    }
    sendSuccess(res, { deleted: true }, 'Waiter removed successfully');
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
