const { Op } = require('sequelize');
const {
  ChatChannelType,
  HotelStatus,
  MessageDeliveryStatus,
} = require('../../../core/constants/roles');
const {
  CustomerFeedback,
  Hotel,
  HotelFaq,
  PlatformSetting,
  SupportMessage,
  SupportTicket,
} = require('../../../database/models');
const { normalizePagination } = require('../../../core/utils/pagination');

const PLATFORM_CONTACT_KEY = 'platform_contact';

class SupportRepository {
  async findActiveHotelBySlug(slug) {
    return Hotel.findOne({
      where: {
        slug,
        status: HotelStatus.ACTIVE,
        archivedAt: { [Op.is]: null },
      },
    });
  }

  async findHotelById(hotelId) {
    return Hotel.findByPk(hotelId);
  }

  async updateHotelPolicies(hotel, data) {
    return hotel.update(data);
  }

  // FAQs
  async findPublicFaqsByHotel(hotelId) {
    return HotelFaq.findAll({
      where: { hotelId, isActive: true },
      order: [
        ['sortOrder', 'ASC'],
        ['createdAt', 'ASC'],
      ],
    });
  }

  async findAllFaqsByHotel(hotelId) {
    return HotelFaq.findAll({
      where: { hotelId },
      order: [
        ['sortOrder', 'ASC'],
        ['createdAt', 'ASC'],
      ],
    });
  }

  async findFaqByIdAndHotel(id, hotelId) {
    return HotelFaq.findOne({ where: { id, hotelId } });
  }

  async createFaq(data) {
    return HotelFaq.create(data);
  }

  async updateFaq(faq, data) {
    return faq.update(data);
  }

  async deleteFaq(faq) {
    return faq.destroy();
  }

  // Feedback
  async createFeedback(data) {
    return CustomerFeedback.create(data);
  }

  async findFeedbackByHotel(hotelId, options) {
    const { limit, offset } = normalizePagination(options);
    return CustomerFeedback.findAndCountAll({
      where: { hotelId },
      limit,
      offset,
      order: [['createdAt', 'DESC']],
    });
  }

  async findFeedbackByIdAndHotel(id, hotelId) {
    return CustomerFeedback.findOne({ where: { id, hotelId } });
  }

  // Support Tickets & Live Chat Messages
  async createTicket(data, transaction) {
    return SupportTicket.create(data, { transaction });
  }

  async createMessage(data, transaction) {
    return SupportMessage.create(data, { transaction });
  }

  async findTicketsByHotel(hotelId, options) {
    const where = {
      hotelId,
      channelType: options.channelType || ChatChannelType.CUSTOMER_HOTEL,
    };
    if (options.status) {
      where.status = options.status;
    }
    const { limit, offset } = normalizePagination(options);

    return SupportTicket.findAndCountAll({
      where,
      limit,
      offset,
      order: [['lastMessageAt', 'DESC']],
    });
  }

  async findAdminVendorChats(options) {
    const where = { channelType: ChatChannelType.ADMIN_VENDOR };
    if (options.status) {
      where.status = options.status;
    }
    const { limit, offset } = normalizePagination(options);

    return SupportTicket.findAndCountAll({
      where,
      include: [
        { model: Hotel, as: 'hotel', attributes: ['id', 'name', 'hotelCode'] },
      ],
      limit,
      offset,
      order: [['lastMessageAt', 'DESC']],
    });
  }

  async findAdminVendorChatByHotel(hotelId) {
    return SupportTicket.findOne({
      where: { hotelId, channelType: ChatChannelType.ADMIN_VENDOR },
    });
  }

  async markMessagesDelivered(ticketId, receiverRole) {
    const now = new Date();
    const [affectedCount] = await SupportMessage.update(
      {
        deliveryStatus: MessageDeliveryStatus.DELIVERED,
        deliveredAt: now,
      },
      {
        where: {
          ticketId,
          senderRole: { [Op.ne]: receiverRole },
          deliveryStatus: MessageDeliveryStatus.SENT,
        },
      },
    );
    return { affectedCount, timestamp: now };
  }

  async markMessagesRead(ticketId, receiverRole) {
    const now = new Date();
    const [affectedCount] = await SupportMessage.update(
      {
        deliveryStatus: MessageDeliveryStatus.READ,
        isRead: true,
        readAt: now,
      },
      {
        where: {
          ticketId,
          senderRole: { [Op.ne]: receiverRole },
          deliveryStatus: { [Op.ne]: MessageDeliveryStatus.READ },
        },
      },
    );
    return { affectedCount, timestamp: now };
  }

  async findTicketById(id) {
    return SupportTicket.findByPk(id);
  }

  async findTicketByIdAndHotel(id, hotelId) {
    return SupportTicket.findOne({ where: { id, hotelId } });
  }

  async findMessagesByTicket(ticketId) {
    return SupportMessage.findAll({
      where: { ticketId },
      order: [['createdAt', 'ASC']],
    });
  }

  async getPlatformContactSetting() {
    return PlatformSetting.findOne({
      where: { settingKey: PLATFORM_CONTACT_KEY },
    });
  }

  async upsertPlatformContactSetting(contactValue) {
    const existing = await this.getPlatformContactSetting();
    if (existing) {
      return existing.update({ settingValue: contactValue });
    }
    return PlatformSetting.create({
      settingKey: PLATFORM_CONTACT_KEY,
      settingValue: contactValue,
      description: 'Main Admin contact details shared with hotel vendors',
    });
  }
}

const supportRepository = new SupportRepository();

module.exports = {
  SupportRepository,
  supportRepository,
};
