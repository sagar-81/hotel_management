const { FEATURE_KEYS } = require('../../../core/constants/roles');
const { ForbiddenError, NotFoundError } = require('../../../core/errors/AppError');
const { Hotel } = require('../../../database/models');
const { auditLogsService } = require('../../audit-logs/services/audit-logs.service');
const { featureRepository } = require('../repositories/feature.repository');

function buildDefaultPlatformFeatures() {
  const defaults = {};
  for (const key of FEATURE_KEYS) {
    defaults[key] = true;
  }
  return defaults;
}

/**
 * Pure precedence resolver:
 * 1. Platform policy (if false, blocked unless isAdminOverride is true)
 * 2. Subscription plan (if false/missing, blocked unless isAdminOverride is true)
 * 3. Hotel override (if explicitly false, disabled; if true + isAdminOverride, enabled)
 */
function resolveFeatureState(platformEnabled, planEnabled, override) {
  if (override) {
    if (!override.isEnabled) {
      return {
        effectiveEnabled: false,
        source: 'HOTEL_OVERRIDE_DISABLED',
      };
    }
    if (override.isAdminOverride) {
      return {
        effectiveEnabled: true,
        source: 'SUPER_ADMIN_OVERRIDE',
      };
    }
  }

  if (!platformEnabled) {
    return { effectiveEnabled: false, source: 'PLATFORM_POLICY' };
  }

  if (!planEnabled) {
    return { effectiveEnabled: false, source: 'SUBSCRIPTION_PLAN' };
  }

  return { effectiveEnabled: true, source: 'SUBSCRIPTION_PLAN' };
}

class FeatureService {
  constructor(repo = featureRepository) {
    this.repo = repo;
  }

  async getPlatformFeatures() {
    const setting = await this.repo.getPlatformFeaturesSetting();
    return {
      ...buildDefaultPlatformFeatures(),
      ...(setting?.settingValue || {}),
    };
  }

  async updatePlatformFeatures(features, context = {}) {
    const current = await this.getPlatformFeatures();
    const merged = { ...current, ...features };
    await this.repo.upsertPlatformFeaturesSetting(merged);

    await auditLogsService.record({
      adminUserId: context.adminUserId,
      action: 'PLATFORM_FEATURES_UPDATED',
      targetType: 'PLATFORM_SETTINGS',
      targetId: 'platform_features',
      oldValue: current,
      newValue: merged,
      ipAddress: context.ipAddress,
      requestId: context.requestId,
    });

    return merged;
  }

  async getHotelFeatures(hotelId) {
    const hotel = await Hotel.findByPk(hotelId);
    if (!hotel || hotel.archivedAt) {
      throw new NotFoundError('Hotel not found');
    }

    const [platformFeatures, activeSubscription, overrides] = await Promise.all([
      this.getPlatformFeatures(),
      this.repo.findActiveSubscriptionWithPlan(hotelId),
      this.repo.findHotelOverrides(hotelId),
    ]);

    const planFeatures = activeSubscription?.plan?.features || {};
    const overrideMap = new Map(overrides.map((o) => [o.featureKey, o]));

    const matrix = {};
    for (const key of FEATURE_KEYS) {
      const platformEnabled = Boolean(platformFeatures[key]);
      const planEnabled = Boolean(planFeatures[key]);
      const override = overrideMap.get(key) || null;
      const resolved = resolveFeatureState(platformEnabled, planEnabled, override);

      matrix[key] = {
        platformEnabled,
        planEnabled,
        hotelOverride: override
          ? {
              isEnabled: override.isEnabled,
              isAdminOverride: override.isAdminOverride,
            }
          : null,
        effectiveEnabled: resolved.effectiveEnabled,
        source: resolved.source,
      };
    }

    return {
      hotelId,
      planCode: activeSubscription?.plan?.code ?? null,
      features: matrix,
    };
  }

  async setHotelFeatureOverride(hotelId, input, context = {}) {
    const hotel = await Hotel.findByPk(hotelId);
    if (!hotel || hotel.archivedAt) {
      throw new NotFoundError('Hotel not found');
    }

    const [platformFeatures, activeSubscription] = await Promise.all([
      this.getPlatformFeatures(),
      this.repo.findActiveSubscriptionWithPlan(hotelId),
    ]);

    const platformEnabled = Boolean(platformFeatures[input.featureKey]);
    const planEnabled = Boolean(activeSubscription?.plan?.features?.[input.featureKey]);

    if (
      input.isEnabled &&
      !input.isAdminOverride &&
      (!platformEnabled || !planEnabled)
    ) {
      throw new ForbiddenError(
        'Cannot enable a feature disabled by platform policy or excluded from the subscription plan without an explicit Super Admin override',
      );
    }

    const saved = await this.repo.upsertHotelOverride(
      hotelId,
      input.featureKey,
      input.isEnabled,
      input.isAdminOverride,
      context.adminUserId ?? null,
    );

    await auditLogsService.record({
      adminUserId: context.adminUserId,
      action: input.isEnabled ? 'FEATURE_ENABLED' : 'FEATURE_DISABLED',
      targetType: 'HOTEL_FEATURE',
      targetId: `${hotelId}:${input.featureKey}`,
      newValue: {
        featureKey: input.featureKey,
        isEnabled: input.isEnabled,
        isAdminOverride: input.isAdminOverride,
      },
      ipAddress: context.ipAddress,
      requestId: context.requestId,
    });

    return saved;
  }

  async isFeatureEnabledForHotel(hotelId, featureKey) {
    const result = await this.getHotelFeatures(hotelId);
    return Boolean(result.features[featureKey]?.effectiveEnabled);
  }
}

const featureService = new FeatureService();

module.exports = {
  FeatureService,
  featureService,
  resolveFeatureState,
};
