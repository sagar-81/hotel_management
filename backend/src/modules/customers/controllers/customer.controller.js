const { sendCreated, sendSuccess } = require('../../../core/utils/response');
const { customerService } = require('../services/customer.service');

class CustomerController {
  async getMenuByQr(req, res, next) {
    try {
      const data = await customerService.getPublicMenuByQrToken(
        String(req.params.token),
        req.query,
      );
      sendSuccess(res, data, 'Public QR menu retrieved successfully');
    } catch (error) {
      next(error);
    }
  }

  async getMenuByHotelSlug(req, res, next) {
    try {
      const data = await customerService.getPublicMenuByHotelSlug(
        String(req.params.slug),
        req.query,
      );
      sendSuccess(res, data, 'Public hotel menu retrieved successfully');
    } catch (error) {
      next(error);
    }
  }

  async searchPublicProducts(req, res, next) {
    try {
      const data = await customerService.searchPublicProducts(
        String(req.params.hotelId),
        req.query,
      );
      sendSuccess(res, data, 'Menu products searched successfully');
    } catch (error) {
      next(error);
    }
  }

  async placeOrder(req, res, next) {
    try {
      const result = await customerService.placeOrder(req.body, req.user);
      sendCreated(res, result, 'Order placed successfully');
    } catch (error) {
      next(error);
    }
  }

  async trackOrder(req, res, next) {
    try {
      const order = await customerService.trackOrder(
        String(req.params.id),
        req.user,
        req.query.orderNumber,
      );
      sendSuccess(res, order, 'Order details retrieved successfully');
    } catch (error) {
      next(error);
    }
  }

  async rateOrderProduct(req, res, next) {
    try {
      const result = await customerService.rateOrderProduct(
        String(req.params.id),
        req.body,
        req.user,
      );
      sendCreated(res, result, 'Product rating submitted successfully');
    } catch (error) {
      next(error);
    }
  }

  async getPublicProductRatings(req, res, next) {
    try {
      const result = await customerService.getPublicProductRatings(
        String(req.params.id),
      );
      sendSuccess(res, result, 'Product ratings retrieved successfully');
    } catch (error) {
      next(error);
    }
  }

  async getCustomerOrderHistory(req, res, next) {
    try {
      const result = await customerService.getCustomerOrderHistory(
        req.user.id,
        req.query,
      );
      sendSuccess(
        res,
        result.items,
        'Order history retrieved successfully',
        200,
        result.meta,
      );
    } catch (error) {
      next(error);
    }
  }

  async appendOrderItems(req, res, next) {
    try {
      const updated = await customerService.appendItemsToOrder(
        String(req.params.id),
        req.body,
        { isVendor: false },
      );
      sendSuccess(res, updated, 'Items added to order successfully');
    } catch (error) {
      next(error);
    }
  }

  async updateOrderTip(req, res, next) {
    try {
      const updated = await customerService.updateOrderTip(
        String(req.params.id),
        req.body.tipAmount,
      );
      sendSuccess(res, updated, 'Tip updated successfully');
    } catch (error) {
      next(error);
    }
  }
}

const customerController = new CustomerController();

module.exports = {
  CustomerController,
  customerController,
};
