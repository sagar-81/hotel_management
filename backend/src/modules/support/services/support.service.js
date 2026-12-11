const {
  ChatChannelType,
  ChatMessageType,
  MessageDeliveryStatus,
  SupportTicketStatus,
  UserRole,
} = require('../../../core/constants/roles');
const {
  BadRequestError,
  ForbiddenError,
  NotFoundError,
} = require('../../../core/errors/AppError');
const { buildPaginationMeta } = require('../../../core/utils/response');
const { sequelize } = require('../../../database/models');
const { getSocketIO } = require('../../../realtime/socket');
const { auditLogsService } = require('../../audit-logs/services/audit-logs.service');
const { supportRepository } = require('../repositories/support.repository');

class SupportService {
  constructor(repo = supportRepository) {
    this.repo = repo;
  }

  // Policies (Terms & Conditions + Privacy Policy)
  async getPublicHotelPolicies(slug) {
    const hotel = await this.repo.findActiveHotelBySlug(slug);
    if (!hotel) {
      throw new NotFoundError('Hotel not found');
    }

    return {
      hotelId: hotel.id,
      hotelName: hotel.name,
      slug: hotel.slug,
      termsAndConditions: hotel.termsAndConditions ?? null,
      privacyPolicy: hotel.privacyPolicy ?? null,
    };
  }

  async getPublicHotelContact(slug) {
    const hotel = await this.repo.findActiveHotelBySlug(slug);
    if (!hotel) {
      throw new NotFoundError('Hotel not found');
    }

    return {
      hotelId: hotel.id,
      hotelName: hotel.name,
      slug: hotel.slug,
      contactEmail: hotel.email ?? null,
      contactPhone: hotel.phone ?? null,
      address: hotel.address ?? null,
      city: hotel.city ?? null,
      country: hotel.country ?? null,
    };
  }

  async getPlatformContact() {
    const setting = await this.repo.getPlatformContactSetting();
    return (
      setting?.settingValue || {
        supportEmail: null,
        supportPhone: null,
        supportHours: null,
        whatsappNumber: null,
      }
    );
  }

  async updatePlatformContact(input, context = {}) {
    const previous = await this.getPlatformContact();
    const nextValue = {
      supportEmail: input.supportEmail,
      supportPhone: input.supportPhone,
      supportHours: input.supportHours ?? null,
      whatsappNumber: input.whatsappNumber ?? null,
    };

    await this.repo.upsertPlatformContactSetting(nextValue);

    await auditLogsService.record({
      adminUserId: context.adminUserId,
      action: 'PLATFORM_CONTACT_UPDATED',
      targetType: 'PLATFORM_SETTINGS',
      targetId: 'platform_contact',
      oldValue: previous,
      newValue: nextValue,
      ipAddress: context.ipAddress,
      requestId: context.requestId,
    });

    return nextValue;
  }

  async getVendorPolicies(hotelId) {
    const hotel = await this.repo.findHotelById(hotelId);
    if (!hotel || hotel.archivedAt) {
      throw new NotFoundError('Hotel not found');
    }

    return {
      hotelId: hotel.id,
      termsAndConditions: hotel.termsAndConditions ?? null,
      privacyPolicy: hotel.privacyPolicy ?? null,
    };
  }

  async updateVendorPolicies(hotelId, input) {
    const hotel = await this.repo.findHotelById(hotelId);
    if (!hotel || hotel.archivedAt) {
      throw new NotFoundError('Hotel not found');
    }

    const updated = await this.repo.updateHotelPolicies(hotel, {
      ...(input.termsAndConditions !== undefined
        ? { termsAndConditions: input.termsAndConditions }
        : {}),
      ...(input.privacyPolicy !== undefined
        ? { privacyPolicy: input.privacyPolicy }
        : {}),
    });

    return {
      hotelId: updated.id,
      termsAndConditions: updated.termsAndConditions ?? null,
      privacyPolicy: updated.privacyPolicy ?? null,
    };
  }

  // FAQs
  async getPublicFaqs(slug) {
    const hotel = await this.repo.findActiveHotelBySlug(slug);
    if (!hotel) {
      throw new NotFoundError('Hotel not found');
    }
    const faqs = await this.repo.findPublicFaqsByHotel(hotel.id);
    return { hotelId: hotel.id, hotelName: hotel.name, faqs };
  }

  async listVendorFaqs(hotelId) {
    return this.repo.findAllFaqsByHotel(hotelId);
  }

  async createVendorFaq(hotelId, input) {
    return this.repo.createFaq({
      hotelId,
      question: input.question,
      answer: input.answer,
      sortOrder: input.sortOrder,
      isActive: input.isActive,
    });
  }

  async updateVendorFaq(hotelId, faqId, input) {
    const faq = await this.repo.findFaqByIdAndHotel(faqId, hotelId);
    if (!faq) {
      throw new NotFoundError('FAQ not found');
    }
    return this.repo.updateFaq(faq, input);
  }

  async deleteVendorFaq(hotelId, faqId) {
    const faq = await this.repo.findFaqByIdAndHotel(faqId, hotelId);
    if (!faq) {
      throw new NotFoundError('FAQ not found');
    }
    await this.repo.deleteFaq(faq);
  }

  // Customer Feedback
  async submitFeedback(input, authenticatedUser) {
    const hotel = await this.repo.findActiveHotelBySlug(input.hotelSlug);
    if (!hotel) {
      throw new NotFoundError('Hotel not found');
    }

    return this.repo.createFeedback({
      hotelId: hotel.id,
      customerId:
        authenticatedUser?.role === UserRole.CUSTOMER
          ? authenticatedUser.id
          : null,
      orderId: input.orderId ?? null,
      category: input.category,
      rating: input.rating ?? null,
      message: input.message,
    });
  }

  async listVendorFeedback(hotelId, query) {
    const { rows, count } = await this.repo.findFeedbackByHotel(hotelId, {
      page: query.page,
      limit: query.limit,
    });

    return {
      items: rows,
      meta: buildPaginationMeta(query.page, query.limit, count),
    };
  }

  async replyToFeedback(hotelId, feedbackId, vendorReply) {
    const feedback = await this.repo.findFeedbackByIdAndHotel(
      feedbackId,
      hotelId,
    );
    if (!feedback) {
      throw new NotFoundError('Feedback not found');
    }

    return feedback.update({
      vendorReply,
      repliedAt: new Date(),
    });
  }

  // Live Chat Support Tickets
  async createCustomerTicket(input, authenticatedUser) {
    const hotel = await this.repo.findActiveHotelBySlug(input.hotelSlug);
    if (!hotel) {
      throw new NotFoundError('Hotel not found');
    }

    const created = await sequelize.transaction(async (transaction) => {
      const now = new Date();
      const ticket = await this.repo.createTicket(
        {
          hotelId: hotel.id,
          customerId:
            authenticatedUser?.role === UserRole.CUSTOMER
              ? authenticatedUser.id
              : null,
          guestName: input.guestName ?? null,
          guestContact: input.guestContact ?? null,
          subject: input.subject,
          status: SupportTicketStatus.OPEN,
          lastMessageAt: now,
        },
        transaction,
      );

      const firstMessage = await this.repo.createMessage(
        {
          ticketId: ticket.id,
          hotelId: hotel.id,
          senderRole: UserRole.CUSTOMER,
          senderId: authenticatedUser?.id ?? null,
          message: input.message,
        },
        transaction,
      );

      return { ticket, firstMessage };
    });

    const io = getSocketIO();
    if (io) {
      io.to(`hotel:${hotel.id}`).emit('support:ticket_created', {
        ticketId: created.ticket.id,
        hotelId: hotel.id,
        subject: created.ticket.subject,
      });
    }

    return created;
  }

  async getCustomerTicketMessages(ticketId, authenticatedUser) {
    const ticket = await this.repo.findTicketById(ticketId);
    if (!ticket) {
      throw new NotFoundError('Support ticket not found');
    }

    if (
      authenticatedUser &&
      authenticatedUser.role === UserRole.CUSTOMER &&
      ticket.customerId &&
      ticket.customerId !== authenticatedUser.id
    ) {
      throw new ForbiddenError('Cannot access another customer support chat');
    }

    const messages = await this.repo.findMessagesByTicket(ticket.id);
    return { ticket, messages };
  }

  async sendCustomerMessage(ticketId, input, authenticatedUser) {
    const ticket = await this.repo.findTicketById(ticketId);
    if (!ticket) {
      throw new NotFoundError('Support ticket not found');
    }

    if (
      authenticatedUser &&
      authenticatedUser.role === UserRole.CUSTOMER &&
      ticket.customerId &&
      ticket.customerId !== authenticatedUser.id
    ) {
      throw new ForbiddenError('Cannot send message to another customer chat');
    }

    if (ticket.status === SupportTicketStatus.CLOSED) {
      throw new BadRequestError('Support ticket is closed');
    }

    const msg = await sequelize.transaction(async (transaction) => {
      const createdMsg = await this.repo.createMessage(
        {
          ticketId: ticket.id,
          hotelId: ticket.hotelId,
          senderRole: UserRole.CUSTOMER,
          senderId: authenticatedUser?.id ?? null,
          messageType: input.messageType || ChatMessageType.TEXT,
          message: input.message ?? null,
          mediaUrl: input.mediaUrl ?? null,
          stickerCode: input.stickerCode ?? null,
          deliveryStatus: MessageDeliveryStatus.SENT,
        },
        transaction,
      );

      await ticket.update({ lastMessageAt: new Date() }, { transaction });
      return createdMsg;
    });

    this.emitChatMessage(ticket.hotelId, ticket.id, msg);
    return msg;
  }

  async listVendorTickets(hotelId, query) {
    const { rows, count } = await this.repo.findTicketsByHotel(hotelId, {
      page: query.page,
      limit: query.limit,
      status: query.status,
    });

    return {
      items: rows,
      meta: buildPaginationMeta(query.page, query.limit, count),
    };
  }

  async getVendorTicketMessages(hotelId, ticketId) {
    const ticket = await this.repo.findTicketByIdAndHotel(ticketId, hotelId);
    if (!ticket) {
      throw new NotFoundError('Support ticket not found');
    }
    const messages = await this.repo.findMessagesByTicket(ticket.id);
    return { ticket, messages };
  }

  async sendVendorMessage(hotelId, ticketId, vendorUserId, input) {
    const ticket = await this.repo.findTicketByIdAndHotel(ticketId, hotelId);
    if (!ticket) {
      throw new NotFoundError('Support ticket not found');
    }

    if (ticket.status === SupportTicketStatus.CLOSED) {
      throw new BadRequestError('Support ticket is closed');
    }

    const msg = await sequelize.transaction(async (transaction) => {
      const createdMsg = await this.repo.createMessage(
        {
          ticketId: ticket.id,
          hotelId,
          senderRole: UserRole.HOTEL_VENDOR,
          senderId: vendorUserId ?? null,
          messageType: input.messageType || ChatMessageType.TEXT,
          message: input.message ?? null,
          mediaUrl: input.mediaUrl ?? null,
          stickerCode: input.stickerCode ?? null,
          deliveryStatus: MessageDeliveryStatus.SENT,
        },
        transaction,
      );

      const nextStatus =
        ticket.status === SupportTicketStatus.OPEN
          ? SupportTicketStatus.IN_PROGRESS
          : ticket.status;

      await ticket.update(
        { status: nextStatus, lastMessageAt: new Date() },
        { transaction },
      );

      return createdMsg;
    });

    this.emitChatMessage(hotelId, ticket.id, msg);
    return msg;
  }

  async updateVendorTicketStatus(hotelId, ticketId, status) {
    const ticket = await this.repo.findTicketByIdAndHotel(ticketId, hotelId);
    if (!ticket) {
      throw new NotFoundError('Support ticket not found');
    }

    return ticket.update({ status });
  }

  // Admin <-> Hotel Vendor Live Chat
  async getOrCreateAdminVendorChat(hotelId) {
    const hotel = await this.repo.findHotelById(hotelId);
    if (!hotel || hotel.archivedAt) {
      throw new NotFoundError('Hotel not found');
    }

    let chat = await this.repo.findAdminVendorChatByHotel(hotelId);
    if (!chat) {
      chat = await this.repo.createTicket({
        hotelId,
        subject: `Admin Support - ${hotel.name}`,
        channelType: ChatChannelType.ADMIN_VENDOR,
        status: SupportTicketStatus.OPEN,
        lastMessageAt: new Date(),
      });
    }
    return chat;
  }

  async listAdminVendorChats(query) {
    const { rows, count } = await this.repo.findAdminVendorChats({
      page: query.page,
      limit: query.limit,
      status: query.status,
    });

    return {
      items: rows,
      meta: buildPaginationMeta(query.page, query.limit, count),
    };
  }

  async getAdminChatMessages(ticketId) {
    const ticket = await this.repo.findTicketById(ticketId);
    if (!ticket || ticket.channelType !== ChatChannelType.ADMIN_VENDOR) {
      throw new NotFoundError('Admin-Vendor chat not found');
    }
    const messages = await this.repo.findMessagesByTicket(ticket.id);
    return { ticket, messages };
  }

  async sendAdminToVendorMessage(ticketId, adminUserId, input) {
    const ticket = await this.repo.findTicketById(ticketId);
    if (!ticket || ticket.channelType !== ChatChannelType.ADMIN_VENDOR) {
      throw new NotFoundError('Admin-Vendor chat not found');
    }

    const msg = await sequelize.transaction(async (transaction) => {
      const createdMsg = await this.repo.createMessage(
        {
          ticketId: ticket.id,
          hotelId: ticket.hotelId,
          senderRole: UserRole.ADMIN,
          senderId: adminUserId ?? null,
          messageType: input.messageType || ChatMessageType.TEXT,
          message: input.message ?? null,
          mediaUrl: input.mediaUrl ?? null,
          stickerCode: input.stickerCode ?? null,
          deliveryStatus: MessageDeliveryStatus.SENT,
        },
        transaction,
      );

      await ticket.update({ lastMessageAt: new Date() }, { transaction });
      return createdMsg;
    });

    this.emitChatMessage(ticket.hotelId, ticket.id, msg, ChatChannelType.ADMIN_VENDOR);
    return msg;
  }

  async sendVendorToAdminMessage(hotelId, vendorUserId, input) {
    const chat = await this.getOrCreateAdminVendorChat(hotelId);

    const msg = await sequelize.transaction(async (transaction) => {
      const createdMsg = await this.repo.createMessage(
        {
          ticketId: chat.id,
          hotelId,
          senderRole: UserRole.HOTEL_VENDOR,
          senderId: vendorUserId ?? null,
          messageType: input.messageType || ChatMessageType.TEXT,
          message: input.message ?? null,
          mediaUrl: input.mediaUrl ?? null,
          stickerCode: input.stickerCode ?? null,
          deliveryStatus: MessageDeliveryStatus.SENT,
        },
        transaction,
      );

      await chat.update({ lastMessageAt: new Date() }, { transaction });
      return createdMsg;
    });

    this.emitChatMessage(hotelId, chat.id, msg, ChatChannelType.ADMIN_VENDOR);
    return msg;
  }

  async markChatDelivered(ticketId, receiverRole, hotelIdConstraint = null) {
    const ticket = hotelIdConstraint
      ? await this.repo.findTicketByIdAndHotel(ticketId, hotelIdConstraint)
      : await this.repo.findTicketById(ticketId);
    if (!ticket) {
      throw new NotFoundError('Chat ticket not found');
    }

    const result = await this.repo.markMessagesDelivered(ticket.id, receiverRole);
    this.emitStatusUpdate(ticket.id, MessageDeliveryStatus.DELIVERED, result.timestamp, receiverRole);
    return result;
  }

  async markChatRead(ticketId, receiverRole, hotelIdConstraint = null) {
    const ticket = hotelIdConstraint
      ? await this.repo.findTicketByIdAndHotel(ticketId, hotelIdConstraint)
      : await this.repo.findTicketById(ticketId);
    if (!ticket) {
      throw new NotFoundError('Chat ticket not found');
    }

    const result = await this.repo.markMessagesRead(ticket.id, receiverRole);
    this.emitStatusUpdate(ticket.id, MessageDeliveryStatus.READ, result.timestamp, receiverRole);
    return result;
  }

  emitStatusUpdate(ticketId, deliveryStatus, timestamp, updatedByRole) {
    const io = getSocketIO();
    if (!io) {
      return;
    }

    const payload = {
      ticketId,
      deliveryStatus,
      timestamp,
      updatedByRole,
    };

    io.to(`support:${ticketId}`).emit('chat:status_updated', payload);
    io.to(`chat:${ticketId}`).emit('chat:status_updated', payload);
  }

  emitChatMessage(hotelId, ticketId, msg, channelType = ChatChannelType.CUSTOMER_HOTEL) {
    const io = getSocketIO();
    if (!io) {
      return;
    }

    const payload = {
      id: msg.id,
      ticketId,
      hotelId,
      channelType,
      senderRole: msg.senderRole,
      messageType: msg.messageType || ChatMessageType.TEXT,
      message: msg.message ?? null,
      mediaUrl: msg.mediaUrl ?? null,
      stickerCode: msg.stickerCode ?? null,
      deliveryStatus: msg.deliveryStatus || MessageDeliveryStatus.SENT,
      deliveredAt: msg.deliveredAt ?? null,
      readAt: msg.readAt ?? null,
      createdAt: msg.createdAt,
    };

    io.to(`support:${ticketId}`).emit('support:message', payload);
    io.to(`chat:${ticketId}`).emit('chat:message', payload);
    io.to(`hotel:${hotelId}`).emit('chat:message', payload);
    if (channelType === ChatChannelType.ADMIN_VENDOR) {
      io.to('admin:chats').emit('chat:message', payload);
    }
  }
}

const supportService = new SupportService();

module.exports = {
  SupportService,
  supportService,
};
