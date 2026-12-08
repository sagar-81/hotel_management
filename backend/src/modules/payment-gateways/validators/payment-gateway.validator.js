const { z } = require('zod');
const { PaymentProvider } = require('../../../core/constants/roles');

const upsertGatewayConfigSchema = z.object({
  provider: z.nativeEnum(PaymentProvider).default(PaymentProvider.RAZORPAY),
  keyId: z.string().trim().min(4).max(255).optional(),
  keySecret: z.string().trim().min(4).max(512).optional(),
  webhookSecret: z.string().trim().min(4).max(512).optional(),
  isEnabled: z.boolean().default(false),
  isTestMode: z.boolean().default(true),
  allowedMethods: z
    .array(z.enum(['UPI', 'CARD', 'NETBANKING', 'WALLET', 'EMI']))
    .min(1)
    .default(['UPI', 'CARD', 'NETBANKING', 'WALLET']),
  currency: z.string().trim().length(3).toUpperCase().default('INR'),
});

module.exports = { upsertGatewayConfigSchema };
