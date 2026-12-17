const crypto = require('crypto');
const { Op } = require('sequelize');
const { HotelStatus, UserRole } = require('../../../core/constants/roles');
const { ConflictError, NotFoundError } = require('../../../core/errors/AppError');
const { hashPassword } = require('../../../core/utils/password');
const { buildPaginationMeta } = require('../../../core/utils/response');
const {
  Category,
  CustomerFeedback,
  DiningTable,
  HotelFaq,
  HotelFeatureOverride,
  HotelPaymentGatewayConfig,
  HotelUser,
  Notification,
  Order,
  OrderItem,
  PaymentTransaction,
  PaymentWebhookEvent,
  Product,
  ProductRating,
  QrCode,
  Receipt,
  RefreshToken,
  sequelize,
  Subscription,
  SubscriptionHistory,
  SupportMessage,
  SupportTicket,
  User,
} = require('../../../database/models');
const { subscriptionsService } = require('../../subscriptions/services/subscriptions.service');
const { toHotelDto } = require('../dto/hotels.dto');
const { hotelsRepository } = require('../repositories/hotels.repository');

function generateHotelCode() {
  return `HF-${crypto.randomBytes(3).toString('hex').toUpperCase()}`;
}

class HotelsService {
  constructor(repo = hotelsRepository) {
    this.repo = repo;
  }

  async listHotels(query = {}) {
    const page = Number(query.page || 1);
    const limit = Number(query.limit || 20);
    const sortOrder =
      String(query.sortOrder || 'DESC').toUpperCase() === 'ASC'
        ? 'ASC'
        : 'DESC';

    const { rows, count } = await this.repo.findAll({
      page,
      limit,
      search: query.search,
      status: query.status,
      sortBy: query.sortBy || 'createdAt',
      sortOrder,
    });

    return {
      items: rows.map(toHotelDto),
      meta: buildPaginationMeta(page, limit, count),
    };
  }

  async getHotelById(id) {
    const hotel = await this.repo.findById(id);
    if (!hotel || hotel.archivedAt) {
      throw new NotFoundError('Hotel not found');
    }
    return toHotelDto(hotel);
  }

  async createHotel(input, adminUserId) {
    const existingSlug = await this.repo.findBySlug(input.slug);
    if (existingSlug) {
      throw new ConflictError('A hotel with this slug already exists');
    }

    const hotelCode = input.hotelCode || generateHotelCode();
    const existingCode = await this.repo.findByHotelCode(hotelCode);
    if (existingCode) {
      throw new ConflictError('A hotel with this hotelCode already exists');
    }

    if (input.vendorUser) {
      const existingUser = await User.findOne({
        where: { email: input.vendorUser.email },
      });
      if (existingUser) {
        throw new ConflictError('A user with this vendor email already exists');
      }
    }

    const passwordHash = input.vendorUser
      ? await hashPassword(input.vendorUser.password)
      : null;

    const result = await sequelize.transaction(async (transaction) => {
      const hotel = await this.repo.create(
        {
          hotelCode,
          name: input.name,
          slug: input.slug,
          ownerName: input.ownerName ?? null,
          ownerEmail: input.ownerEmail ?? null,
          ownerMobile: input.ownerMobile ?? null,
          email: input.email ?? null,
          phone: input.phone ?? null,
          address: input.address ?? null,
          city: input.city ?? null,
          state: input.state ?? null,
          country: input.country ?? null,
          postalCode: input.postalCode ?? null,
          logoUrl: input.logoUrl?.trim() || null,
          coverImageUrl:
            input.coverImageUrl?.trim() ||
            (Array.isArray(input.images) && input.images.length > 0
              ? input.images[0]
              : null),
          images: Array.isArray(input.images) ? input.images.slice(0, 5) : [],
          category: input.category ?? null,
          currency: input.currency,
          taxRate: input.taxRate,
          status: input.status || HotelStatus.ACTIVE,
        },
        transaction,
      );

      if (input.vendorUser && passwordHash) {
        const vendor = await User.create(
          {
            email: input.vendorUser.email,
            passwordHash,
            fullName: input.vendorUser.fullName,
            phone: input.vendorUser.phone ?? null,
            role: UserRole.HOTEL_VENDOR,
          },
          { transaction },
        );

        await this.repo.assignUserToHotel(hotel.id, vendor.id, true, transaction);
      }

      let subscription = null;
      if (input.subscription) {
        subscription = await subscriptionsService.assignOrChangeHotelSubscription(
          hotel.id,
          input.subscription,
          adminUserId,
          transaction,
        );
      }

      return { hotel, subscription };
    });

    const dto = toHotelDto(result.hotel);
    if (result.subscription) {
      dto.subscription = result.subscription;
    }
    return dto;
  }

  async updateHotel(id, input) {
    const hotel = await this.repo.findById(id);
    if (!hotel || hotel.archivedAt) {
      throw new NotFoundError('Hotel not found');
    }

    const patch = { ...input };
    if (input.logoUrl !== undefined) {
      patch.logoUrl = input.logoUrl?.trim() || null;
    }
    if (input.coverImageUrl !== undefined) {
      patch.coverImageUrl = input.coverImageUrl?.trim() || null;
    }
    if (Array.isArray(input.images)) {
      patch.images = input.images.slice(0, 5);
      if (input.coverImageUrl === undefined && !hotel.coverImageUrl) {
        patch.coverImageUrl = patch.images[0] ?? null;
      }
    }

    const updated = await this.repo.update(hotel, patch);
    return toHotelDto(updated);
  }

  async updateHotelStatus(id, status) {
    const hotel = await this.repo.findById(id);
    if (!hotel || hotel.archivedAt) {
      throw new NotFoundError('Hotel not found');
    }

    const updated = await this.repo.update(hotel, { status });
    return toHotelDto(updated);
  }

  async archiveHotel(id) {
    const hotel = await this.repo.findById(id);
    if (!hotel || hotel.archivedAt) {
      throw new NotFoundError('Hotel not found');
    }

    const updated = await this.repo.update(hotel, {
      status: HotelStatus.INACTIVE,
      archivedAt: new Date(),
    });
    return toHotelDto(updated);
  }

  async resetVendorPassword(hotelId, newPassword) {
    const hotel = await this.repo.findById(hotelId);
    if (!hotel || hotel.archivedAt) {
      throw new NotFoundError('Hotel not found');
    }

    const vendor = await this.repo.findPrimaryVendorUser(hotelId);
    if (!vendor) {
      throw new NotFoundError('No active vendor account found for this hotel');
    }

    const passwordHash = await hashPassword(newPassword);

    await sequelize.transaction(async (transaction) => {
      await vendor.update({ passwordHash }, { transaction });
      await RefreshToken.update(
        { revokedAt: new Date() },
        {
          where: {
            userId: vendor.id,
            revokedAt: { [Op.is]: null },
          },
          transaction,
        },
      );
    });

    return {
      hotelId,
      vendorUserId: vendor.id,
      vendorEmail: vendor.email,
      passwordReset: true,
    };
  }

  async deleteHotelPermanently(id) {
    const hotel = await this.repo.findById(id);
    if (!hotel) {
      throw new NotFoundError('Hotel not found');
    }

    return sequelize.transaction(async (transaction) => {
      const memberships = await HotelUser.findAll({
        where: { hotelId: id },
        attributes: ['userId'],
        transaction,
      });
      const candidateUserIds = [
        ...new Set(memberships.map((m) => m.userId).filter(Boolean)),
      ];

      await OrderItem.destroy({ where: { hotelId: id }, transaction });
      await Order.destroy({ where: { hotelId: id }, transaction });
      await ProductRating.destroy({ where: { hotelId: id }, transaction });
      await Product.destroy({ where: { hotelId: id }, transaction });
      await Category.destroy({ where: { hotelId: id }, transaction });
      await QrCode.destroy({ where: { hotelId: id }, transaction });
      await DiningTable.destroy({ where: { hotelId: id }, transaction });
      await Receipt.destroy({ where: { hotelId: id }, transaction });
      await PaymentTransaction.destroy({ where: { hotelId: id }, transaction });
      await PaymentWebhookEvent.destroy({ where: { hotelId: id }, transaction });
      await HotelPaymentGatewayConfig.destroy({ where: { hotelId: id }, transaction });
      await SubscriptionHistory.destroy({ where: { hotelId: id }, transaction });
      await Subscription.destroy({ where: { hotelId: id }, transaction });
      await HotelFeatureOverride.destroy({ where: { hotelId: id }, transaction });
      await SupportMessage.destroy({ where: { hotelId: id }, transaction });
      await SupportTicket.destroy({ where: { hotelId: id }, transaction });
      await CustomerFeedback.destroy({ where: { hotelId: id }, transaction });
      await HotelFaq.destroy({ where: { hotelId: id }, transaction });
      await Notification.destroy({ where: { hotelId: id }, transaction });
      await HotelUser.destroy({ where: { hotelId: id }, transaction });

      let deletedUsersCount = 0;
      if (candidateUserIds.length > 0) {
        for (const userId of candidateUserIds) {
          const remainingMemberships = await HotelUser.count({
            where: { userId },
            transaction,
          });
          if (remainingMemberships > 0) continue;

          const user = await User.findByPk(userId, { transaction });
          if (!user || user.role === UserRole.ADMIN) continue;

          await RefreshToken.destroy({ where: { userId }, transaction });
          await user.destroy({ transaction });
          deletedUsersCount += 1;
        }
      }

      const hotelName = hotel.name;
      await hotel.destroy({ transaction });

      return {
        id,
        name: hotelName,
        deletedUsersCount,
      };
    });
  }
}

const hotelsService = new HotelsService();

module.exports = {
  HotelsService,
  hotelsService,
};
