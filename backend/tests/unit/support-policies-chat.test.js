const request = require('supertest');
const { createApp } = require('../../src/app');
const {
  ChatChannelType,
  ChatMessageType,
  FeedbackCategory,
  MessageDeliveryStatus,
  SupportTicketStatus,
  UserRole,
} = require('../../src/core/constants/roles');
const { signAccessToken } = require('../../src/core/utils/jwt');
const {
  BadRequestError,
  ForbiddenError,
  NotFoundError,
} = require('../../src/core/errors/AppError');
const { sequelize } = require('../../src/database/models');
const { auditLogsService } = require('../../src/modules/audit-logs/services/audit-logs.service');
const {
  SupportService,
} = require('../../src/modules/support/services/support.service');

const HOTEL_ID = 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa';
const TICKET_ID = 'bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb';

describe('Support, FAQs, Feedback, Policies & Live Chat', () => {
  it('returns hotel own terms & conditions and privacy policy', async () => {
    const mockRepo = {
      findActiveHotelBySlug: vi.fn().mockResolvedValue({
        id: HOTEL_ID,
        name: 'Grand Hotel',
        slug: 'grand-hotel',
        termsAndConditions: 'No outside food allowed.',
        privacyPolicy: 'We respect guest privacy.',
      }),
    };

    const service = new SupportService(mockRepo);
    const policies = await service.getPublicHotelPolicies('grand-hotel');

    expect(policies.termsAndConditions).toBe('No outside food allowed.');
    expect(policies.privacyPolicy).toBe('We respect guest privacy.');
  });

  it('creates a support ticket with initial message and isolates customer chat', async () => {
    vi.spyOn(sequelize, 'transaction').mockImplementation(async (fn) => fn({}));

    const mockRepo = {
      findActiveHotelBySlug: vi.fn().mockResolvedValue({ id: HOTEL_ID }),
      createTicket: vi.fn().mockImplementation(async (data) => ({
        id: TICKET_ID,
        ...data,
      })),
      createMessage: vi.fn().mockImplementation(async (data) => ({
        id: 'msg-1',
        ...data,
        createdAt: new Date(),
      })),
      findTicketById: vi.fn().mockResolvedValue({
        id: TICKET_ID,
        hotelId: HOTEL_ID,
        customerId: 'cust-1',
        status: SupportTicketStatus.OPEN,
      }),
      findMessagesByTicket: vi.fn().mockResolvedValue([{ id: 'msg-1', message: 'Need help' }]),
    };

    const service = new SupportService(mockRepo);
    const created = await service.createCustomerTicket(
      {
        hotelSlug: 'grand-hotel',
        subject: 'Order delay inquiry',
        message: 'Where is my order?',
      },
      { id: 'cust-1', role: UserRole.CUSTOMER },
    );

    expect(created.ticket.status).toBe(SupportTicketStatus.OPEN);
    expect(created.firstMessage.senderRole).toBe(UserRole.CUSTOMER);

    // Another customer cannot read this ticket's chat
    await expect(
      service.getCustomerTicketMessages(TICKET_ID, {
        id: 'cust-2',
        role: UserRole.CUSTOMER,
      }),
    ).rejects.toThrow(ForbiddenError);
  });

  it('blocks vendor from accessing another hotel support ticket and blocks closed ticket replies', async () => {
    const mockRepo = {
      findTicketByIdAndHotel: vi
        .fn()
        .mockResolvedValueOnce(null)
        .mockResolvedValueOnce({
          id: TICKET_ID,
          hotelId: HOTEL_ID,
          status: SupportTicketStatus.CLOSED,
        }),
    };

    const service = new SupportService(mockRepo);

    await expect(
      service.getVendorTicketMessages('other-hotel', TICKET_ID),
    ).rejects.toThrow(NotFoundError);

    await expect(
      service.sendVendorMessage(HOTEL_ID, TICKET_ID, 'vendor-1', {
        message: 'Hello',
      }),
    ).rejects.toThrow(BadRequestError);
  });

  it('submits customer feedback for a hotel', async () => {
    const mockRepo = {
      findActiveHotelBySlug: vi.fn().mockResolvedValue({ id: HOTEL_ID }),
      createFeedback: vi.fn().mockImplementation(async (data) => ({
        id: 'fb-1',
        ...data,
      })),
    };

    const service = new SupportService(mockRepo);
    const fb = await service.submitFeedback(
      {
        hotelSlug: 'grand-hotel',
        category: FeedbackCategory.FOOD,
        rating: 5,
        message: 'Amazing Pav Bhaji and quick service!',
      },
      { id: 'cust-1', role: UserRole.CUSTOMER },
    );

    expect(fb.hotelId).toBe(HOTEL_ID);
    expect(fb.rating).toBe(5);
    expect(fb.category).toBe(FeedbackCategory.FOOD);
  });

  it('allows Main Admin to share platform contact with vendors and exposes hotel contact to customers', async () => {
    const auditSpy = vi
      .spyOn(auditLogsService, 'record')
      .mockResolvedValue({});

    let savedContact = null;
    const mockRepo = {
      getPlatformContactSetting: vi.fn().mockImplementation(async () =>
        savedContact ? { settingValue: savedContact } : null,
      ),
      upsertPlatformContactSetting: vi.fn().mockImplementation(async (val) => {
        savedContact = val;
        return { settingValue: val };
      }),
      findActiveHotelBySlug: vi.fn().mockResolvedValue({
        id: HOTEL_ID,
        name: 'Grand Hotel',
        slug: 'grand-hotel',
        email: 'support@grandhotel.local',
        phone: '+91-9876543210',
        address: 'MG Road',
        city: 'Mumbai',
        country: 'India',
      }),
    };

    const service = new SupportService(mockRepo);
    const updated = await service.updatePlatformContact(
      {
        supportEmail: 'admin-help@hotelflow.local',
        supportPhone: '+91-9000000001',
        supportHours: '9 AM - 9 PM IST',
      },
      { adminUserId: 'admin-1' },
    );

    expect(updated.supportEmail).toBe('admin-help@hotelflow.local');
    expect(auditSpy).toHaveBeenCalledTimes(1);

    const vendorView = await service.getPlatformContact();
    expect(vendorView.supportPhone).toBe('+91-9000000001');

    const customerHotelContact = await service.getPublicHotelContact('grand-hotel');
    expect(customerHotelContact.contactEmail).toBe('support@grandhotel.local');
    expect(customerHotelContact.contactPhone).toBe('+91-9876543210');
  });

  it('supports Admin <-> Hotel Vendor live chat with IMAGE/STICKER and delivery/read ticks', async () => {
    vi.spyOn(sequelize, 'transaction').mockImplementation(async (fn) => fn({}));

    const chatTicket = {
      id: TICKET_ID,
      hotelId: HOTEL_ID,
      channelType: ChatChannelType.ADMIN_VENDOR,
      status: SupportTicketStatus.OPEN,
      update: vi.fn().mockResolvedValue({}),
    };

    const mockRepo = {
      findHotelById: vi.fn().mockResolvedValue({
        id: HOTEL_ID,
        name: 'Grand Hotel',
        archivedAt: null,
      }),
      findAdminVendorChatByHotel: vi.fn().mockResolvedValue(chatTicket),
      findTicketById: vi.fn().mockResolvedValue(chatTicket),
      createMessage: vi.fn().mockImplementation(async (data) => ({
        id: 'msg-img-1',
        ...data,
        createdAt: new Date(),
      })),
      markMessagesDelivered: vi.fn().mockResolvedValue({
        affectedCount: 1,
        timestamp: new Date(),
      }),
      markMessagesRead: vi.fn().mockResolvedValue({
        affectedCount: 1,
        timestamp: new Date(),
      }),
    };

    const service = new SupportService(mockRepo);

    const imgMsg = await service.sendAdminToVendorMessage(
      TICKET_ID,
      'admin-1',
      {
        messageType: ChatMessageType.IMAGE,
        mediaUrl: 'https://cdn.example.com/invoice-help.png',
        message: 'Check this invoice screenshot',
      },
    );
    expect(imgMsg.messageType).toBe(ChatMessageType.IMAGE);
    expect(imgMsg.deliveryStatus).toBe(MessageDeliveryStatus.SENT);

    const stickerMsg = await service.sendVendorToAdminMessage(
      HOTEL_ID,
      'vendor-1',
      {
        messageType: ChatMessageType.STICKER,
        stickerCode: 'thumbs_up',
      },
    );
    expect(stickerMsg.messageType).toBe(ChatMessageType.STICKER);
    expect(stickerMsg.stickerCode).toBe('thumbs_up');

    const delivered = await service.markChatDelivered(
      TICKET_ID,
      UserRole.HOTEL_VENDOR,
    );
    expect(delivered.affectedCount).toBe(1);
    expect(delivered.timestamp).toBeInstanceOf(Date);

    const read = await service.markChatRead(TICKET_ID, UserRole.HOTEL_VENDOR);
    expect(read.affectedCount).toBe(1);
    expect(read.timestamp).toBeInstanceOf(Date);
  });

  it('validates IMAGE message requires mediaUrl with HTTP 422', async () => {
    const app = createApp();
    const adminToken = signAccessToken({
      sub: '11111111-1111-4111-8111-111111111111',
      email: 'admin@hotelflow.local',
      role: UserRole.ADMIN,
      hotelId: null,
    });

    const res = await request(app)
      .post(`/api/v1/admin/chats/${TICKET_ID}/messages`)
      .set('Authorization', `Bearer ${adminToken}`)
      .send({ messageType: ChatMessageType.IMAGE });

    expect(res.status).toBe(422);
    expect(res.body.success).toBe(false);
  });
});
