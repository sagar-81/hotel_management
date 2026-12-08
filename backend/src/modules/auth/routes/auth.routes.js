const { Router } = require('express');
const { authenticate } = require('../../../core/middleware/auth.middleware');
const { authRateLimiter } = require('../../../core/middleware/rateLimit.middleware');
const { validateRequest } = require('../../../core/middleware/validate.middleware');
const { authController } = require('../controllers/auth.controller');
const {
  forgotPasswordSchema,
  loginSchema,
  logoutSchema,
  refreshTokenSchema,
  registerCustomerSchema,
} = require('../validators/auth.validator');

const router = Router();

/**
 * @swagger
 * tags:
 *   name: Auth
 *   description: Authentication and session management
 */

/**
 * @swagger
 * /auth/admin/login:
 *   post:
 *     summary: Admin login
 *     tags: [Auth]
 *     requestBody:
 *       required: true
 *       content:
 *         application/json:
 *           schema:
 *             type: object
 *             required: [email, password]
 *             properties:
 *               email: { type: string, format: email }
 *               password: { type: string }
 *     responses:
 *       200:
 *         description: Admin login successful
 *       401:
 *         description: Invalid credentials
 */
router.post(
  '/admin/login',
  authRateLimiter,
  validateRequest({ body: loginSchema }),
  (req, res, next) => authController.adminLogin(req, res, next),
);

/**
 * @swagger
 * /auth/vendor/login:
 *   post:
 *     summary: Hotel vendor login
 *     tags: [Auth]
 *     requestBody:
 *       required: true
 *       content:
 *         application/json:
 *           schema:
 *             type: object
 *             required: [email, password]
 *             properties:
 *               email: { type: string, format: email }
 *               password: { type: string }
 *     responses:
 *       200:
 *         description: Vendor login successful
 */
router.post(
  '/vendor/login',
  authRateLimiter,
  validateRequest({ body: loginSchema }),
  (req, res, next) => authController.vendorLogin(req, res, next),
);

/**
 * @swagger
 * /auth/customer/login:
 *   post:
 *     summary: Customer login
 *     tags: [Auth]
 *     requestBody:
 *       required: true
 *       content:
 *         application/json:
 *           schema:
 *             type: object
 *             required: [email, password]
 *             properties:
 *               email: { type: string, format: email }
 *               password: { type: string }
 *     responses:
 *       200:
 *         description: Customer login successful
 */
router.post(
  '/customer/login',
  authRateLimiter,
  validateRequest({ body: loginSchema }),
  (req, res, next) => authController.customerLogin(req, res, next),
);

/**
 * @swagger
 * /auth/customer/register:
 *   post:
 *     summary: Register a new customer account
 *     tags: [Auth]
 *     requestBody:
 *       required: true
 *       content:
 *         application/json:
 *           schema:
 *             type: object
 *             required: [email, password, fullName]
 *             properties:
 *               email: { type: string, format: email }
 *               password: { type: string, minLength: 8 }
 *               fullName: { type: string }
 *               phone: { type: string }
 *     responses:
 *       201:
 *         description: Customer registration successful
 */
router.post(
  '/customer/register',
  authRateLimiter,
  validateRequest({ body: registerCustomerSchema }),
  (req, res, next) => authController.registerCustomer(req, res, next),
);

/**
 * @swagger
 * /auth/refresh:
 *   post:
 *     summary: Rotate refresh token and obtain new access token
 *     tags: [Auth]
 *     requestBody:
 *       required: true
 *       content:
 *         application/json:
 *           schema:
 *             type: object
 *             required: [refreshToken]
 *             properties:
 *               refreshToken: { type: string }
 *     responses:
 *       200:
 *         description: Session refreshed successfully
 */
router.post(
  '/refresh',
  authRateLimiter,
  validateRequest({ body: refreshTokenSchema }),
  (req, res, next) => authController.refresh(req, res, next),
);

/**
 * @swagger
 * /auth/logout:
 *   post:
 *     summary: Revoke refresh token and log out
 *     tags: [Auth]
 *     requestBody:
 *       required: true
 *       content:
 *         application/json:
 *           schema:
 *             type: object
 *             required: [refreshToken]
 *             properties:
 *               refreshToken: { type: string }
 *     responses:
 *       200:
 *         description: Logged out successfully
 */
router.post(
  '/logout',
  validateRequest({ body: logoutSchema }),
  (req, res, next) => authController.logout(req, res, next),
);

/**
 * @swagger
 * /auth/forgot-password:
 *   post:
 *     summary: Request password reset (foundation)
 *     tags: [Auth]
 *     requestBody:
 *       required: true
 *       content:
 *         application/json:
 *           schema:
 *             type: object
 *             required: [email]
 *             properties:
 *               email: { type: string, format: email }
 *     responses:
 *       200:
 *         description: Password reset request accepted
 */
router.post(
  '/forgot-password',
  authRateLimiter,
  validateRequest({ body: forgotPasswordSchema }),
  (req, res, next) => authController.forgotPassword(req, res, next),
);

/**
 * @swagger
 * /auth/me:
 *   get:
 *     summary: Get current authenticated user profile
 *     tags: [Auth]
 *     security:
 *       - BearerAuth: []
 *     responses:
 *       200:
 *         description: Current user profile
 */
router.get('/me', authenticate, (req, res, next) =>
  authController.me(req, res, next),
);

module.exports = { authRoutes: router };
