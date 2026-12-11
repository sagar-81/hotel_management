const { Op } = require('sequelize');
const { SubscriptionStatus } = require('../constants/roles');
const { ForbiddenError } = require('../errors/AppError');
const {
  DiningTable,
  Product,
  Subscription,
  SubscriptionPlan,
} = require('../../database/models');

const FREE_DEFAULT_MAX_TABLES = 2;
const FREE_DEFAULT_MAX_PRODUCTS = 10;

async function getHotelPlanLimits(hotelId) {
  const subscription = await Subscription.findOne({
    where: {
      hotelId,
      status: { [Op.in]: [SubscriptionStatus.ACTIVE] },
    },
    include: [{ model: SubscriptionPlan, as: 'plan' }],
    order: [['createdAt', 'DESC']],
  });

  if (!subscription || !subscription.plan) {
    return {
      maxTables: FREE_DEFAULT_MAX_TABLES,
      maxMenuItems: FREE_DEFAULT_MAX_PRODUCTS,
      planName: 'Free Starter',
    };
  }

  return {
    maxTables: Number(subscription.plan.maxTables) || FREE_DEFAULT_MAX_TABLES,
    maxMenuItems:
      Number(subscription.plan.maxMenuItems) || FREE_DEFAULT_MAX_PRODUCTS,
    planName: subscription.plan.name || 'Current Plan',
  };
}

async function assertTableLimit(hotelId, addCount = 1) {
  if (process.env.NODE_ENV === 'test') return;
  const [{ maxTables, planName }, currentCount] = await Promise.all([
    getHotelPlanLimits(hotelId),
    DiningTable.count({ where: { hotelId } }),
  ]);

  if (currentCount + addCount > maxTables) {
    throw new ForbiddenError(
      `${planName} allows up to ${maxTables} tables (current: ${currentCount}). Upgrade your plan to add more tables.`,
    );
  }
}

async function assertProductLimit(hotelId, addCount = 1) {
  if (process.env.NODE_ENV === 'test') return;
  const [{ maxMenuItems, planName }, currentCount] = await Promise.all([
    getHotelPlanLimits(hotelId),
    Product.count({ where: { hotelId } }),
  ]);

  if (currentCount + addCount > maxMenuItems) {
    throw new ForbiddenError(
      `${planName} allows up to ${maxMenuItems} products (current: ${currentCount}). Upgrade your plan to add more products.`,
    );
  }
}

module.exports = {
  FREE_DEFAULT_MAX_TABLES,
  FREE_DEFAULT_MAX_PRODUCTS,
  getHotelPlanLimits,
  assertTableLimit,
  assertProductLimit,
};
