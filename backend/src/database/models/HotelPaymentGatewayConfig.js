const { DataTypes, Model } = require('sequelize');
const { sequelize } = require('../../config/database');
const {
  GatewayConfigStatus,
  PaymentProvider,
} = require('../../core/constants/roles');

class HotelPaymentGatewayConfig extends Model {}

HotelPaymentGatewayConfig.init(
  {
    id: {
      type: DataTypes.UUID,
      defaultValue: DataTypes.UUIDV4,
      primaryKey: true,
    },
    hotelId: {
      type: DataTypes.UUID,
      allowNull: false,
      field: 'hotel_id',
      references: {
        model: 'hotels',
        key: 'id',
      },
      onDelete: 'CASCADE',
    },
    provider: {
      type: DataTypes.ENUM(...Object.values(PaymentProvider)),
      allowNull: false,
      defaultValue: PaymentProvider.RAZORPAY,
    },
    keyId: {
      type: DataTypes.STRING(255),
      allowNull: true,
      field: 'key_id',
    },
    keySecretEncrypted: {
      type: DataTypes.TEXT,
      allowNull: true,
      field: 'key_secret_encrypted',
    },
    webhookSecretEncrypted: {
      type: DataTypes.TEXT,
      allowNull: true,
      field: 'webhook_secret_encrypted',
    },
    isEnabled: {
      type: DataTypes.BOOLEAN,
      allowNull: false,
      defaultValue: false,
      field: 'is_enabled',
    },
    isTestMode: {
      type: DataTypes.BOOLEAN,
      allowNull: false,
      defaultValue: true,
      field: 'is_test_mode',
    },
    allowedMethods: {
      type: DataTypes.JSON,
      allowNull: false,
      defaultValue: ['UPI', 'CARD', 'NETBANKING', 'WALLET'],
      field: 'allowed_methods',
    },
    currency: {
      type: DataTypes.STRING(3),
      allowNull: false,
      defaultValue: 'INR',
    },
    configStatus: {
      type: DataTypes.ENUM(...Object.values(GatewayConfigStatus)),
      allowNull: false,
      defaultValue: GatewayConfigStatus.UNCONFIGURED,
      field: 'config_status',
    },
    updatedBy: {
      type: DataTypes.UUID,
      allowNull: true,
      field: 'updated_by',
    },
    createdAt: {
      type: DataTypes.DATE,
      allowNull: false,
      field: 'created_at',
    },
    updatedAt: {
      type: DataTypes.DATE,
      allowNull: false,
      field: 'updated_at',
    },
  },
  {
    sequelize,
    tableName: 'hotel_payment_gateway_configs',
    modelName: 'HotelPaymentGatewayConfig',
    indexes: [
      { unique: true, fields: ['hotel_id', 'provider'] },
      { fields: ['hotel_id'] },
      { fields: ['config_status'] },
    ],
  },
);

module.exports = { HotelPaymentGatewayConfig };
