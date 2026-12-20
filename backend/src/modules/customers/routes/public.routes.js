const { Router } = require('express');
const QRCode = require('qrcode');
const { z } = require('zod');
const { NotFoundError, ValidationError } = require('../../../core/errors/AppError');
const { validateRequest } = require('../../../core/middleware/validate.middleware');
const { sendSuccess } = require('../../../core/utils/response');
const { uuidParamSchema } = require('../../../core/validators/common.validator');
const { getSocketIO } = require('../../../realtime/socket');
const { couponService } = require('../../coupons/coupon.service');
const { hotelIdParamSchema } = require('../../hotels/validators/hotels.validator');
const { paymentController } = require('../../payments/controllers/payment.controller');
const { khataService } = require('../../khata/khata.service');
const { supportController } = require('../../support/controllers/support.controller');
const { customerRepository } = require('../repositories/customer.repository');
const { customerController } = require('../controllers/customer.controller');

const router = Router();

const qrTokenParamSchema = z.object({
  token: z.string().trim().min(16).max(64),
});

const hotelSlugParamSchema = z.object({
  slug: z.string().trim().min(2).max(160),
});

router.get(
  '/qr/:token',
  validateRequest({ params: qrTokenParamSchema }),
  (req, res, next) => customerController.getMenuByQr(req, res, next),
);

router.get(
  '/hotels/:slug/menu',
  validateRequest({ params: hotelSlugParamSchema }),
  (req, res, next) => customerController.getMenuByHotelSlug(req, res, next),
);

router.get(
  '/hotels/:hotelId/products',
  validateRequest({ params: hotelIdParamSchema }),
  (req, res, next) => customerController.searchPublicProducts(req, res, next),
);

router.get(
  '/hotels/:slug/policies',
  validateRequest({ params: hotelSlugParamSchema }),
  (req, res, next) => supportController.getPublicPolicies(req, res, next),
);

router.get(
  '/hotels/:slug/faqs',
  validateRequest({ params: hotelSlugParamSchema }),
  (req, res, next) => supportController.getPublicFaqs(req, res, next),
);

router.get(
  '/hotels/:slug/contact',
  validateRequest({ params: hotelSlugParamSchema }),
  (req, res, next) => supportController.getPublicHotelContact(req, res, next),
);

router.get(
  '/products/:id/ratings',
  validateRequest({ params: uuidParamSchema }),
  (req, res, next) => customerController.getPublicProductRatings(req, res, next),
);

router.post(
  '/hotels/:hotelId/coupons/validate',
  validateRequest({ params: hotelIdParamSchema }),
  async (req, res, next) => {
    try {
      const subtotalCents = Math.round(
        Number(req.body?.subtotalAmount || 0) * 100,
      );
      const { coupon, discountCents } =
        await couponService.validateAndComputeDiscount(
          String(req.params.hotelId),
          req.body?.code,
          subtotalCents,
        );
      sendSuccess(
        res,
        {
          valid: true,
          code: coupon.code,
          discountType: coupon.discountType,
          discountValue: String(coupon.discountValue),
          discountAmount: (discountCents / 100).toFixed(2),
        },
        'Coupon applied successfully',
      );
    } catch (error) {
      next(error);
    }
  },
);

const callWaiterBodySchema = z.object({
  reason: z.enum(['WAITER', 'WATER', 'BILL', 'CLEANING', 'CUSTOM']).default('WAITER'),
  note: z.string().trim().max(200).optional(),
});

router.get('/upi-qr', async (req, res, next) => {
  try {
    const rawData = String(req.query.data || '').trim();
    if (!rawData || !rawData.startsWith('upi://pay?') || rawData.length > 512) {
      throw new ValidationError('Valid upi://pay URL is required');
    }
    const svg = await QRCode.toString(rawData, {
      type: 'svg',
      margin: 1,
      color: { dark: '#0F172A', light: '#FFFFFF' },
    });
    sendSuccess(res, { svg }, 'UPI QR generated successfully');
  } catch (error) {
    next(error);
  }
});

router.post(
  '/qr/:token/call-waiter',
  validateRequest({ params: qrTokenParamSchema, body: callWaiterBodySchema }),
  async (req, res, next) => {
    try {
      const qr = await customerRepository.findActiveQrByToken(req.params.token);
      if (!qr || !qr.hotel || !qr.table) {
        throw new NotFoundError('Invalid or inactive QR code');
      }
      const reasonLabels = {
        WAITER: 'Call Waiter',
        WATER: 'Bring Drinking Water',
        BILL: 'Bring Bill / Ready to Pay',
        CLEANING: 'Clean Table',
        CUSTOM: req.body.note || 'Assistance Needed',
      };
      const label = reasonLabels[req.body.reason] || 'Assistance Needed';
      const payload = {
        hotelId: qr.hotel.id,
        tableId: qr.table.id,
        tableNumber: qr.table.tableNumber,
        reason: req.body.reason,
        label,
        note: req.body.note ?? null,
        voiceAnnouncement: `Attention! Table ${qr.table.tableNumber} requested ${label}.`,
        createdAt: new Date().toISOString(),
      };
      const io = getSocketIO();
      if (io) {
        io.to(`hotel:${qr.hotel.id}`).emit('table:call_waiter', payload);
        io.to('admin:global').emit('table:call_waiter', payload);
      }
      sendSuccess(res, payload, 'Staff notified!');
    } catch (error) {
      next(error);
    }
  },
);

router.get(
  '/hotels/:hotelId/upsells',
  validateRequest({ params: hotelIdParamSchema }),
  async (req, res, next) => {
    try {
      const rawIds = String(req.query?.productIds || '')
        .split(',')
        .map((s) => s.trim())
        .filter(Boolean);
      const items = await customerService.getUpsellSuggestions(
        String(req.params.hotelId),
        rawIds,
      );
      sendSuccess(res, items, 'Upsell suggestions retrieved');
    } catch (error) {
      next(error);
    }
  },
);

router.get(
  '/hotels/:hotelId/khata',
  validateRequest({ params: hotelIdParamSchema }),
  async (req, res, next) => {
    try {
      const statement = await khataService.getCustomerKhataStatement(
        String(req.params.hotelId),
        req.query?.phone,
      );
      sendSuccess(res, statement, 'Customer Khata statement retrieved');
    } catch (error) {
      next(error);
    }
  },
);

router.post(
  '/webhooks/razorpay/:hotelId',
  validateRequest({ params: hotelIdParamSchema }),
  (req, res, next) => paymentController.handleRazorpayWebhook(req, res, next),
);

module.exports = { publicRoutes: router };
