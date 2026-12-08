const {
  HotelFeatureOverride,
  PlatformSetting,
  Subscription,
  SubscriptionPlan,
} = require('../../../database/models');
const { SubscriptionStatus } = require('../../../core/constants/roles');

const PLATFORM_FEATURES_KEY = 'platform_features';

class FeatureRepository {
  async getPlatformFeaturesSetting() {
    return PlatformSetting.findOne({
      where: { settingKey: PLATFORM_FEATURES_KEY },
    });
  }

  async upsertPlatformFeaturesSetting(features) {
    const existing = await this.getPlatformFeaturesSetting();
    if (existing) {
      return existing.update({ settingValue: features });
    }
    return PlatformSetting.create({
      settingKey: PLATFORM_FEATURES_KEY,
      settingValue: features,
      description: 'Global platform-level feature flags',
    });
  }

  async findHotelOverrides(hotelId) {
    return HotelFeatureOverride.findAll({ where: { hotelId } });
  }

  async upsertHotelOverride(hotelId, featureKey, isEnabled, isAdminOverride, updatedBy) {
    const existing = await HotelFeatureOverride.findOne({
      where: { hotelId, featureKey },
    });
    if (existing) {
      return existing.update({ isEnabled, isAdminOverride, updatedBy });
    }
    return HotelFeatureOverride.create({
      hotelId,
      featureKey,
      isEnabled,
      isAdminOverride,
      updatedBy,
    });
  }

  async findActiveSubscriptionWithPlan(hotelId) {
    return Subscription.findOne({
      where: { hotelId, status: SubscriptionStatus.ACTIVE },
      include: [{ model: SubscriptionPlan, as: 'plan' }],
      order: [['createdAt', 'DESC']],
    });
  }
}

const featureRepository = new FeatureRepository();

module.exports = {
  FeatureRepository,
  featureRepository,
  PLATFORM_FEATURES_KEY,
};
