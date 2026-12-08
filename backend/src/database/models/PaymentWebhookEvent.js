const { DataTypes, Model } = require('sequelize');
const { sequelize } = require('../../config/database');

class PaymentWebhookEvent extends Model {}

PaymentWebhookEvent.init(
  {
    id: {
      type: DataTypes.UUID,
      defaultValue: DataTypes.UUIDV4,
      primaryKey: true,
    },
    hotelId: {
      type: DataTypes.UUID,
      allowNull: true,
      field: 'hotel_id',
      references: { model: 'hotels', key: 'id' },
      onDelete: 'SET NULL',
    },
    provider: {
      type: DataTypes.STRING(40),
      allowNull: false,
    },
    eventId: {
      type: DataTypes.STRING(120),
      allowNull: false,
      unique: true,
      field: 'event_id',
    },
    eventType: {
      type: DataTypes.STRING(100),
      allowNull: false,
      field: 'event_type',
    },
    signatureVerified: {
      type: DataTypes.BOOLEAN,
      allowNull: false,
      defaultValue: false,
      field: 'signature_verified',
    },
    payload: {
      type: DataTypes.JSON,
      allowNull: false,
    },
    processedAt: {
      type: DataTypes.DATE,
      allowNull: true,
      field: 'processed_at',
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
    tableName: 'payment_webhook_events',
    modelName: 'PaymentWebhookEvent',
    indexes: [
      { unique: true, fields: ['event_id'] },
      { fields: ['hotel_id'] },
    ],
  },
);

module.exports = { PaymentWebhookEvent };
