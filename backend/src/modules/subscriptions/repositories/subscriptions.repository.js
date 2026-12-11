const { Op } = require('sequelize');
const { SubscriptionStatus } = require('../../../core/constants/roles');
const {
  Hotel,
  Subscription,
  SubscriptionHistory,
  SubscriptionPlan,
} = require('../../../database/models');
const { normalizePagination } = require('../../../core/utils/pagination');

class SubscriptionsRepository {
  async findAllPlans(options) {
    const where = { archivedAt: { [Op.is]: null } };

    if (typeof options.isActive === 'boolean') {
      where.isActive = options.isActive;
    }

    if (options.planType) {
      where.planType = options.planType;
    }

    if (options.search) {
      where[Op.or] = [
        { name: { [Op.like]: `%${options.search}%` } },
        { code: { [Op.like]: `%${options.search}%` } },
      ];
    }

    const { limit, offset } = normalizePagination(options);

    return SubscriptionPlan.findAndCountAll({
      where,
      limit,
      offset,
      order: [['monthlyPrice', 'ASC']],
    });
  }

  async findPlanById(id) {
    return SubscriptionPlan.findByPk(id);
  }

  async findPlanByCode(code) {
    return SubscriptionPlan.findOne({ where: { code } });
  }

  async createPlan(data, transaction) {
    return SubscriptionPlan.create(data, { transaction });
  }

  async updatePlan(plan, data, transaction) {
    return plan.update(data, { transaction });
  }

  async countSubscriptionsForPlan(planId) {
    return Subscription.count({ where: { planId } });
  }

  async findAllSubscriptions(options) {
    const where = {};

    if (options.status) {
      where.status = options.status;
    }

    if (options.subscriptionType) {
      where.subscriptionType = options.subscriptionType;
    }

    if (options.expiringSoon) {
      const now = new Date();
      const soon = new Date(now.getTime() + 7 * 24 * 60 * 60 * 1000);
      where.status = SubscriptionStatus.ACTIVE;
      where.isPermanent = false;
      where.expiresAt = { [Op.between]: [now, soon] };
    }

    const { limit, offset } = normalizePagination(options);

    return Subscription.findAndCountAll({
      where,
      include: [
        { model: SubscriptionPlan, as: 'plan' },
        { model: Hotel, as: 'hotel', attributes: ['id', 'name', 'hotelCode', 'status'] },
      ],
      limit,
      offset,
      order: [['createdAt', 'DESC']],
    });
  }

  async findCurrentHotelSubscription(hotelId) {
    return Subscription.findOne({
      where: {
        hotelId,
        status: { [Op.in]: [SubscriptionStatus.ACTIVE, SubscriptionStatus.SUSPENDED] },
      },
      include: [{ model: SubscriptionPlan, as: 'plan' }],
      order: [['createdAt', 'DESC']],
    });
  }

  async findLatestHotelSubscription(hotelId) {
    return Subscription.findOne({
      where: { hotelId },
      include: [{ model: SubscriptionPlan, as: 'plan' }],
      order: [['createdAt', 'DESC']],
    });
  }

  async createSubscription(data, transaction) {
    return Subscription.create(data, { transaction });
  }

  async updateSubscription(subscription, data, transaction) {
    return subscription.update(data, { transaction });
  }

  async createHistoryEntry(data, transaction) {
    return SubscriptionHistory.create(data, { transaction });
  }

  async findHotelHistory(hotelId, options) {
    const { limit, offset } = normalizePagination(options);
    return SubscriptionHistory.findAndCountAll({
      where: { hotelId },
      limit,
      offset,
      order: [['createdAt', 'DESC']],
    });
  }
}

const subscriptionsRepository = new SubscriptionsRepository();

module.exports = {
  SubscriptionsRepository,
  subscriptionsRepository,
};
