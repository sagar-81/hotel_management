const { ForbiddenError } = require('../../../core/errors/AppError');
const { featureService } = require('../services/feature.service');

function requireFeature(featureKey) {
  return async (req, _res, next) => {
    try {
      const hotelId = req.tenantId || req.params.hotelId;
      if (!hotelId) {
        next(new ForbiddenError('Hotel context required for feature check'));
        return;
      }

      const enabled = await featureService.isFeatureEnabledForHotel(
        hotelId,
        featureKey,
      );
      if (!enabled) {
        next(
          new ForbiddenError(
            `Feature "${featureKey}" is not enabled for this hotel`,
          ),
        );
        return;
      }

      next();
    } catch (error) {
      next(error);
    }
  };
}

module.exports = { requireFeature };
