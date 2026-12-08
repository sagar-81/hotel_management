const { z } = require('zod');
const { FEATURE_KEYS } = require('../../../core/constants/roles');

const featureKeyEnum = z.enum(FEATURE_KEYS);

const updatePlatformFeaturesSchema = z.object({
  features: z.record(featureKeyEnum, z.boolean()),
});

const updateHotelFeatureSchema = z.object({
  featureKey: featureKeyEnum,
  isEnabled: z.boolean(),
  isAdminOverride: z.boolean().default(false),
});

module.exports = {
  updatePlatformFeaturesSchema,
  updateHotelFeatureSchema,
};
