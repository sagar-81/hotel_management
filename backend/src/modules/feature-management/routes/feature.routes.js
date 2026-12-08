const { Router } = require('express');
const { validateRequest } = require('../../../core/middleware/validate.middleware');
const { featureController } = require('../controllers/feature.controller');
const { updatePlatformFeaturesSchema } = require('../validators/feature.validator');

const router = Router();

router.get('/platform', (req, res, next) =>
  featureController.getPlatformFeatures(req, res, next),
);

router.put(
  '/platform',
  validateRequest({ body: updatePlatformFeaturesSchema }),
  (req, res, next) => featureController.updatePlatformFeatures(req, res, next),
);

module.exports = { featureAdminRoutes: router };
