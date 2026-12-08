const { Router } = require('express');
const { z } = require('zod');
const {
  PlanType,
  SubscriptionStatus,
  SubscriptionType,
} = require('../../../core/constants/roles');
const { validateRequest } = require('../../../core/middleware/validate.middleware');
const {
  paginationQuerySchema,
  uuidParamSchema,
} = require('../../../core/validators/common.validator');
const { subscriptionsController } = require('../controllers/subscriptions.controller');
const {
  createPlanSchema,
  updatePlanSchema,
  updatePlanStatusSchema,
} = require('../validators/subscriptions.validator');

const router = Router();

const listPlansQuerySchema = paginationQuerySchema.extend({
  planType: z.nativeEnum(PlanType).optional(),
  isActive: z
    .enum(['true', 'false'])
    .optional()
    .transform((v) => (v === undefined ? undefined : v === 'true')),
});

const listSubscriptionsQuerySchema = paginationQuerySchema.extend({
  status: z.nativeEnum(SubscriptionStatus).optional(),
  subscriptionType: z.nativeEnum(SubscriptionType).optional(),
  expiringSoon: z
    .enum(['true', 'false'])
    .optional()
    .transform((v) => v === 'true'),
});

/**
 * @swagger
 * tags:
 *   name: Subscriptions
 *   description: Super Admin subscription plans and hotel subscriptions management
 */

router.get(
  '/',
  validateRequest({ query: listSubscriptionsQuerySchema }),
  (req, res, next) => subscriptionsController.listSubscriptions(req, res, next),
);

router.get(
  '/plans',
  validateRequest({ query: listPlansQuerySchema }),
  (req, res, next) => subscriptionsController.listPlans(req, res, next),
);

router.post(
  '/plans',
  validateRequest({ body: createPlanSchema }),
  (req, res, next) => subscriptionsController.createPlan(req, res, next),
);

router.get(
  '/plans/:id',
  validateRequest({ params: uuidParamSchema }),
  (req, res, next) => subscriptionsController.getPlan(req, res, next),
);

router.put(
  '/plans/:id',
  validateRequest({ params: uuidParamSchema, body: updatePlanSchema }),
  (req, res, next) => subscriptionsController.updatePlan(req, res, next),
);

router.patch(
  '/plans/:id/status',
  validateRequest({ params: uuidParamSchema, body: updatePlanStatusSchema }),
  (req, res, next) => subscriptionsController.updatePlanStatus(req, res, next),
);

router.delete(
  '/plans/:id',
  validateRequest({ params: uuidParamSchema }),
  (req, res, next) => subscriptionsController.archivePlan(req, res, next),
);

module.exports = { subscriptionAdminRoutes: router };
