const { DataTypes, Model } = require('sequelize');
const { sequelize } = require('../../config/database');
const {
  BillingCycle,
  SubscriptionStatus,
  SubscriptionType,
} = require('../../core/constants/roles');

class Subscription extends Model {}

Subscription.init(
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
    planId: {
      type: DataTypes.UUID,
      allowNull: false,
      field: 'plan_id',
      references: {
        model: 'subscription_plans',
        key: 'id',
      },
      onDelete: 'RESTRICT',
    },
    subscriptionType: {
      type: DataTypes.ENUM(...Object.values(SubscriptionType)),
      allowNull: false,
      field: 'subscription_type',
    },
    billingCycle: {
      type: DataTypes.ENUM(...Object.values(BillingCycle)),
      allowNull: false,
      field: 'billing_cycle',
    },
    status: {
      type: DataTypes.ENUM(...Object.values(SubscriptionStatus)),
      allowNull: false,
      defaultValue: SubscriptionStatus.ACTIVE,
    },
    isPermanent: {
      type: DataTypes.BOOLEAN,
      allowNull: false,
      defaultValue: false,
      field: 'is_permanent',
    },
    startsAt: {
      type: DataTypes.DATE,
      allowNull: false,
      field: 'starts_at',
    },
    expiresAt: {
      type: DataTypes.DATE,
      allowNull: true,
      field: 'expires_at',
    },
    renewedAt: {
      type: DataTypes.DATE,
      allowNull: true,
      field: 'renewed_at',
    },
    cancelledAt: {
      type: DataTypes.DATE,
      allowNull: true,
      field: 'cancelled_at',
    },
    priceAmount: {
      type: DataTypes.DECIMAL(10, 2),
      allowNull: false,
      defaultValue: '0.00',
      field: 'price_amount',
    },
    notes: {
      type: DataTypes.TEXT,
      allowNull: true,
    },
    createdBy: {
      type: DataTypes.UUID,
      allowNull: true,
      field: 'created_by',
      references: {
        model: 'users',
        key: 'id',
      },
      onDelete: 'SET NULL',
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
    tableName: 'subscriptions',
    modelName: 'Subscription',
    indexes: [
      { fields: ['hotel_id'] },
      { fields: ['plan_id'] },
      { fields: ['status'] },
      { fields: ['subscription_type'] },
      { fields: ['expires_at'] },
    ],
  },
);

module.exports = { Subscription };
