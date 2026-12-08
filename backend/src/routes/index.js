const { Router } = require('express');
const { sequelize } = require('../config/database');
const { sendSuccess } = require('../core/utils/response');
const { adminRoutes } = require('../modules/admin/routes/admin.routes');
const { authRoutes } = require('../modules/auth/routes/auth.routes');
const { customerRoutes } = require('../modules/customers/routes/customer.routes');
const { publicRoutes } = require('../modules/customers/routes/public.routes');
const { vendorRoutes } = require('../modules/vendors/routes/vendors.routes');

const router = Router();

/**
 * @swagger
 * /health:
 *   get:
 *     summary: Health check endpoint
 *     tags: [System]
 *     responses:
 *       200:
 *         description: Service and database health status
 */
router.get('/health', async (_req, res, next) => {
  try {
    await sequelize.authenticate();
    sendSuccess(
      res,
      {
        status: 'ok',
        database: 'connected',
        timestamp: new Date().toISOString(),
      },
      'HotelFlow API is healthy',
    );
  } catch (error) {
    next(error);
  }
});

router.use('/auth', authRoutes);
router.use('/admin', adminRoutes);
router.use('/vendor', vendorRoutes);
router.use('/public', publicRoutes);
router.use('/customer', customerRoutes);

module.exports = { apiV1Router: router };
