const crypto = require('crypto');
const { Op } = require('sequelize');
const { HotelStatus, UserRole } = require('../../../core/constants/roles');
const { ConflictError, NotFoundError } = require('../../../core/errors/AppError');
const { hashPassword } = require('../../../core/utils/password');
const { buildPaginationMeta } = require('../../../core/utils/response');
const { RefreshToken, sequelize, User } = require('../../../database/models');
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

  async listHotels(query) {
    const { rows, count } = await this.repo.findAll({
      page: query.page,
      limit: query.limit,
      search: query.search,
      status: query.status,
      sortBy: query.sortBy,
      sortOrder: query.sortOrder.toUpperCase() === 'ASC' ? 'ASC' : 'DESC',
    });

    return {
      items: rows.map(toHotelDto),
      meta: buildPaginationMeta(query.page, query.limit, count),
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
          logoUrl: input.logoUrl ?? null,
          coverImageUrl: input.coverImageUrl ?? null,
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

    const updated = await this.repo.update(hotel, input);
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
}

const hotelsService = new HotelsService();

module.exports = {
  HotelsService,
  hotelsService,
};
