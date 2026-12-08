const { Op } = require('sequelize');
const { logger } = require('../config/logger');
const {
  SubscriptionHistoryAction,
  SubscriptionStatus,
} = require('../core/constants/roles');
const {
  sequelize,
  Subscription,
  SubscriptionHistory,
} = require('../database/models');

const DEFAULT_GRACE_PERIOD_DAYS = 3;
const DEFAULT_INTERVAL_MS = 60 * 60 * 1000; // 1 hour

async function processExpiredSubscriptions(
  gracePeriodDays = DEFAULT_GRACE_PERIOD_DAYS,
) {
  const cutoffDate = new Date(
    Date.now() - gracePeriodDays * 24 * 60 * 60 * 1000,
  );

  const expiredList = await Subscription.findAll({
    where: {
      status: SubscriptionStatus.ACTIVE,
      isPermanent: false,
      expiresAt: { [Op.lt]: cutoffDate },
    },
  });

  if (expiredList.length === 0) {
    return { expiredCount: 0 };
  }

  let expiredCount = 0;

  for (const sub of expiredList) {
    await sequelize.transaction(async (transaction) => {
      await sub.update({ status: SubscriptionStatus.EXPIRED }, { transaction });
      await SubscriptionHistory.create(
        {
          hotelId: sub.hotelId,
          subscriptionId: sub.id,
          fromPlanId: sub.planId,
          toPlanId: sub.planId,
          action: SubscriptionHistoryAction.EXPIRED,
          previousExpiresAt: sub.expiresAt,
          newExpiresAt: sub.expiresAt,
          reason: `Automatically expired after ${gracePeriodDays}-day grace period`,
        },
        { transaction },
      );
      expiredCount += 1;
    });
  }

  logger.info({ expiredCount }, 'Processed expired subscriptions');
  return { expiredCount };
}

function startSubscriptionExpiryJob(
  intervalMs = DEFAULT_INTERVAL_MS,
  gracePeriodDays = DEFAULT_GRACE_PERIOD_DAYS,
) {
  const timer = setInterval(() => {
    void processExpiredSubscriptions(gracePeriodDays).catch((err) => {
      logger.error({ err }, 'Subscription expiry job failed');
    });
  }, intervalMs);

  timer.unref();
  return timer;
}

module.exports = {
  processExpiredSubscriptions,
  startSubscriptionExpiryJob,
  DEFAULT_GRACE_PERIOD_DAYS,
};
