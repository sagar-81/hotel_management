const crypto = require('crypto');
const {
  GatewayConfigStatus,
  PaymentProvider,
} = require('../../src/core/constants/roles');
const {
  decryptSecret,
  encryptSecret,
  maskSecret,
} = require('../../src/core/utils/encryption');
const { Hotel } = require('../../src/database/models');
const {
  auditLogsService,
  sanitizeAuditValue,
} = require('../../src/modules/audit-logs/services/audit-logs.service');
const {
  resolveFeatureState,
} = require('../../src/modules/feature-management/services/feature.service');
const {
  razorpayProvider,
} = require('../../src/modules/payment-gateways/providers/razorpay.provider');
const {
  PaymentGatewayService,
} = require('../../src/modules/payment-gateways/services/payment-gateway.service');

describe('Encryption, Audit Sanitization, Feature Precedence & Razorpay', () => {
  it('encrypts, decrypts, and masks secrets with AES-256-GCM', () => {
    const secret = 'rzp_test_secret_987654321';
    const encrypted = encryptSecret(secret);

    expect(encrypted).not.toBe(secret);
    expect(encrypted.split(':')).toHaveLength(3);
    expect(decryptSecret(encrypted)).toBe(secret);
    expect(maskSecret(secret)).toBe('****4321');
  });

  it('verifies Razorpay payment and webhook signatures securely', () => {
    const keySecret = 'test_key_secret_123';
    const orderId = 'order_ABC123';
    const paymentId = 'pay_XYZ789';
    const validSig = crypto
      .createHmac('sha256', keySecret)
      .update(`${orderId}|${paymentId}`)
      .digest('hex');

    expect(
      razorpayProvider.verifyPaymentSignature({
        orderId,
        paymentId,
        signature: validSig,
        keySecret,
      }),
    ).toBe(true);

    expect(
      razorpayProvider.verifyPaymentSignature({
        orderId,
        paymentId,
        signature: 'tampered_signature',
        keySecret,
      }),
    ).toBe(false);

    const rawBody = JSON.stringify({ event: 'payment.captured' });
    const webhookSecret = 'whsec_test_123';
    const validWebhookSig = crypto
      .createHmac('sha256', webhookSecret)
      .update(rawBody)
      .digest('hex');

    expect(
      razorpayProvider.verifyWebhookSignature({
        rawBody,
        signature: validWebhookSig,
        webhookSecret,
      }),
    ).toBe(true);
  });

  it('redacts sensitive fields in audit log payloads', () => {
    const sanitized = sanitizeAuditValue({
      hotelName: 'Grand Hotel',
      password: 'plainPassword123',
      keySecret: 'rzp_secret_abc',
      nested: {
        webhookSecret: 'whsec_123',
        refreshToken: 'tok_123',
        currency: 'INR',
      },
    });

    expect(sanitized.hotelName).toBe('Grand Hotel');
    expect(sanitized.password).toBe('[REDACTED]');
    expect(sanitized.keySecret).toBe('[REDACTED]');
    expect(sanitized.nested.webhookSecret).toBe('[REDACTED]');
    expect(sanitized.nested.refreshToken).toBe('[REDACTED]');
    expect(sanitized.nested.currency).toBe('INR');
  });

  it('enforces Platform -> Plan -> Hotel Override feature precedence', () => {
    // Platform disabled blocks plan-enabled feature
    expect(resolveFeatureState(false, true, null)).toEqual({
      effectiveEnabled: false,
      source: 'PLATFORM_POLICY',
    });

    // Plan disabled blocks non-override hotel enable
    expect(
      resolveFeatureState(true, false, { isEnabled: true, isAdminOverride: false }),
    ).toEqual({
      effectiveEnabled: false,
      source: 'SUBSCRIPTION_PLAN',
    });

    // Explicit Super Admin override enables even if excluded from plan
    expect(
      resolveFeatureState(true, false, { isEnabled: true, isAdminOverride: true }),
    ).toEqual({
      effectiveEnabled: true,
      source: 'SUPER_ADMIN_OVERRIDE',
    });

    // Hotel override can disable an otherwise enabled feature
    expect(
      resolveFeatureState(true, true, { isEnabled: false, isAdminOverride: false }),
    ).toEqual({
      effectiveEnabled: false,
      source: 'HOTEL_OVERRIDE_DISABLED',
    });
  });

  it('encrypts Razorpay credentials at rest and masks secrets in DTO', async () => {
    vi.spyOn(Hotel, 'findByPk').mockResolvedValue({
      id: 'hotel-1',
      archivedAt: null,
    });
    const auditSpy = vi
      .spyOn(auditLogsService, 'record')
      .mockResolvedValue({});

    let persistedPayload = null;
    const mockRepo = {
      findByHotelAndProvider: vi.fn().mockResolvedValue(null),
      create: vi.fn().mockImplementation(async (data) => {
        persistedPayload = data;
        return {
          id: 'cfg-1',
          ...data,
          updatedAt: new Date(),
        };
      }),
    };

    const service = new PaymentGatewayService(mockRepo);
    const dto = await service.upsertHotelGatewayConfig(
      'hotel-1',
      {
        provider: PaymentProvider.RAZORPAY,
        keyId: 'rzp_test_123456',
        keySecret: 'super_secret_key_9999',
        webhookSecret: 'webhook_secret_8888',
        isEnabled: true,
        isTestMode: true,
        allowedMethods: ['UPI', 'CARD'],
        currency: 'INR',
      },
      { adminUserId: 'admin-1' },
    );

    expect(persistedPayload.keySecretEncrypted).not.toContain('super_secret_key_9999');
    expect(persistedPayload.webhookSecretEncrypted).not.toContain('webhook_secret_8888');
    expect(dto.configStatus).toBe(GatewayConfigStatus.CONFIGURED);
    expect(dto.hasKeySecret).toBe(true);
    expect(dto.keySecretMasked).toBe('****9999');
    expect(dto.webhookSecretMasked).toBe('****8888');
    expect(dto.keySecret).toBeUndefined();
    expect(dto.webhookSecret).toBeUndefined();
    expect(auditSpy).toHaveBeenCalledTimes(1);
  });
});
