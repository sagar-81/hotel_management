const { Notification } = require('../../../database/models');
const { normalizePagination } = require('../../../core/utils/pagination');

class NotificationRepository {
  async create(data, transaction) {
    return Notification.create(data, { transaction });
  }

  async findAllByHotel(hotelId, options) {
    const where = { hotelId };
    if (typeof options.isRead === 'boolean') {
      where.isRead = options.isRead;
    }

    const { limit, offset } = normalizePagination(options);

    return Notification.findAndCountAll({
      where,
      limit,
      offset,
      order: [['createdAt', 'DESC']],
    });
  }

  async countUnreadByHotel(hotelId) {
    return Notification.count({ where: { hotelId, isRead: false } });
  }

  async findByIdAndHotel(id, hotelId) {
    return Notification.findOne({ where: { id, hotelId } });
  }

  async markAllReadByHotel(hotelId) {
    const [affectedCount] = await Notification.update(
      { isRead: true, readAt: new Date() },
      { where: { hotelId, isRead: false } },
    );
    return affectedCount;
  }
}

const notificationRepository = new NotificationRepository();

module.exports = {
  NotificationRepository,
  notificationRepository,
};
