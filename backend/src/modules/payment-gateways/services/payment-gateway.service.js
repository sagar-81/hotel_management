const {
  GatewayConfigStatus,
  PaymentProvider,
} = require('../../../core/constants/roles');
const { NotFoundError } = require('../../../core/errors/AppError');
const { encryptSecret } = require('../../../core/utils/encryption');
const { Hotel } = require('../../../database/models');
const { auditLogsService } = require('../../audit-logs/services/audit-logs.service');
const { toSafeGatewayConfigDto } = require('../dto/payment-gateway.dto');
const {
  paymentGatewayRepository,
} = require('../repositories/payment-gateway.repository');

class PaymentGatewayService {
  constructor(repo = paymentGatewayRepository) {
    this.repo = repo;
  }

  async getHotelGatewayConfigs(hotelId) {
    const hotel = await Hotel.findByPk(hotelId);
    if (!hotel || hotel.archivedAt) {
      throw new NotFoundError('Hotel not found');
    }

    const configs = await this.repo.findAllByHotel(hotelId);
    return configs.map(toSafeGatewayConfigDto);
  }

  async upsertHotelGatewayConfig(hotelId, input, context = {}) {
    const hotel = await Hotel.findByPk(hotelId);
    if (!hotel || hotel.archivedAt) {
      throw new NotFoundError('Hotel not found');
    }

    const provider = input.provider || PaymentProvider.RAZORPAY;
    const existing = await this.repo.findByHotelAndProvider(hotelId, provider);

    const nextKeyId = input.keyId ?? existing?.keyId ?? null;
    const nextKeySecretEncrypted = input.keySecret
      ? encryptSecret(input.keySecret)
      : existing?.keySecretEncrypted ?? null;
    const nextWebhookSecretEncrypted = input.webhookSecret
      ? encryptSecret(input.webhookSecret)
      : existing?.webhookSecretEncrypted ?? null;

    let configStatus = GatewayConfigStatus.UNCONFIGURED;
    if (nextKeyId && nextKeySecretEncrypted) {
      configStatus = input.isEnabled
        ? GatewayConfigStatus.CONFIGURED
        : GatewayConfigStatus.DISABLED;
    }

    const payload = {
      hotelId,
      provider,
      keyId: nextKeyId,
      keySecretEncrypted: nextKeySecretEncrypted,
      webhookSecretEncrypted: nextWebhookSecretEncrypted,
      isEnabled: input.isEnabled,
      isTestMode: input.isTestMode,
      allowedMethods: input.allowedMethods,
      currency: input.currency,
      configStatus,
      updatedBy: context.adminUserId ?? null,
    };

    const saved = existing
      ? await this.repo.update(existing, payload)
      : await this.repo.create(payload);

    // Record audit log without ever storing plaintext or encrypted secrets
    await auditLogsService.record({
      adminUserId: context.adminUserId,
      action: 'PAYMENT_GATEWAY_CONFIG_UPDATED',
      targetType: 'HOTEL_PAYMENT_GATEWAY',
      targetId: `${hotelId}:${provider}`,
      newValue: {
        provider,
        keyId: nextKeyId,
        isEnabled: input.isEnabled,
        isTestMode: input.isTestMode,
        currency: input.currency,
        configStatus,
        secretUpdated: Boolean(input.keySecret),
        webhookSecretUpdated: Boolean(input.webhookSecret),
      },
      ipAddress: context.ipAddress,
      requestId: context.requestId,
    });

    return toSafeGatewayConfigDto(saved);
  }
}

const paymentGatewayService = new PaymentGatewayService();

module.exports = {
  PaymentGatewayService,
  paymentGatewayService,
};
