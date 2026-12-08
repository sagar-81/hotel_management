const { ForbiddenError } = require('../../../core/errors/AppError');
const { sendSuccess } = require('../../../core/utils/response');
const { vendorsService } = require('../services/vendors.service');

class VendorsController {
  async getDashboard(req, res, next) {
    try {
      if (!req.tenantId) {
        throw new ForbiddenError('Tenant context is required');
      }
      const dashboard = await vendorsService.getDashboard(req.tenantId);
      sendSuccess(res, dashboard, 'Vendor dashboard retrieved successfully');
    } catch (error) {
      next(error);
    }
  }

  async getProfile(req, res, next) {
    try {
      if (!req.tenantId) {
        throw new ForbiddenError('Tenant context is required');
      }
      const hotel = await vendorsService.getHotelProfile(req.tenantId);
      sendSuccess(res, hotel, 'Vendor hotel profile retrieved successfully');
    } catch (error) {
      next(error);
    }
  }

  async updateProfile(req, res, next) {
    try {
      if (!req.tenantId) {
        throw new ForbiddenError('Tenant context is required');
      }
      const hotel = await vendorsService.updateHotelProfile(
        req.tenantId,
        req.body,
      );
      sendSuccess(res, hotel, 'Vendor hotel profile updated successfully');
    } catch (error) {
      next(error);
    }
  }

  async getScopedHotel(req, res, next) {
    try {
      const hotel = await vendorsService.getHotelProfile(
        String(req.params.hotelId),
      );
      sendSuccess(res, hotel, 'Tenant hotel retrieved successfully');
    } catch (error) {
      next(error);
    }
  }
}

const vendorsController = new VendorsController();

module.exports = {
  VendorsController,
  vendorsController,
};
