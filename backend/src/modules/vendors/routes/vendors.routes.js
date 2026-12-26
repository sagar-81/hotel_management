const crypto = require('crypto');
const fs = require('fs/promises');
const path = require('path');
const { Router } = require('express');
const { UserRole } = require('../../../core/constants/roles');
const {
  ConflictError,
  NotFoundError,
  ValidationError,
} = require('../../../core/errors/AppError');
const { hashPassword } = require('../../../core/utils/password');
const { startOfDay } = require('../../../core/utils/dateRange');
const { sendCreated, sendSuccess } = require('../../../core/utils/response');
const { Op } = require('sequelize');
const { getSocketIO } = require('../../../realtime/socket');
const {
  DiningTable,
  Hotel,
  HotelUser,
  KitchenStaff,
  Order,
  sequelize,
  User,
  Waiter,
} = require('../../../database/models');
const { couponService } = require('../../coupons/coupon.service');
const { gallaService } = require('../../galla/galla.service');
const { khataService } = require('../../khata/khata.service');
const { translateDishToLocal } = require('../../menu/services/dish-translator.service');
const { staffPayrollService } = require('../../staff-payroll/staff-payroll.service');
const {
  authenticate,
  authorizeRoles,
  requireTenantAccess,
  requireVendorPermission,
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
  authorizeRoles(
    UserRole.HOTEL_VENDOR,
    UserRole.WAITER,
    UserRole.KITCHEN_STAFF,
    UserRole.ADMIN,
  ),
  requireTenantAccess({ paramKey: 'hotelId' }),
);

const requireManagerOrAdmin = authorizeRoles(
  UserRole.HOTEL_VENDOR,
  UserRole.ADMIN,
);

const requireManagerOnWrite = (req, res, next) =>
  req.method === 'GET' ? next() : requireManagerOrAdmin(req, res, next);

function enforceModulePermission(moduleKey) {
  return (req, res, next) => {
    const action =
      req.method === 'GET'
        ? 'view'
        : req.method === 'POST'
          ? 'add'
          : req.method === 'DELETE'
            ? 'delete'
            : 'edit';
    return requireVendorPermission(moduleKey, action)(req, res, next);
  };
}

function formatStaffView(record) {
  const plain = record.toJSON ? record.toJSON() : { ...record };
  const userObj = plain.user || null;
  delete plain.user;
  return {
    ...plain,
    loginEmail: userObj?.email ?? null,
    hasLoginAccess: Boolean(plain.userId && userObj),
  };
}

async function upsertStaffLoginUser({
  hotelId,
  existingUserId,
  role,
  name,
  phone,
  isActive,
  loginEmail,
  loginPassword,
  transaction,
}) {
  const cleanEmail = loginEmail ? String(loginEmail).trim().toLowerCase() : '';
  const rawPass = loginPassword ? String(loginPassword) : '';

  if (!cleanEmail && !rawPass && !existingUserId) {
    return null;
  }

  if (existingUserId) {
    const user = await User.findByPk(existingUserId, { transaction });
    if (user) {
      const userPatch = {
        fullName: name,
        phone,
        isActive: isActive !== false,
      };
      if (cleanEmail && cleanEmail !== user.email) {
        const dup = await User.findOne({
          where: { email: cleanEmail, id: { [Op.ne]: user.id } },
          transaction,
        });
        if (dup) {
          throw new ConflictError('A login account with this email already exists.');
        }
        userPatch.email = cleanEmail;
      }
      if (rawPass) {
        if (rawPass.length < 8) {
          throw new ValidationError('Login password must be at least 8 characters.');
        }
        userPatch.passwordHash = await hashPassword(rawPass);
      }
      await user.update(userPatch, { transaction });
      return user.id;
    }
  }

  if (!cleanEmail) {
    return existingUserId ?? null;
  }
  if (!/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(cleanEmail)) {
    throw new ValidationError('Please provide a valid login email for staff access.');
  }
  if (rawPass.length < 8) {
    throw new ValidationError('Staff login password must be at least 8 characters.');
  }

  const existing = await User.findOne({ where: { email: cleanEmail }, transaction });
  if (existing) {
    throw new ConflictError('A login account with this email already exists.');
  }

  const passwordHash = await hashPassword(rawPass);
  const createdUser = await User.create(
    {
      email: cleanEmail,
      passwordHash,
      fullName: name,
      phone,
      role,
      isActive: isActive !== false,
    },
    { transaction },
  );

  await HotelUser.create(
    {
      hotelId,
      userId: createdUser.id,
      isPrimaryOwner: false,
      isActive: true,
    },
    { transaction },
  );

  return createdUser.id;
}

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
router.get('/dashboard', requireManagerOrAdmin, (req, res, next) =>
  vendorsController.getDashboard(req, res, next),
);

/**
 * Logged-in Waiter / Kitchen Staff / Vendor own profile + photo + stats.
 */
router.get('/staff/me', async (req, res, next) => {
  try {
    const [user, hotel, waiterProfile, kitchenProfile] = await Promise.all([
      User.findByPk(req.user.id, {
        attributes: ['id', 'email', 'fullName', 'phone', 'role', 'isActive'],
      }),
      Hotel.findByPk(req.tenantId, {
        attributes: ['id', 'name', 'hotelCode', 'logoUrl', 'address', 'city'],
      }),
      Waiter.findOne({
        where: { hotelId: req.tenantId, userId: req.user.id },
        include: [
          {
            model: DiningTable,
            as: 'assignedTables',
            attributes: ['id', 'tableNumber', 'capacity'],
            required: false,
          },
        ],
      }),
      KitchenStaff.findOne({
        where: { hotelId: req.tenantId, userId: req.user.id },
      }),
    ]);

    let stats = {
      todayOrders: 0,
      todayCompletedOrders: 0,
      activeOrders: 0,
      readyToServeOrders: 0,
      completedOrders: 0,
      totalOrders: 0,
    };
    if (waiterProfile) {
      const todayStart = startOfDay(new Date());
      const completedStatuses = ['SERVED', 'PAYMENT_PENDING', 'PAID'];
      const activeStatuses = ['PENDING', 'ACCEPTED', 'PREPARING', 'READY'];
      const [
        todayOrders,
        todayCompletedOrders,
        activeOrders,
        readyToServeOrders,
        completedOrders,
        totalOrders,
      ] = await Promise.all([
        Order.count({
          where: {
            hotelId: req.tenantId,
            waiterId: waiterProfile.id,
            createdAt: { [Op.gte]: todayStart },
          },
        }),
        Order.count({
          where: {
            hotelId: req.tenantId,
            waiterId: waiterProfile.id,
            status: { [Op.in]: completedStatuses },
            createdAt: { [Op.gte]: todayStart },
          },
        }),
        Order.count({
          where: {
            hotelId: req.tenantId,
            waiterId: waiterProfile.id,
            status: { [Op.in]: activeStatuses },
          },
        }),
        Order.count({
          where: {
            hotelId: req.tenantId,
            waiterId: waiterProfile.id,
            status: 'READY',
          },
        }),
        Order.count({
          where: {
            hotelId: req.tenantId,
            waiterId: waiterProfile.id,
            status: { [Op.in]: completedStatuses },
          },
        }),
        Order.count({
          where: { hotelId: req.tenantId, waiterId: waiterProfile.id },
        }),
      ]);
      stats = {
        todayOrders,
        todayCompletedOrders,
        activeOrders,
        readyToServeOrders,
        completedOrders,
        totalOrders,
      };
    }

    sendSuccess(
      res,
      {
        user,
        hotel,
        waiterProfile,
        kitchenProfile,
        stats,
      },
      'Staff profile retrieved successfully',
    );
  } catch (error) {
    next(error);
  }
});

router.patch('/staff/me', async (req, res, next) => {
  try {
    const user = await User.findByPk(req.user.id);
    if (!user) throw new NotFoundError('User not found');

    const waiterProfile = await Waiter.findOne({
      where: { hotelId: req.tenantId, userId: req.user.id },
    });
    const kitchenProfile = await KitchenStaff.findOne({
      where: { hotelId: req.tenantId, userId: req.user.id },
    });

    const name = req.body?.name ? String(req.body.name).trim() : undefined;
    const phoneDigits = req.body?.phone
      ? String(req.body.phone).replace(/\D/g, '')
      : undefined;
    const phone =
      phoneDigits && phoneDigits.length >= 10
        ? phoneDigits.slice(-10)
        : undefined;
    const photoUrl =
      req.body?.photoUrl !== undefined
        ? req.body.photoUrl
          ? String(req.body.photoUrl).trim()
          : null
        : undefined;
    const isOnline =
      req.body?.isOnline !== undefined ? Boolean(req.body.isOnline) : undefined;

    await sequelize.transaction(async (transaction) => {
      if (name || phone) {
        await user.update(
          {
            ...(name ? { fullName: name } : {}),
            ...(phone ? { phone } : {}),
          },
          { transaction },
        );
      }
      if (waiterProfile) {
        await waiterProfile.update(
          {
            ...(name ? { name } : {}),
            ...(phone ? { phone } : {}),
            ...(photoUrl !== undefined ? { photoUrl } : {}),
            ...(isOnline !== undefined ? { isOnline } : {}),
          },
          { transaction },
        );
      }
      if (kitchenProfile) {
        await kitchenProfile.update(
          {
            ...(name ? { name } : {}),
            ...(phone ? { phone } : {}),
          },
          { transaction },
        );
      }
    });

    if (waiterProfile && isOnline !== undefined) {
      const io = getSocketIO();
      if (io) {
        io.to(`hotel:${req.tenantId}`).emit('waiter:availability_updated', {
          waiterId: waiterProfile.id,
          userId: req.user.id,
          name: waiterProfile.name,
          isOnline: waiterProfile.isOnline,
        });
      }
    }

    sendSuccess(
      res,
      { user, waiterProfile, kitchenProfile },
      'Profile updated successfully',
    );
  } catch (error) {
    next(error);
  }
});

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
  requireManagerOrAdmin,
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
      { url: publicPath, absoluteUrl: fullUrl, path: publicPath, fileName },
      'Image uploaded successfully',
    );
  } catch (error) {
    next(error);
  }
});

// Dynamic Billing Settings (GST toggle & Platform Fee)
router.get('/billing-settings', requireManagerOrAdmin, async (req, res, next) => {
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

router.put('/billing-settings', requireManagerOrAdmin, async (req, res, next) => {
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
router.get('/coupons', requireManagerOrAdmin, async (req, res, next) => {
  try {
    const coupons = await couponService.listByHotel(req.tenantId);
    sendSuccess(res, coupons, 'Coupons retrieved successfully');
  } catch (error) {
    next(error);
  }
});

router.post('/coupons', requireManagerOrAdmin, async (req, res, next) => {
  try {
    const coupon = await couponService.create(req.tenantId, req.body);
    sendCreated(res, coupon, 'Coupon created successfully');
  } catch (error) {
    next(error);
  }
});

router.put('/coupons/:id', requireManagerOrAdmin, async (req, res, next) => {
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

router.delete('/coupons/:id', requireManagerOrAdmin, async (req, res, next) => {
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

// Kitchen Staff CRUD (name + 10-digit mobile number + optional restricted login)
router.get('/kitchen-staff', async (req, res, next) => {
  try {
    const list = await KitchenStaff.findAll({
      where: { hotelId: req.tenantId },
      include: [
        { model: User, as: 'user', attributes: ['id', 'email', 'isActive'], required: false },
      ],
      order: [['createdAt', 'ASC']],
    });
    sendSuccess(res, list.map(formatStaffView), 'Kitchen staff retrieved successfully');
  } catch (error) {
    next(error);
  }
});

router.post('/kitchen-staff', requireManagerOrAdmin, async (req, res, next) => {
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

    const created = await sequelize.transaction(async (transaction) => {
      const userId = await upsertStaffLoginUser({
        hotelId: req.tenantId,
        existingUserId: null,
        role: UserRole.KITCHEN_STAFF,
        name,
        phone,
        isActive: req.body?.isActive !== false,
        loginEmail: req.body?.loginEmail,
        loginPassword: req.body?.loginPassword,
        transaction,
      });

      return KitchenStaff.create(
        {
          hotelId: req.tenantId,
          userId,
          name,
          phone,
          roleLabel,
          isActive: req.body?.isActive !== false,
        },
        { transaction },
      );
    });

    const full = await KitchenStaff.findByPk(created.id, {
      include: [{ model: User, as: 'user', attributes: ['id', 'email', 'isActive'], required: false }],
    });
    sendCreated(res, formatStaffView(full || created), 'Kitchen staff added successfully');
  } catch (error) {
    next(error);
  }
});

router.put('/kitchen-staff/:id', requireManagerOrAdmin, async (req, res, next) => {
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
    if (req.body?.isOnline !== undefined) {
      patch.isOnline = Boolean(req.body.isOnline);
    }

    await sequelize.transaction(async (transaction) => {
      const userId = await upsertStaffLoginUser({
        hotelId: req.tenantId,
        existingUserId: staff.userId,
        role: UserRole.KITCHEN_STAFF,
        name: patch.name ?? staff.name,
        phone: patch.phone ?? staff.phone,
        isActive: patch.isActive !== undefined ? patch.isActive : staff.isActive,
        loginEmail: req.body?.loginEmail,
        loginPassword: req.body?.loginPassword,
        transaction,
      });
      if (userId) patch.userId = userId;
      await staff.update(patch, { transaction });
    });

    const full = await KitchenStaff.findByPk(staff.id, {
      include: [{ model: User, as: 'user', attributes: ['id', 'email', 'isActive'], required: false }],
    });
    sendSuccess(res, formatStaffView(full || staff), 'Kitchen staff updated successfully');
  } catch (error) {
    next(error);
  }
});

router.delete('/kitchen-staff/:id', requireManagerOrAdmin, async (req, res, next) => {
  try {
    const staff = await KitchenStaff.findOne({
      where: { id: String(req.params.id), hotelId: req.tenantId },
    });
    if (!staff) {
      throw new NotFoundError('Kitchen staff member not found');
    }
    await sequelize.transaction(async (transaction) => {
      if (staff.userId) {
        await User.update({ isActive: false }, { where: { id: staff.userId }, transaction });
      }
      await staff.destroy({ transaction });
    });
    sendSuccess(res, { deleted: true }, 'Kitchen staff removed successfully');
  } catch (error) {
    next(error);
  }
});

// Waiters CRUD (photo, name, 10-digit mobile + optional restricted login)
router.get('/waiters', async (req, res, next) => {
  try {
    const list = await Waiter.findAll({
      where: { hotelId: req.tenantId },
      include: [
        { model: User, as: 'user', attributes: ['id', 'email', 'isActive'], required: false },
      ],
      order: [['createdAt', 'ASC']],
    });
    sendSuccess(res, list.map(formatStaffView), 'Waiters retrieved successfully');
  } catch (error) {
    next(error);
  }
});

router.post('/waiters', requireManagerOrAdmin, async (req, res, next) => {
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

    const created = await sequelize.transaction(async (transaction) => {
      const userId = await upsertStaffLoginUser({
        hotelId: req.tenantId,
        existingUserId: null,
        role: UserRole.WAITER,
        name,
        phone,
        isActive: req.body?.isActive !== false,
        loginEmail: req.body?.loginEmail,
        loginPassword: req.body?.loginPassword,
        transaction,
      });

      return Waiter.create(
        {
          hotelId: req.tenantId,
          userId,
          name,
          phone,
          photoUrl: photoUrl || null,
          isActive: req.body?.isActive !== false,
        },
        { transaction },
      );
    });

    const full = await Waiter.findByPk(created.id, {
      include: [{ model: User, as: 'user', attributes: ['id', 'email', 'isActive'], required: false }],
    });
    sendCreated(res, formatStaffView(full || created), 'Waiter added successfully');
  } catch (error) {
    next(error);
  }
});

router.put('/waiters/:id', requireManagerOrAdmin, async (req, res, next) => {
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
    if (req.body?.isOnline !== undefined) {
      patch.isOnline = Boolean(req.body.isOnline);
    }

    await sequelize.transaction(async (transaction) => {
      const userId = await upsertStaffLoginUser({
        hotelId: req.tenantId,
        existingUserId: waiter.userId,
        role: UserRole.WAITER,
        name: patch.name ?? waiter.name,
        phone: patch.phone ?? waiter.phone,
        isActive: patch.isActive !== undefined ? patch.isActive : waiter.isActive,
        loginEmail: req.body?.loginEmail,
        loginPassword: req.body?.loginPassword,
        transaction,
      });
      if (userId) patch.userId = userId;
      await waiter.update(patch, { transaction });
    });

    const full = await Waiter.findByPk(waiter.id, {
      include: [{ model: User, as: 'user', attributes: ['id', 'email', 'isActive'], required: false }],
    });
    sendSuccess(res, formatStaffView(full || waiter), 'Waiter updated successfully');
  } catch (error) {
    next(error);
  }
});

router.delete('/waiters/:id', requireManagerOrAdmin, async (req, res, next) => {
  try {
    const waiter = await Waiter.findOne({
      where: { id: String(req.params.id), hotelId: req.tenantId },
    });
    if (!waiter) {
      throw new NotFoundError('Waiter not found');
    }
    await sequelize.transaction(async (transaction) => {
      if (waiter.userId) {
        await User.update({ isActive: false }, { where: { id: waiter.userId }, transaction });
      }
      await waiter.destroy({ transaction });
    });
    sendSuccess(res, { deleted: true }, 'Waiter removed successfully');
  } catch (error) {
    next(error);
  }
});

router.use('/categories', requireManagerOnWrite, enforceModulePermission('menu'), categoryRoutes);
router.use('/products', requireManagerOnWrite, enforceModulePermission('menu'), productRoutes);
router.use('/tables', requireManagerOnWrite, enforceModulePermission('tables'), tableRoutes);
router.use('/orders', enforceModulePermission('orders'), vendorOrderRoutes);
router.use('/payments', requireManagerOrAdmin, enforceModulePermission('payments'), vendorPaymentRoutes);

router.get('/khata', requireManagerOrAdmin, async (req, res, next) => {
  try {
    const data = await khataService.listVendorKhata(req.tenantId, {
      search: req.query?.search,
      phone: req.query?.phone,
    });
    sendSuccess(res, data, 'Khata ledger retrieved successfully');
  } catch (error) {
    next(error);
  }
});

router.post('/khata/settle', requireManagerOrAdmin, async (req, res, next) => {
  try {
    const entry = await khataService.settleCustomerKhata(
      req.tenantId,
      req.user?.id ?? null,
      req.body,
    );
    sendCreated(res, entry, 'Khata payment recorded successfully');
  } catch (error) {
    next(error);
  }
});

// Daily Galla (Cash Drawer) & Expense Tally
router.get('/galla', requireManagerOrAdmin, async (req, res, next) => {
  try {
    const data = await gallaService.getDailyGalla(req.tenantId, req.query?.date);
    sendSuccess(res, data, 'Daily Galla summary retrieved successfully');
  } catch (error) {
    next(error);
  }
});

router.post('/galla/opening', requireManagerOrAdmin, async (req, res, next) => {
  try {
    const data = await gallaService.setOpeningCash(
      req.tenantId,
      req.body?.date,
      req.body?.openingCash,
    );
    sendSuccess(res, data, 'Opening cash updated');
  } catch (error) {
    next(error);
  }
});

router.post('/galla/expenses', requireManagerOrAdmin, async (req, res, next) => {
  try {
    const data = await gallaService.addExpense(
      req.tenantId,
      req.user?.id ?? null,
      req.body || {},
    );
    sendCreated(res, data, 'Expense recorded successfully');
  } catch (error) {
    next(error);
  }
});

router.delete('/galla/expenses/:id', requireManagerOrAdmin, async (req, res, next) => {
  try {
    const data = await gallaService.deleteExpense(req.tenantId, String(req.params.id));
    sendSuccess(res, data, 'Expense deleted successfully');
  } catch (error) {
    next(error);
  }
});

router.post('/galla/close', requireManagerOrAdmin, async (req, res, next) => {
  try {
    const data = await gallaService.closeDailyGalla(
      req.tenantId,
      req.user?.id ?? null,
      req.body || {},
    );
    sendSuccess(res, data, 'Daily Galla closed & tallied');
  } catch (error) {
    next(error);
  }
});

// Staff Attendance & Advance (Pagar + Uchal)
router.get('/staff-payroll', requireManagerOrAdmin, async (req, res, next) => {
  try {
    const data = await staffPayrollService.getPayrollSummary(req.tenantId, {
      month: req.query?.month,
      date: req.query?.date,
    });
    sendSuccess(res, data, 'Staff payroll & attendance retrieved');
  } catch (error) {
    next(error);
  }
});

router.post('/staff-payroll/attendance', requireManagerOrAdmin, async (req, res, next) => {
  try {
    const data = await staffPayrollService.markAttendance(req.tenantId, req.body || {});
    sendSuccess(res, data, 'Attendance saved');
  } catch (error) {
    next(error);
  }
});

router.post('/staff-payroll/advances', requireManagerOrAdmin, async (req, res, next) => {
  try {
    const data = await staffPayrollService.addAdvance(
      req.tenantId,
      req.user?.id ?? null,
      req.body || {},
    );
    sendCreated(res, data, 'Staff advance recorded');
  } catch (error) {
    next(error);
  }
});

router.patch('/staff-payroll/salary', requireManagerOrAdmin, async (req, res, next) => {
  try {
    const data = await staffPayrollService.updateMonthlySalary(req.tenantId, req.body || {});
    sendSuccess(res, data, 'Monthly salary updated');
  } catch (error) {
    next(error);
  }
});

// Missing Guests WhatsApp Recall & VIP Directory
router.get('/guests/recall', requireManagerOrAdmin, async (req, res, next) => {
  try {
    const missingDays = Math.max(1, Number.parseInt(req.query?.days, 10) || 30);
    const orders = await Order.findAll({
      where: {
        hotelId: req.tenantId,
        customerPhone: { [Op.ne]: null },
      },
      attributes: ['customerName', 'customerPhone', 'totalAmount', 'status', 'createdAt'],
      order: [['createdAt', 'DESC']],
      limit: 1000,
    });

    const byPhone = new Map();
    const nowMs = Date.now();
    for (const o of orders) {
      const digits = String(o.customerPhone || '').replace(/\D/g, '');
      if (digits.length < 10) continue;
      const phone = digits.slice(-10);
      if (!byPhone.has(phone)) {
        byPhone.set(phone, {
          customerPhone: phone,
          customerName: o.customerName || 'Guest',
          visitCount: 0,
          totalSpentCents: 0,
          lastVisitAt: o.createdAt,
        });
      }
      const bucket = byPhone.get(phone);
      if (o.customerName && (!bucket.customerName || bucket.customerName === 'Guest')) {
        bucket.customerName = o.customerName;
      }
      bucket.visitCount += 1;
      if (o.status === 'PAID') {
        bucket.totalSpentCents += Math.round(Number(o.totalAmount || 0) * 100);
      }
      if (new Date(o.createdAt) > new Date(bucket.lastVisitAt)) {
        bucket.lastVisitAt = o.createdAt;
      }
    }

    const guests = Array.from(byPhone.values()).map((g) => {
      const daysSince = Math.max(
        0,
        Math.floor((nowMs - new Date(g.lastVisitAt).getTime()) / (24 * 60 * 60 * 1000)),
      );
      return {
        customerPhone: g.customerPhone,
        customerName: g.customerName,
        visitCount: g.visitCount,
        totalSpent: (g.totalSpentCents / 100).toFixed(2),
        lastVisitAt: g.lastVisitAt,
        daysSinceLastVisit: daysSince,
        isMissing: daysSince >= missingDays,
        isVip: g.visitCount >= 3,
      };
    });

    guests.sort((a, b) => b.daysSinceLastVisit - a.daysSinceLastVisit);
    sendSuccess(
      res,
      {
        missingThresholdDays: missingDays,
        summary: {
          totalGuests: guests.length,
          missingCount: guests.filter((g) => g.isMissing).length,
          vipCount: guests.filter((g) => g.isVip).length,
        },
        guests,
      },
      'Guest recall directory retrieved',
    );
  } catch (error) {
    next(error);
  }
});

// Auto Marathi / Hindi Dish Translator
router.post('/products/translate-local', requireManagerOrAdmin, async (req, res, next) => {
  try {
    const result = translateDishToLocal(req.body?.name);
    sendSuccess(res, result, 'Dish translated to Marathi/Hindi script');
  } catch (error) {
    next(error);
  }
});
router.use('/notifications', vendorNotificationRoutes);
router.use('/reports', requireManagerOrAdmin, enforceModulePermission('reports'), vendorReportRoutes);

// Sub-Vendor Access & Permissions CRUD
router.get(
  '/sub-vendors',
  requireManagerOrAdmin,
  enforceModulePermission('subVendors'),
  async (req, res, next) => {
    try {
      const rows = await HotelUser.findAll({
        where: { hotelId: req.tenantId, isPrimaryOwner: false },
        include: [
          {
            model: User,
            as: 'user',
            attributes: ['id', 'fullName', 'email', 'phone', 'isActive', 'role'],
          },
        ],
        order: [['createdAt', 'DESC']],
      });
      const list = rows.map((r) => ({
        id: r.id,
        userId: r.userId,
        fullName: r.user?.fullName ?? '',
        email: r.user?.email ?? '',
        phone: r.user?.phone ?? null,
        isActive: Boolean(r.isActive && r.user?.isActive),
        isPrimaryOwner: Boolean(r.isPrimaryOwner),
        permissions: r.permissions ?? {},
        createdAt: r.createdAt,
      }));
      sendSuccess(res, list, 'Sub-vendors retrieved successfully');
    } catch (error) {
      next(error);
    }
  },
);

router.post(
  '/sub-vendors',
  requireManagerOrAdmin,
  enforceModulePermission('subVendors'),
  async (req, res, next) => {
    try {
      const fullName = String(req.body?.fullName || '').trim();
      const email = String(req.body?.email || '').trim().toLowerCase();
      const phone = req.body?.phone ? String(req.body.phone).trim() : null;
      const password = String(req.body?.password || '');
      const permissions =
        req.body?.permissions && typeof req.body.permissions === 'object'
          ? req.body.permissions
          : {};

      if (fullName.length < 2) {
        throw new ValidationError('Full name must be at least 2 characters.');
      }
      if (!email.includes('@')) {
        throw new ValidationError('Valid login email is required.');
      }
      if (password.length < 6) {
        throw new ValidationError('Password must be at least 6 characters.');
      }

      const existing = await User.findOne({ where: { email } });
      if (existing) {
        throw new ConflictError('An account with this email already exists.');
      }

      const passwordHash = await hashPassword(password);
      const created = await sequelize.transaction(async (transaction) => {
        const user = await User.create(
          {
            fullName,
            email,
            phone,
            passwordHash,
            role: UserRole.HOTEL_VENDOR,
            isActive: true,
          },
          { transaction },
        );
        const membership = await HotelUser.create(
          {
            hotelId: req.tenantId,
            userId: user.id,
            isPrimaryOwner: false,
            isActive: true,
            permissions,
          },
          { transaction },
        );
        return { user, membership };
      });

      sendCreated(
        res,
        {
          id: created.membership.id,
          userId: created.user.id,
          fullName: created.user.fullName,
          email: created.user.email,
          phone: created.user.phone,
          isActive: true,
          isPrimaryOwner: false,
          permissions: created.membership.permissions ?? {},
        },
        'Sub-vendor created successfully',
      );
    } catch (error) {
      next(error);
    }
  },
);

router.put(
  '/sub-vendors/:id',
  requireManagerOrAdmin,
  enforceModulePermission('subVendors'),
  async (req, res, next) => {
    try {
      const membership = await HotelUser.findOne({
        where: {
          id: String(req.params.id),
          hotelId: req.tenantId,
          isPrimaryOwner: false,
        },
        include: [{ model: User, as: 'user' }],
      });
      if (!membership || !membership.user) {
        throw new NotFoundError('Sub-vendor not found');
      }

      const userPatch = {};
      if (req.body?.fullName !== undefined) {
        userPatch.fullName = String(req.body.fullName).trim();
      }
      if (req.body?.phone !== undefined) {
        userPatch.phone = req.body.phone ? String(req.body.phone).trim() : null;
      }
      if (req.body?.password && String(req.body.password).length >= 6) {
        userPatch.passwordHash = await hashPassword(String(req.body.password));
      }
      if (req.body?.isActive !== undefined) {
        userPatch.isActive = Boolean(req.body.isActive);
      }

      const memberPatch = {};
      if (req.body?.isActive !== undefined) {
        memberPatch.isActive = Boolean(req.body.isActive);
      }
      if (req.body?.permissions && typeof req.body.permissions === 'object') {
        memberPatch.permissions = req.body.permissions;
      }

      await sequelize.transaction(async (transaction) => {
        if (Object.keys(userPatch).length > 0) {
          await membership.user.update(userPatch, { transaction });
        }
        if (Object.keys(memberPatch).length > 0) {
          await membership.update(memberPatch, { transaction });
        }
      });

      sendSuccess(
        res,
        {
          id: membership.id,
          userId: membership.userId,
          fullName: membership.user.fullName,
          email: membership.user.email,
          phone: membership.user.phone,
          isActive: Boolean(membership.isActive && membership.user.isActive),
          isPrimaryOwner: false,
          permissions: membership.permissions ?? {},
        },
        'Sub-vendor updated successfully',
      );
    } catch (error) {
      next(error);
    }
  },
);

router.delete(
  '/sub-vendors/:id',
  requireManagerOrAdmin,
  enforceModulePermission('subVendors'),
  async (req, res, next) => {
    try {
      const membership = await HotelUser.findOne({
        where: {
          id: String(req.params.id),
          hotelId: req.tenantId,
          isPrimaryOwner: false,
        },
        include: [{ model: User, as: 'user' }],
      });
      if (!membership) {
        throw new NotFoundError('Sub-vendor not found');
      }

      await sequelize.transaction(async (transaction) => {
        await membership.update({ isActive: false }, { transaction });
        if (membership.user) {
          await membership.user.update({ isActive: false }, { transaction });
        }
      });

      sendSuccess(res, { id: membership.id }, 'Sub-vendor removed successfully');
    } catch (error) {
      next(error);
    }
  },
);

router.use('/', vendorSupportRoutes);

module.exports = { vendorRoutes: router };
