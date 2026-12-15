const { Subscription, SubscriptionPlan } = require('../../../database/models');
const { hotelsService } = require('../../hotels/services/hotels.service');
const { orderRepository } = require('../../orders/repositories/order.repository');

const DAY_MS = 24 * 60 * 60 * 1000;

function buildSubscriptionSummary(sub) {
  if (!sub) {
    return {
      id: null,
      planName: 'Free Starter',
      planCode: 'FREE_STARTER',
      planType: 'FREE',
      billingCycle: 'FREE',
      displayCycle: 'FREE',
      subscriptionType: 'FREE',
      status: 'ACTIVE',
      isPermanent: true,
      maxTables: 2,
      maxProducts: 10,
      monthlyPrice: '0.00',
      yearlyPrice: '0.00',
      startsAt: null,
      expiresAt: null,
      totalDays: null,
      daysRemaining: null,
      progress: 1,
    };
  }
  const now = new Date();
  const startsAt = sub.startsAt ? new Date(sub.startsAt) : new Date(sub.createdAt);
  const expiresAt = sub.expiresAt ? new Date(sub.expiresAt) : null;
  const isFree =
    sub.subscriptionType === 'FREE' || sub.plan?.planType === 'FREE';
  const displayCycle = isFree ? 'FREE' : sub.billingCycle;

  const baseInfo = {
    id: sub.id,
    planName: sub.plan?.name || (isFree ? 'Free Starter' : 'Active Plan'),
    planCode: sub.plan?.code || (isFree ? 'FREE_STARTER' : 'PLAN'),
    planType: sub.plan?.planType || (isFree ? 'FREE' : 'PAID'),
    billingCycle: sub.billingCycle,
    displayCycle,
    subscriptionType: sub.subscriptionType,
    status: sub.status,
    maxTables: sub.plan?.maxTables ?? (isFree ? 2 : null),
    maxProducts: sub.plan?.maxProducts ?? (isFree ? 10 : null),
    monthlyPrice: String(sub.plan?.monthlyPrice ?? '0.00'),
    yearlyPrice: String(sub.plan?.yearlyPrice ?? '0.00'),
  };

  if (sub.isPermanent || !expiresAt) {
    return {
      ...baseInfo,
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
    ...baseInfo,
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
    const [hotel, latestSub, availablePlans] = await Promise.all([
      hotelsService.getHotelById(hotelId),
      Subscription.findOne({
        where: { hotelId },
        include: [{ model: SubscriptionPlan, as: 'plan' }],
        order: [['createdAt', 'DESC']],
      }).catch(() => null),
      SubscriptionPlan.findAll({
        where: { isActive: true },
        order: [['monthlyPrice', 'ASC']],
      }).catch(() => []),
    ]);
    const plain = hotel?.toJSON ? hotel.toJSON() : { ...hotel };
    return {
      ...plain,
      subscriptionSummary: buildSubscriptionSummary(latestSub),
      availablePlans,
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
