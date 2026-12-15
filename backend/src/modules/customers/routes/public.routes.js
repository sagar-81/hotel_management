const { Router } = require('express');
const { z } = require('zod');
const { validateRequest } = require('../../../core/middleware/validate.middleware');
const { sendSuccess } = require('../../../core/utils/response');
const { uuidParamSchema } = require('../../../core/validators/common.validator');
const { couponService } = require('../../coupons/coupon.service');
const { hotelIdParamSchema } = require('../../hotels/validators/hotels.validator');
const { paymentController } = require('../../payments/controllers/payment.controller');
const { supportController } = require('../../support/controllers/support.controller');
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

router.post(
  '/webhooks/razorpay/:hotelId',
  validateRequest({ params: hotelIdParamSchema }),
  (req, res, next) => paymentController.handleRazorpayWebhook(req, res, next),
);

module.exports = { publicRoutes: router };
