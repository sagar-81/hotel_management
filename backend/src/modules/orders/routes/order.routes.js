const { Router } = require('express');
const { z } = require('zod');
const { OrderStatus, UserRole } = require('../../../core/constants/roles');
const { authorizeRoles } = require('../../../core/middleware/auth.middleware');
const { validateRequest } = require('../../../core/middleware/validate.middleware');
const {
  paginationQuerySchema,
  uuidParamSchema,
} = require('../../../core/validators/common.validator');
const { orderController } = require('../controllers/order.controller');
const {
  adjustOrderItemSchema,
  assignWaiterSchema,
  markKhataSchema,
  mergeOrderSchema,
  addPrepTimeSchema,
  orderItemIdParamSchema,
  quickOrderSchema,
  transferTableSchema,
  updateOrderStatusSchema,
} = require('../validators/order.validator');
const {
  appendOrderItemsSchema,
} = require('../../customers/validators/customer.validator');

const router = Router();

const listOrdersQuerySchema = paginationQuerySchema.extend({
  status: z.nativeEnum(OrderStatus).optional(),
  tableId: z.string().uuid().optional(),
  dateFilter: z
    .enum(['today', 'yesterday', 'tomorrow', 'custom', 'all'])
    .default('all'),
  startDate: z.coerce.date().optional(),
  endDate: z.coerce.date().optional(),
});

router.get(
  '/today-summary',
  (req, res, next) => orderController.getTodaySummary(req, res, next),
);

router.get(
  '/',
  validateRequest({ query: listOrdersQuerySchema }),
  (req, res, next) => orderController.list(req, res, next),
);

router.get(
  '/:id/kot',
  validateRequest({ params: uuidParamSchema }),
  (req, res, next) => orderController.getKot(req, res, next),
);

router.post(
  '/:id/print',
  validateRequest({ params: uuidParamSchema }),
  (req, res, next) => orderController.printKot(req, res, next),
);

router.get(
  '/:id',
  validateRequest({ params: uuidParamSchema }),
  (req, res, next) => orderController.getById(req, res, next),
);

router.patch(
  '/:id/status',
  validateRequest({ params: uuidParamSchema, body: updateOrderStatusSchema }),
  (req, res, next) => orderController.updateStatus(req, res, next),
);

router.patch(
  '/:id/waiter',
  authorizeRoles(UserRole.HOTEL_VENDOR, UserRole.WAITER, UserRole.ADMIN),
  validateRequest({ params: uuidParamSchema, body: assignWaiterSchema }),
  (req, res, next) => orderController.assignWaiter(req, res, next),
);

router.patch(
  '/:id/transfer-table',
  authorizeRoles(UserRole.HOTEL_VENDOR, UserRole.WAITER, UserRole.ADMIN),
  validateRequest({ params: uuidParamSchema, body: transferTableSchema }),
  (req, res, next) => orderController.transferTable(req, res, next),
);

router.post(
  '/quick',
  authorizeRoles(UserRole.HOTEL_VENDOR, UserRole.WAITER, UserRole.ADMIN),
  validateRequest({ body: quickOrderSchema }),
  (req, res, next) => orderController.createQuickOrder(req, res, next),
);

router.post(
  '/:id/khata',
  authorizeRoles(UserRole.HOTEL_VENDOR, UserRole.ADMIN),
  validateRequest({ params: uuidParamSchema, body: markKhataSchema }),
  (req, res, next) => orderController.markAsKhata(req, res, next),
);

router.post(
  '/:id/merge',
  authorizeRoles(UserRole.HOTEL_VENDOR, UserRole.ADMIN),
  validateRequest({ params: uuidParamSchema, body: mergeOrderSchema }),
  (req, res, next) => orderController.mergeOrders(req, res, next),
);

router.post(
  '/:id/items',
  authorizeRoles(UserRole.HOTEL_VENDOR, UserRole.WAITER, UserRole.ADMIN),
  validateRequest({ params: uuidParamSchema, body: appendOrderItemsSchema }),
  (req, res, next) => orderController.appendItems(req, res, next),
);

router.patch(
  '/:id/items/:itemId',
  authorizeRoles(UserRole.HOTEL_VENDOR, UserRole.ADMIN),
  validateRequest({ params: orderItemIdParamSchema, body: adjustOrderItemSchema }),
  (req, res, next) => orderController.adjustItemQuantity(req, res, next),
);

router.patch(
  '/:id/prep-time',
  authorizeRoles(UserRole.HOTEL_VENDOR, UserRole.WAITER, UserRole.ADMIN),
  validateRequest({ params: uuidParamSchema, body: addPrepTimeSchema }),
  (req, res, next) => orderController.addPrepTime(req, res, next),
);

module.exports = { vendorOrderRoutes: router };
