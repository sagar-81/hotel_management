const { Notification } = require('../../../database/models');

class NotificationRepository {
  async create(data, transaction) {
    return Notification.create(data, { transaction });
  }

  async findAllByHotel(hotelId, options) {
    const where = { hotelId };
    if (typeof options.isRead === 'boolean') {
      where.isRead = options.isRead;
    }

    return Notification.findAndCountAll({
      where,
      limit: options.limit,
      offset: (options.page - 1) * options.limit,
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
