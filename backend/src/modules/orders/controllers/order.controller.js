const { sendCreated, sendSuccess } = require('../../../core/utils/response');
const { orderService } = require('../services/order.service');

class OrderController {
  async createQuickOrder(req, res, next) {
    try {
      const created = await orderService.createQuickOrder(
        req.tenantId,
        req.body,
        req.user?.role,
        req.user?.id ?? null,
      );
      sendCreated(res, created, 'Quick order sent to kitchen successfully');
    } catch (error) {
      next(error);
    }
  }

  async markAsKhata(req, res, next) {
    try {
      const result = await orderService.markOrderAsKhata(
        req.tenantId,
        req.user?.id ?? null,
        String(req.params.id),
        req.body,
      );
      sendSuccess(res, result, 'Order added to Customer Khata (Udhar)');
    } catch (error) {
      next(error);
    }
  }

  async mergeOrders(req, res, next) {
    try {
      const updated = await orderService.mergeOrders(
        req.tenantId,
        String(req.params.id),
        req.body.sourceOrderId,
      );
      sendSuccess(res, updated, 'Orders merged into one bill successfully');
    } catch (error) {
      next(error);
    }
  }

  async list(req, res, next) {
    try {
      const result = await orderService.listVendorOrders(
        req.tenantId,
        req.query,
        req.user?.role,
        req.user?.id ?? null,
      );
      sendSuccess(
        res,
        result.items,
        'Orders retrieved successfully',
        200,
        result.meta,
      );
    } catch (error) {
      next(error);
    }
  }

  async getById(req, res, next) {
    try {
      const order = await orderService.getVendorOrder(
        req.tenantId,
        String(req.params.id),
        req.user?.role,
        req.user?.id ?? null,
      );
      sendSuccess(res, order, 'Order retrieved successfully');
    } catch (error) {
      next(error);
    }
  }

  async getTodaySummary(req, res, next) {
    try {
      const summary = await orderService.getTodayOrdersSummary(req.tenantId);
      sendSuccess(res, summary, "Today's orders summary retrieved successfully");
    } catch (error) {
      next(error);
    }
  }

  async updateStatus(req, res, next) {
    try {
      const updated = await orderService.updateVendorOrderStatus(
        req.tenantId,
        String(req.params.id),
        req.body,
        req.user?.role,
        req.user?.id ?? null,
      );
      sendSuccess(res, updated, 'Order status updated successfully');
    } catch (error) {
      next(error);
    }
  }

  async assignWaiter(req, res, next) {
    try {
      const updated = await orderService.assignWaiterToOrder(
        req.tenantId,
        String(req.params.id),
        req.body.waiterId ?? null,
      );
      sendSuccess(res, updated, 'Waiter assigned to order successfully');
    } catch (error) {
      next(error);
    }
  }

  async addPrepTime(req, res, next) {
    try {
      const updated = await orderService.addExtraPrepTime(
        req.tenantId,
        String(req.params.id),
        Number(req.body.extraMinutes),
      );
      sendSuccess(res, updated, 'Estimated waiting time updated');
    } catch (error) {
      next(error);
    }
  }

  async transferTable(req, res, next) {
    try {
      const updated = await orderService.transferOrderTable(
        req.tenantId,
        String(req.params.id),
        req.body.tableId,
      );
      sendSuccess(res, updated, 'Order transferred to new table successfully');
    } catch (error) {
      next(error);
    }
  }

  async getKot(req, res, next) {
    try {
      const kot = await orderService.getKotPrintData(
        req.tenantId,
        String(req.params.id),
      );
      sendSuccess(res, kot, 'Kitchen order ticket retrieved successfully');
    } catch (error) {
      next(error);
    }
  }

  async printKot(req, res, next) {
    try {
      const result = await orderService.printKotToKitchen(
        req.tenantId,
        String(req.params.id),
      );
      sendSuccess(res, result, 'Kitchen print job processed');
    } catch (error) {
      next(error);
    }
  }

  async appendItems(req, res, next) {
    try {
      const { customerService } = require('../../customers/services/customer.service');
      const updated = await customerService.appendItemsToOrder(
        String(req.params.id),
        req.body,
        { hotelId: req.tenantId, isVendor: true },
      );
      sendSuccess(res, updated, 'Items added to order bill successfully');
    } catch (error) {
      next(error);
    }
  }

  async adjustItemQuantity(req, res, next) {
    try {
      const updated = await orderService.adjustOrderItemQuantity(
        req.tenantId,
        req.user?.id ?? null,
        String(req.params.id),
        String(req.params.itemId),
        req.body,
      );
      sendSuccess(res, updated, 'Order item quantity updated successfully');
    } catch (error) {
      next(error);
    }
  }
}

const orderController = new OrderController();

module.exports = {
  OrderController,
  orderController,
};
