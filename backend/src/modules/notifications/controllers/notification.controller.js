const { sendSuccess } = require('../../../core/utils/response');
const { notificationService } = require('../services/notification.service');

class NotificationController {
  async list(req, res, next) {
    try {
      const result = await notificationService.listVendorNotifications(
        req.tenantId,
        req.query,
      );
      sendSuccess(
        res,
        result.items,
        'Notifications retrieved successfully',
        200,
        result.meta,
      );
    } catch (error) {
      next(error);
    }
  }

  async markRead(req, res, next) {
    try {
      const updated = await notificationService.markAsRead(
        req.tenantId,
        String(req.params.id),
      );
      sendSuccess(res, updated, 'Notification marked as read');
    } catch (error) {
      next(error);
    }
  }

  async markAllRead(req, res, next) {
    try {
      const result = await notificationService.markAllAsRead(req.tenantId);
      sendSuccess(res, result, 'All notifications marked as read');
    } catch (error) {
      next(error);
    }
  }
}

const notificationController = new NotificationController();

module.exports = {
  NotificationController,
  notificationController,
};
