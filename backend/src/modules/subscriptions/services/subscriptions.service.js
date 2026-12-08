const {
  BillingCycle,
  PlanType,
  SubscriptionHistoryAction,
  SubscriptionStatus,
  SubscriptionType,
} = require('../../../core/constants/roles');
const {
  BadRequestError,
  ConflictError,
  NotFoundError,
} = require('../../../core/errors/AppError');
const { buildPaginationMeta } = require('../../../core/utils/response');
const { Hotel, sequelize } = require('../../../database/models');
const {
  toPlanDto,
  toSubscriptionDto,
  toSubscriptionHistoryDto,
} = require('../dto/subscriptions.dto');
const { subscriptionsRepository } = require('../repositories/subscriptions.repository');

class SubscriptionsService {
  constructor(repo = subscriptionsRepository) {
    this.repo = repo;
  }

  async listPlans(query) {
    const { rows, count } = await this.repo.findAllPlans({
      page: query.page,
      limit: query.limit,
      search: query.search,
      planType: query.planType,
      isActive: query.isActive,
    });

    return {
      items: rows.map(toPlanDto),
      meta: buildPaginationMeta(query.page, query.limit, count),
    };
  }

  async getPlanById(id) {
    const plan = await this.repo.findPlanById(id);
    if (!plan || plan.archivedAt) {
      throw new NotFoundError('Subscription plan not found');
    }
    return toPlanDto(plan);
  }

  async createPlan(input) {
    const existing = await this.repo.findPlanByCode(input.code);
    if (existing) {
      throw new ConflictError('A subscription plan with this code already exists');
    }

    const plan = await this.repo.createPlan(input);
    return toPlanDto(plan);
  }

  async updatePlan(id, input) {
    const plan = await this.repo.findPlanById(id);
    if (!plan || plan.archivedAt) {
      throw new NotFoundError('Subscription plan not found');
    }

    const updated = await this.repo.updatePlan(plan, input);
    return toPlanDto(updated);
  }

  async updatePlanStatus(id, isActive) {
    const plan = await this.repo.findPlanById(id);
    if (!plan || plan.archivedAt) {
      throw new NotFoundError('Subscription plan not found');
    }

    const updated = await this.repo.updatePlan(plan, { isActive });
    return toPlanDto(updated);
  }

  async archivePlan(id) {
    const plan = await this.repo.findPlanById(id);
    if (!plan || plan.archivedAt) {
      throw new NotFoundError('Subscription plan not found');
    }

    const updated = await this.repo.updatePlan(plan, {
      isActive: false,
      archivedAt: new Date(),
    });
    return toPlanDto(updated);
  }

  async listSubscriptions(query) {
    const { rows, count } = await this.repo.findAllSubscriptions({
      page: query.page,
      limit: query.limit,
      status: query.status,
      subscriptionType: query.subscriptionType,
      expiringSoon: query.expiringSoon,
    });

    return {
      items: rows.map(toSubscriptionDto),
      meta: buildPaginationMeta(query.page, query.limit, count),
    };
  }

  async assignOrChangeHotelSubscription(hotelId, input, adminUserId, externalTransaction) {
    const run = async (transaction) => {
      const hotel = await Hotel.findByPk(hotelId, { transaction });
      if (!hotel) {
        throw new NotFoundError('Hotel not found');
      }

      const plan = await this.repo.findPlanById(input.planId);
      if (!plan || plan.archivedAt || !plan.isActive) {
        throw new NotFoundError('Active subscription plan not found');
      }

      const now = new Date();
      const startsAt = input.startsAt ? new Date(input.startsAt) : now;
      const isFree =
        plan.planType === PlanType.FREE ||
        input.subscriptionType === SubscriptionType.FREE;

      const subscriptionType =
        input.subscriptionType ??
        (isFree ? SubscriptionType.FREE : SubscriptionType.PAID);

      const isPermanent = Boolean(input.isPermanent && isFree);
      let expiresAt = input.expiresAt ? new Date(input.expiresAt) : null;

      if (!isPermanent && !expiresAt) {
        const defaultDays =
          plan.durationDays ??
          (input.billingCycle === BillingCycle.YEARLY ? 365 : 30);
        expiresAt = new Date(startsAt.getTime() + defaultDays * 24 * 60 * 60 * 1000);
      }

      if (isPermanent) {
        expiresAt = null;
      }

      const computedPrice = isFree
        ? '0.00'
        : input.priceAmount ??
          (input.billingCycle === BillingCycle.YEARLY
            ? String(plan.yearlyPrice)
            : String(plan.monthlyPrice));

      const previous = await this.repo.findCurrentHotelSubscription(hotelId);
      let action = isFree
        ? SubscriptionHistoryAction.FREE_GRANTED
        : SubscriptionHistoryAction.ASSIGNED;

      if (previous) {
        await this.repo.updateSubscription(
          previous,
          {
            status: SubscriptionStatus.CANCELLED,
            cancelledAt: now,
          },
          transaction,
        );

        if (!isFree && previous.plan) {
          const prevPrice = Number(previous.plan.monthlyPrice);
          const nextPrice = Number(plan.monthlyPrice);
          if (nextPrice > prevPrice) {
            action = SubscriptionHistoryAction.UPGRADED;
          } else if (nextPrice < prevPrice) {
            action = SubscriptionHistoryAction.DOWNGRADED;
          }
        }
      }

      const created = await this.repo.createSubscription(
        {
          hotelId,
          planId: plan.id,
          subscriptionType,
          billingCycle: isPermanent ? BillingCycle.LIFETIME : input.billingCycle,
          status: SubscriptionStatus.ACTIVE,
          isPermanent,
          startsAt,
          expiresAt,
          priceAmount: computedPrice,
          notes: input.notes ?? null,
          createdBy: adminUserId ?? null,
        },
        transaction,
      );

      await this.repo.createHistoryEntry(
        {
          hotelId,
          subscriptionId: created.id,
          fromPlanId: previous ? previous.planId : null,
          toPlanId: plan.id,
          action,
          previousExpiresAt: previous ? previous.expiresAt : null,
          newExpiresAt: expiresAt,
          performedBy: adminUserId ?? null,
          reason: input.notes ?? null,
        },
        transaction,
      );

      created.plan = plan;
      return toSubscriptionDto(created);
    };

    if (externalTransaction) {
      return run(externalTransaction);
    }

    return sequelize.transaction(run);
  }

  async extendHotelSubscription(hotelId, input, adminUserId) {
    return sequelize.transaction(async (transaction) => {
      const subscription = await this.repo.findLatestHotelSubscription(hotelId);
      if (!subscription) {
        throw new NotFoundError('No subscription found for this hotel');
      }

      const previousExpiresAt = subscription.expiresAt;
      let newExpiresAt;

      if (input.newExpiresAt) {
        newExpiresAt = new Date(input.newExpiresAt);
      } else {
        const baseDate =
          previousExpiresAt && previousExpiresAt.getTime() > Date.now()
            ? previousExpiresAt
            : new Date();
        newExpiresAt = new Date(
          baseDate.getTime() + input.extendDays * 24 * 60 * 60 * 1000,
        );
      }

      const updated = await this.repo.updateSubscription(
        subscription,
        {
          status: SubscriptionStatus.ACTIVE,
          isPermanent: false,
          expiresAt: newExpiresAt,
          renewedAt: new Date(),
        },
        transaction,
      );

      await this.repo.createHistoryEntry(
        {
          hotelId,
          subscriptionId: subscription.id,
          fromPlanId: subscription.planId,
          toPlanId: subscription.planId,
          action: SubscriptionHistoryAction.EXTENDED,
          previousExpiresAt,
          newExpiresAt,
          performedBy: adminUserId ?? null,
          reason: input.reason ?? null,
        },
        transaction,
      );

      return toSubscriptionDto(updated);
    });
  }

  async updateHotelSubscriptionStatus(hotelId, input, adminUserId) {
    return sequelize.transaction(async (transaction) => {
      const subscription = await this.repo.findLatestHotelSubscription(hotelId);
      if (!subscription) {
        throw new NotFoundError('No subscription found for this hotel');
      }

      if (subscription.status === input.status) {
        throw new BadRequestError(`Subscription is already ${input.status}`);
      }

      const actionMap = {
        [SubscriptionStatus.SUSPENDED]: SubscriptionHistoryAction.SUSPENDED,
        [SubscriptionStatus.ACTIVE]: SubscriptionHistoryAction.REACTIVATED,
        [SubscriptionStatus.CANCELLED]: SubscriptionHistoryAction.CANCELLED,
      };

      const updated = await this.repo.updateSubscription(
        subscription,
        {
          status: input.status,
          cancelledAt:
            input.status === SubscriptionStatus.CANCELLED
              ? new Date()
              : subscription.cancelledAt,
        },
        transaction,
      );

      await this.repo.createHistoryEntry(
        {
          hotelId,
          subscriptionId: subscription.id,
          fromPlanId: subscription.planId,
          toPlanId: subscription.planId,
          action: actionMap[input.status],
          previousExpiresAt: subscription.expiresAt,
          newExpiresAt: subscription.expiresAt,
          performedBy: adminUserId ?? null,
          reason: input.reason ?? null,
        },
        transaction,
      );

      return toSubscriptionDto(updated);
    });
  }

  async getHotelSubscriptionHistory(hotelId, query) {
    const hotel = await Hotel.findByPk(hotelId);
    if (!hotel) {
      throw new NotFoundError('Hotel not found');
    }

    const { rows, count } = await this.repo.findHotelHistory(hotelId, {
      page: query.page,
      limit: query.limit,
    });

    return {
      items: rows.map(toSubscriptionHistoryDto),
      meta: buildPaginationMeta(query.page, query.limit, count),
    };
  }
}

const subscriptionsService = new SubscriptionsService();

module.exports = {
  SubscriptionsService,
  subscriptionsService,
};
