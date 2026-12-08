const { z } = require('zod');
const {
  ChatMessageType,
  FeedbackCategory,
  SupportTicketStatus,
} = require('../../../core/constants/roles');

const updateHotelPoliciesSchema = z.object({
  termsAndConditions: z.string().trim().max(20000).optional().nullable(),
  privacyPolicy: z.string().trim().max(20000).optional().nullable(),
});

const createFaqSchema = z.object({
  question: z.string().trim().min(3).max(500),
  answer: z.string().trim().min(2).max(5000),
  sortOrder: z.coerce.number().int().min(0).default(0),
  isActive: z.boolean().default(true),
});

const updateFaqSchema = createFaqSchema.partial();

const submitFeedbackSchema = z.object({
  hotelSlug: z.string().trim().min(2).max(160),
  orderId: z.string().uuid().optional().nullable(),
  category: z.nativeEnum(FeedbackCategory).default(FeedbackCategory.OTHER),
  rating: z.coerce.number().int().min(1).max(5).optional().nullable(),
  message: z.string().trim().min(3).max(2000),
});

const replyFeedbackSchema = z.object({
  vendorReply: z.string().trim().min(1).max(2000),
});

const createSupportTicketSchema = z.object({
  hotelSlug: z.string().trim().min(2).max(160),
  subject: z.string().trim().min(3).max(200),
  message: z.string().trim().min(1).max(2000),
  guestName: z.string().trim().min(1).max(120).optional(),
  guestContact: z.string().trim().min(3).max(120).optional(),
});

const sendSupportMessageSchema = z
  .object({
    messageType: z.nativeEnum(ChatMessageType).default(ChatMessageType.TEXT),
    message: z.string().trim().max(2000).optional().nullable(),
    mediaUrl: z.string().trim().url().max(512).optional().nullable(),
    stickerCode: z.string().trim().min(1).max(80).optional().nullable(),
  })
  .superRefine((data, ctx) => {
    if (
      data.messageType === ChatMessageType.TEXT &&
      (!data.message || data.message.trim().length === 0)
    ) {
      ctx.addIssue({
        code: z.ZodIssueCode.custom,
        message: 'message is required for TEXT messages',
        path: ['message'],
      });
    }
    if (data.messageType === ChatMessageType.IMAGE && !data.mediaUrl) {
      ctx.addIssue({
        code: z.ZodIssueCode.custom,
        message: 'mediaUrl is required for IMAGE messages',
        path: ['mediaUrl'],
      });
    }
    if (
      data.messageType === ChatMessageType.STICKER &&
      !data.stickerCode &&
      !data.mediaUrl
    ) {
      ctx.addIssue({
        code: z.ZodIssueCode.custom,
        message: 'stickerCode or mediaUrl is required for STICKER messages',
        path: ['stickerCode'],
      });
    }
  });

const updateTicketStatusSchema = z.object({
  status: z.nativeEnum(SupportTicketStatus),
});

const updatePlatformContactSchema = z.object({
  supportEmail: z.string().trim().email('Valid support email is required'),
  supportPhone: z.string().trim().min(5).max(30),
  supportHours: z.string().trim().max(120).optional().nullable(),
  whatsappNumber: z.string().trim().max(30).optional().nullable(),
});

module.exports = {
  updateHotelPoliciesSchema,
  createFaqSchema,
  updateFaqSchema,
  submitFeedbackSchema,
  replyFeedbackSchema,
  createSupportTicketSchema,
  sendSupportMessageSchema,
  updateTicketStatusSchema,
  updatePlatformContactSchema,
};
