const { UserRole } = require('../../../core/constants/roles');
const { sendCreated, sendSuccess } = require('../../../core/utils/response');
const { supportService } = require('../services/support.service');

class SupportController {
  // Public
  async getPublicPolicies(req, res, next) {
    try {
      const data = await supportService.getPublicHotelPolicies(
        String(req.params.slug),
      );
      sendSuccess(res, data, 'Hotel policies retrieved successfully');
    } catch (error) {
      next(error);
    }
  }

  async getPublicFaqs(req, res, next) {
    try {
      const data = await supportService.getPublicFaqs(String(req.params.slug));
      sendSuccess(res, data, 'Hotel FAQs retrieved successfully');
    } catch (error) {
      next(error);
    }
  }

  async getPublicHotelContact(req, res, next) {
    try {
      const data = await supportService.getPublicHotelContact(
        String(req.params.slug),
      );
      sendSuccess(res, data, 'Hotel contact details retrieved successfully');
    } catch (error) {
      next(error);
    }
  }

  async getPlatformContact(_req, res, next) {
    try {
      const data = await supportService.getPlatformContact();
      sendSuccess(res, data, 'Platform contact details retrieved successfully');
    } catch (error) {
      next(error);
    }
  }

  async updatePlatformContact(req, res, next) {
    try {
      const data = await supportService.updatePlatformContact(req.body, {
        adminUserId: req.user?.id,
        ipAddress: req.ip,
        requestId: req.requestId,
      });
      sendSuccess(res, data, 'Platform contact details updated successfully');
    } catch (error) {
      next(error);
    }
  }

  // Customer
  async submitFeedback(req, res, next) {
    try {
      const feedback = await supportService.submitFeedback(req.body, req.user);
      sendCreated(res, feedback, 'Feedback submitted successfully');
    } catch (error) {
      next(error);
    }
  }

  async createCustomerTicket(req, res, next) {
    try {
      const result = await supportService.createCustomerTicket(
        req.body,
        req.user,
      );
      sendCreated(res, result, 'Support ticket created successfully');
    } catch (error) {
      next(error);
    }
  }

  async getCustomerTicketMessages(req, res, next) {
    try {
      const result = await supportService.getCustomerTicketMessages(
        String(req.params.id),
        req.user,
      );
      sendSuccess(res, result, 'Support messages retrieved successfully');
    } catch (error) {
      next(error);
    }
  }

  async sendCustomerMessage(req, res, next) {
    try {
      const msg = await supportService.sendCustomerMessage(
        String(req.params.id),
        req.body,
        req.user,
      );
      sendCreated(res, msg, 'Message sent successfully');
    } catch (error) {
      next(error);
    }
  }

  // Vendor
  async getVendorPolicies(req, res, next) {
    try {
      const result = await supportService.getVendorPolicies(req.tenantId);
      sendSuccess(res, result, 'Hotel policies retrieved successfully');
    } catch (error) {
      next(error);
    }
  }

  async updateVendorPolicies(req, res, next) {
    try {
      const result = await supportService.updateVendorPolicies(
        req.tenantId,
        req.body,
      );
      sendSuccess(res, result, 'Hotel policies updated successfully');
    } catch (error) {
      next(error);
    }
  }

  async listVendorFaqs(req, res, next) {
    try {
      const faqs = await supportService.listVendorFaqs(req.tenantId);
      sendSuccess(res, faqs, 'Vendor FAQs retrieved successfully');
    } catch (error) {
      next(error);
    }
  }

  async createVendorFaq(req, res, next) {
    try {
      const faq = await supportService.createVendorFaq(req.tenantId, req.body);
      sendCreated(res, faq, 'FAQ created successfully');
    } catch (error) {
      next(error);
    }
  }

  async updateVendorFaq(req, res, next) {
    try {
      const faq = await supportService.updateVendorFaq(
        req.tenantId,
        String(req.params.id),
        req.body,
      );
      sendSuccess(res, faq, 'FAQ updated successfully');
    } catch (error) {
      next(error);
    }
  }

  async deleteVendorFaq(req, res, next) {
    try {
      await supportService.deleteVendorFaq(req.tenantId, String(req.params.id));
      sendSuccess(res, null, 'FAQ deleted successfully');
    } catch (error) {
      next(error);
    }
  }

  async listVendorFeedback(req, res, next) {
    try {
      const result = await supportService.listVendorFeedback(
        req.tenantId,
        req.query,
      );
      sendSuccess(
        res,
        result.items,
        'Customer feedback retrieved successfully',
        200,
        result.meta,
      );
    } catch (error) {
      next(error);
    }
  }

  async replyToFeedback(req, res, next) {
    try {
      const updated = await supportService.replyToFeedback(
        req.tenantId,
        String(req.params.id),
        req.body.vendorReply,
      );
      sendSuccess(res, updated, 'Reply saved successfully');
    } catch (error) {
      next(error);
    }
  }

  async listVendorTickets(req, res, next) {
    try {
      const result = await supportService.listVendorTickets(
        req.tenantId,
        req.query,
      );
      sendSuccess(
        res,
        result.items,
        'Support tickets retrieved successfully',
        200,
        result.meta,
      );
    } catch (error) {
      next(error);
    }
  }

  async getVendorTicketMessages(req, res, next) {
    try {
      const result = await supportService.getVendorTicketMessages(
        req.tenantId,
        String(req.params.id),
      );
      sendSuccess(res, result, 'Support chat messages retrieved successfully');
    } catch (error) {
      next(error);
    }
  }

  async sendVendorMessage(req, res, next) {
    try {
      const msg = await supportService.sendVendorMessage(
        req.tenantId,
        String(req.params.id),
        req.user?.id,
        req.body,
      );
      sendCreated(res, msg, 'Reply sent successfully');
    } catch (error) {
      next(error);
    }
  }

  async updateVendorTicketStatus(req, res, next) {
    try {
      const ticket = await supportService.updateVendorTicketStatus(
        req.tenantId,
        String(req.params.id),
        req.body.status,
      );
      sendSuccess(res, ticket, 'Ticket status updated successfully');
    } catch (error) {
      next(error);
    }
  }

  // Delivery / Read ticks for Customer <-> Hotel chat
  async markCustomerTicketRead(req, res, next) {
    try {
      const result = await supportService.markChatRead(
        String(req.params.id),
        UserRole.CUSTOMER,
      );
      sendSuccess(res, result, 'Messages marked as read');
    } catch (error) {
      next(error);
    }
  }

  async markVendorTicketRead(req, res, next) {
    try {
      const result = await supportService.markChatRead(
        String(req.params.id),
        UserRole.HOTEL_VENDOR,
        req.tenantId,
      );
      sendSuccess(res, result, 'Messages marked as read');
    } catch (error) {
      next(error);
    }
  }

  // Admin <-> Hotel Vendor Live Chat
  async openAdminVendorChat(req, res, next) {
    try {
      const chat = await supportService.getOrCreateAdminVendorChat(
        String(req.params.hotelId),
      );
      sendSuccess(res, chat, 'Admin-Vendor chat ready');
    } catch (error) {
      next(error);
    }
  }

  async listAdminVendorChats(req, res, next) {
    try {
      const result = await supportService.listAdminVendorChats(req.query);
      sendSuccess(
        res,
        result.items,
        'Admin-Vendor chats retrieved successfully',
        200,
        result.meta,
      );
    } catch (error) {
      next(error);
    }
  }

  async getAdminChatMessages(req, res, next) {
    try {
      const result = await supportService.getAdminChatMessages(
        String(req.params.id),
      );
      sendSuccess(res, result, 'Chat messages retrieved successfully');
    } catch (error) {
      next(error);
    }
  }

  async sendAdminToVendorMessage(req, res, next) {
    try {
      const msg = await supportService.sendAdminToVendorMessage(
        String(req.params.id),
        req.user?.id,
        req.body,
      );
      sendCreated(res, msg, 'Message sent to hotel vendor');
    } catch (error) {
      next(error);
    }
  }

  async markAdminChatRead(req, res, next) {
    try {
      const result = await supportService.markChatRead(
        String(req.params.id),
        UserRole.ADMIN,
      );
      sendSuccess(res, result, 'Messages marked as read');
    } catch (error) {
      next(error);
    }
  }

  async getVendorAdminChatMessages(req, res, next) {
    try {
      const chat = await supportService.getOrCreateAdminVendorChat(req.tenantId);
      const result = await supportService.getAdminChatMessages(chat.id);
      sendSuccess(res, result, 'Admin chat messages retrieved successfully');
    } catch (error) {
      next(error);
    }
  }

  async sendVendorToAdminMessage(req, res, next) {
    try {
      const msg = await supportService.sendVendorToAdminMessage(
        req.tenantId,
        req.user?.id,
        req.body,
      );
      sendCreated(res, msg, 'Message sent to platform admin');
    } catch (error) {
      next(error);
    }
  }

  async markVendorAdminChatRead(req, res, next) {
    try {
      const chat = await supportService.getOrCreateAdminVendorChat(req.tenantId);
      const result = await supportService.markChatRead(
        chat.id,
        UserRole.HOTEL_VENDOR,
        req.tenantId,
      );
      sendSuccess(res, result, 'Admin messages marked as read');
    } catch (error) {
      next(error);
    }
  }
}

const supportController = new SupportController();

module.exports = {
  SupportController,
  supportController,
};
