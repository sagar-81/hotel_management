const { Op } = require('sequelize');
const { HotelStatus } = require('../../../core/constants/roles');
const { Hotel, HotelUser, User } = require('../../../database/models');
const { normalizePagination } = require('../../../core/utils/pagination');

const ALLOWED_SORT_COLUMNS = new Set(['name', 'createdAt', 'updatedAt', 'status']);

class HotelsRepository {
  async findAll(options) {
    const where = { archivedAt: { [Op.is]: null } };

    if (options.status) {
      where.status = options.status;
    }

    if (options.search) {
      where[Op.or] = [
        { name: { [Op.like]: `%${options.search}%` } },
        { slug: { [Op.like]: `%${options.search}%` } },
        { hotelCode: { [Op.like]: `%${options.search}%` } },
      ];
    }

    const sortColumn =
      options.sortBy && ALLOWED_SORT_COLUMNS.has(options.sortBy)
        ? options.sortBy
        : 'createdAt';

    const { limit, offset } = normalizePagination(options);
    const sortOrder = options.sortOrder === 'ASC' ? 'ASC' : 'DESC';

    return Hotel.findAndCountAll({
      where,
      limit,
      offset,
      order: [[sortColumn, sortOrder]],
    });
  }

  async findById(id) {
    return Hotel.findByPk(id);
  }

  async findBySlug(slug) {
    return Hotel.findOne({ where: { slug } });
  }

  async findByHotelCode(hotelCode) {
    return Hotel.findOne({ where: { hotelCode } });
  }

  async create(data, transaction) {
    return Hotel.create(data, { transaction });
  }

  async assignUserToHotel(hotelId, userId, isPrimaryOwner, transaction) {
    return HotelUser.create(
      {
        hotelId,
        userId,
        isPrimaryOwner,
        isActive: true,
      },
      { transaction },
    );
  }

  async findPrimaryVendorUser(hotelId) {
    const membership = await HotelUser.findOne({
      where: { hotelId, isActive: true },
      include: [{ model: User, as: 'user' }],
      order: [
        ['isPrimaryOwner', 'DESC'],
        ['createdAt', 'ASC'],
      ],
    });

    return membership?.user ?? null;
  }

  async update(hotel, data, transaction) {
    return hotel.update(data, { transaction });
  }

  async countByStatus() {
    const notArchived = { archivedAt: { [Op.is]: null } };
    const [total, active, inactive, pending, suspended] = await Promise.all([
      Hotel.count({ where: notArchived }),
      Hotel.count({ where: { ...notArchived, status: HotelStatus.ACTIVE } }),
      Hotel.count({ where: { ...notArchived, status: HotelStatus.INACTIVE } }),
      Hotel.count({ where: { ...notArchived, status: HotelStatus.PENDING } }),
      Hotel.count({ where: { ...notArchived, status: HotelStatus.SUSPENDED } }),
    ]);

    return { total, active, inactive, pending, suspended };
  }
}

const hotelsRepository = new HotelsRepository();

module.exports = {
  HotelsRepository,
  hotelsRepository,
};
