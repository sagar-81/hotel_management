const { sendSuccess } = require('../../../core/utils/response');
const { featureService } = require('../services/feature.service');

function extractContext(req) {
  return {
    adminUserId: req.user?.id,
    ipAddress: req.ip,
    requestId: req.requestId,
  };
}

class FeatureController {
  async getPlatformFeatures(_req, res, next) {
    try {
      const features = await featureService.getPlatformFeatures();
      sendSuccess(res, features, 'Platform features retrieved successfully');
    } catch (error) {
      next(error);
    }
  }

  async updatePlatformFeatures(req, res, next) {
    try {
      const features = await featureService.updatePlatformFeatures(
        req.body.features,
        extractContext(req),
      );
      sendSuccess(res, features, 'Platform features updated successfully');
    } catch (error) {
      next(error);
    }
  }

  async getHotelFeatures(req, res, next) {
    try {
      const result = await featureService.getHotelFeatures(String(req.params.id));
      sendSuccess(res, result, 'Hotel feature matrix retrieved successfully');
    } catch (error) {
      next(error);
    }
  }

  async updateHotelFeature(req, res, next) {
    try {
      const override = await featureService.setHotelFeatureOverride(
        String(req.params.id),
        req.body,
        extractContext(req),
      );
      sendSuccess(res, override, 'Hotel feature override updated successfully');
    } catch (error) {
      next(error);
    }
  }
}

const featureController = new FeatureController();

module.exports = {
  FeatureController,
  featureController,
};
