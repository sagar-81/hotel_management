const { sendCreated, sendSuccess } = require('../../../core/utils/response');
const { subscriptionsService } = require('../services/subscriptions.service');

class SubscriptionsController {
  async listPlans(req, res, next) {
    try {
      const result = await subscriptionsService.listPlans(req.query);
      sendSuccess(
        res,
        result.items,
        'Subscription plans retrieved successfully',
        200,
        result.meta,
      );
    } catch (error) {
      next(error);
    }
  }

  async getPlan(req, res, next) {
    try {
      const plan = await subscriptionsService.getPlanById(String(req.params.id));
      sendSuccess(res, plan, 'Subscription plan retrieved successfully');
    } catch (error) {
      next(error);
    }
  }

  async createPlan(req, res, next) {
    try {
      const plan = await subscriptionsService.createPlan(req.body);
      sendCreated(res, plan, 'Subscription plan created successfully');
    } catch (error) {
      next(error);
    }
  }

  async updatePlan(req, res, next) {
    try {
      const plan = await subscriptionsService.updatePlan(
        String(req.params.id),
        req.body,
      );
      sendSuccess(res, plan, 'Subscription plan updated successfully');
    } catch (error) {
      next(error);
    }
  }

  async updatePlanStatus(req, res, next) {
    try {
      const plan = await subscriptionsService.updatePlanStatus(
        String(req.params.id),
        req.body.isActive,
      );
      sendSuccess(res, plan, 'Subscription plan status updated successfully');
    } catch (error) {
      next(error);
    }
  }

  async archivePlan(req, res, next) {
    try {
      const plan = await subscriptionsService.archivePlan(String(req.params.id));
      sendSuccess(res, plan, 'Subscription plan archived successfully');
    } catch (error) {
      next(error);
    }
  }

  async listSubscriptions(req, res, next) {
    try {
      const result = await subscriptionsService.listSubscriptions(req.query);
      sendSuccess(
        res,
        result.items,
        'Subscriptions retrieved successfully',
        200,
        result.meta,
      );
    } catch (error) {
      next(error);
    }
  }

  async assignHotelSubscription(req, res, next) {
    try {
      const sub = await subscriptionsService.assignOrChangeHotelSubscription(
        String(req.params.id),
        req.body,
        req.user?.id,
      );
      sendCreated(res, sub, 'Hotel subscription assigned successfully');
    } catch (error) {
      next(error);
    }
  }

  async extendHotelSubscription(req, res, next) {
    try {
      const sub = await subscriptionsService.extendHotelSubscription(
        String(req.params.id),
        req.body,
        req.user?.id,
      );
      sendSuccess(res, sub, 'Hotel subscription extended successfully');
    } catch (error) {
      next(error);
    }
  }

  async updateHotelSubscriptionStatus(req, res, next) {
    try {
      const sub = await subscriptionsService.updateHotelSubscriptionStatus(
        String(req.params.id),
        req.body,
        req.user?.id,
      );
      sendSuccess(res, sub, 'Hotel subscription status updated successfully');
    } catch (error) {
      next(error);
    }
  }

  async getHotelSubscriptionHistory(req, res, next) {
    try {
      const result = await subscriptionsService.getHotelSubscriptionHistory(
        String(req.params.id),
        req.query,
      );
      sendSuccess(
        res,
        result.items,
        'Hotel subscription history retrieved successfully',
        200,
        result.meta,
      );
    } catch (error) {
      next(error);
    }
  }
}

const subscriptionsController = new SubscriptionsController();

module.exports = {
  SubscriptionsController,
  subscriptionsController,
};
