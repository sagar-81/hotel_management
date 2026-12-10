const { Subscription, SubscriptionPlan } = require('../../../database/models');
const { hotelsService } = require('../../hotels/services/hotels.service');
const { orderRepository } = require('../../orders/repositories/order.repository');

const DAY_MS = 24 * 60 * 60 * 1000;

function buildSubscriptionSummary(sub) {
  if (!sub) return null;
  const now = new Date();
  const startsAt = sub.startsAt ? new Date(sub.startsAt) : new Date(sub.createdAt);
  const expiresAt = sub.expiresAt ? new Date(sub.expiresAt) : null;

  if (sub.isPermanent || !expiresAt) {
    return {
      id: sub.id,
      planName: sub.plan?.name || 'Lifetime Plan',
      planCode: sub.plan?.code || 'LIFETIME',
      billingCycle: sub.billingCycle,
      subscriptionType: sub.subscriptionType,
      status: sub.status,
      isPermanent: true,
      startsAt,
      expiresAt: null,
      totalDays: null,
      daysRemaining: null,
      progress: 1,
    };
  }

  const totalDays = Math.max(1, Math.ceil((expiresAt - startsAt) / DAY_MS));
  const daysRemaining = Math.max(0, Math.ceil((expiresAt - now) / DAY_MS));
  const progress = Number(
    Math.min(1, Math.max(0, daysRemaining / totalDays)).toFixed(4),
  );

  return {
    id: sub.id,
    planName: sub.plan?.name || 'Active Plan',
    planCode: sub.plan?.code || 'PLAN',
    billingCycle: sub.billingCycle,
    subscriptionType: sub.subscriptionType,
    status: sub.status,
    isPermanent: false,
    startsAt,
    expiresAt,
    totalDays,
    daysRemaining,
    progress,
  };
}

class VendorsService {
  async getDashboard(hotelId) {
    const [hotel, orderStats] = await Promise.all([
      hotelsService.getHotelById(hotelId),
      orderRepository.getDashboardStatsByHotel(hotelId),
    ]);
    return { hotel, orderStats };
  }

  async getHotelProfile(hotelId) {
    const [hotel, latestSub] = await Promise.all([
      hotelsService.getHotelById(hotelId),
      Subscription.findOne({
        where: { hotelId },
        include: [{ model: SubscriptionPlan, as: 'plan' }],
        order: [['createdAt', 'DESC']],
      }).catch(() => null),
    ]);
    const plain = hotel?.toJSON ? hotel.toJSON() : { ...hotel };
    return {
      ...plain,
      subscriptionSummary: buildSubscriptionSummary(latestSub),
    };
  }

  async updateHotelProfile(hotelId, input) {
    return hotelsService.updateHotel(hotelId, input);
  }
}

const vendorsService = new VendorsService();

module.exports = {
  VendorsService,
  vendorsService,
};
