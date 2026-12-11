const { Router } = require('express');
const { z } = require('zod');
const { SupportTicketStatus } = require('../../../core/constants/roles');
const { validateRequest } = require('../../../core/middleware/validate.middleware');
const {
  paginationQuerySchema,
  uuidParamSchema,
} = require('../../../core/validators/common.validator');
const { supportController } = require('../controllers/support.controller');
const {
  createFaqSchema,
  replyFeedbackSchema,
  sendSupportMessageSchema,
  updateFaqSchema,
  updateHotelPoliciesSchema,
  updateTicketStatusSchema,
} = require('../validators/support.validator');

const router = Router();

const listTicketsQuerySchema = paginationQuerySchema.extend({
  status: z.nativeEnum(SupportTicketStatus).optional(),
});

// Main Admin / Platform Contact (for Vendor to reach Platform Admin)
router.get('/platform-contact', (req, res, next) =>
  supportController.getPlatformContact(req, res, next),
);

// Hotel Terms & Conditions and Privacy Policy
router.get('/policies', (req, res, next) =>
  supportController.getVendorPolicies(req, res, next),
);

router.put(
  '/policies',
  validateRequest({ body: updateHotelPoliciesSchema }),
  (req, res, next) => supportController.updateVendorPolicies(req, res, next),
);

// FAQs
router.get('/faqs', (req, res, next) =>
  supportController.listVendorFaqs(req, res, next),
);
router.post(
  '/faqs',
  validateRequest({ body: createFaqSchema }),
  (req, res, next) => supportController.createVendorFaq(req, res, next),
);
router.put(
  '/faqs/:id',
  validateRequest({ params: uuidParamSchema, body: updateFaqSchema }),
  (req, res, next) => supportController.updateVendorFaq(req, res, next),
);
router.delete(
  '/faqs/:id',
  validateRequest({ params: uuidParamSchema }),
  (req, res, next) => supportController.deleteVendorFaq(req, res, next),
);

// Feedback
router.get(
  '/feedback',
  validateRequest({ query: paginationQuerySchema }),
  (req, res, next) => supportController.listVendorFeedback(req, res, next),
);
router.patch(
  '/feedback/:id/reply',
  validateRequest({ params: uuidParamSchema, body: replyFeedbackSchema }),
  (req, res, next) => supportController.replyToFeedback(req, res, next),
);

// Live Support Chat
router.get(
  '/support/tickets',
  validateRequest({ query: listTicketsQuerySchema }),
  (req, res, next) => supportController.listVendorTickets(req, res, next),
);
router.get(
  '/support/tickets/:id/messages',
  validateRequest({ params: uuidParamSchema }),
  (req, res, next) =>
    supportController.getVendorTicketMessages(req, res, next),
);
router.post(
  '/support/tickets/:id/messages',
  validateRequest({ params: uuidParamSchema, body: sendSupportMessageSchema }),
  (req, res, next) => supportController.sendVendorMessage(req, res, next),
);
router.patch(
  '/support/tickets/:id/status',
  validateRequest({ params: uuidParamSchema, body: updateTicketStatusSchema }),
  (req, res, next) =>
    supportController.updateVendorTicketStatus(req, res, next),
);

router.patch(
  '/support/tickets/:id/read',
  validateRequest({ params: uuidParamSchema }),
  (req, res, next) => supportController.markVendorTicketRead(req, res, next),
);

// Vendor <-> Main Admin Live Chat
router.get('/admin-chat/messages', (req, res, next) =>
  supportController.getVendorAdminChatMessages(req, res, next),
);

router.post(
  '/admin-chat/messages',
  validateRequest({ body: sendSupportMessageSchema }),
  (req, res, next) => supportController.sendVendorToAdminMessage(req, res, next),
);

router.patch('/admin-chat/read', (req, res, next) =>
  supportController.markVendorAdminChatRead(req, res, next),
);

module.exports = { vendorSupportRoutes: router };
