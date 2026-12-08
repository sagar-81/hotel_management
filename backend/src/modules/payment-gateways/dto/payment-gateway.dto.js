const { decryptSecret, maskSecret } = require('../../../core/utils/encryption');

function safeMaskEncrypted(encryptedValue) {
  if (!encryptedValue) {
    return null;
  }
  try {
    const plain = decryptSecret(encryptedValue);
    return maskSecret(plain);
  } catch {
    return '****';
  }
}

/**
 * Maps gateway config to a safe admin-facing DTO.
 * Never exposes plaintext keySecret or webhookSecret.
 */
function toSafeGatewayConfigDto(config) {
  return {
    id: config.id,
    hotelId: config.hotelId,
    provider: config.provider,
    keyId: config.keyId ?? null,
    hasKeySecret: Boolean(config.keySecretEncrypted),
    keySecretMasked: safeMaskEncrypted(config.keySecretEncrypted),
    hasWebhookSecret: Boolean(config.webhookSecretEncrypted),
    webhookSecretMasked: safeMaskEncrypted(config.webhookSecretEncrypted),
    isEnabled: config.isEnabled,
    isTestMode: config.isTestMode,
    allowedMethods: config.allowedMethods || [],
    currency: config.currency,
    configStatus: config.configStatus,
    updatedAt: config.updatedAt,
  };
}

module.exports = { toSafeGatewayConfigDto };
