const { DataTypes, Model } = require('sequelize');
const { sequelize } = require('../../config/database');
const { SubscriptionHistoryAction } = require('../../core/constants/roles');

class SubscriptionHistory extends Model {}

SubscriptionHistory.init(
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
    subscriptionId: {
      type: DataTypes.UUID,
      allowNull: false,
      field: 'subscription_id',
      references: {
        model: 'subscriptions',
        key: 'id',
      },
      onDelete: 'CASCADE',
    },
    fromPlanId: {
      type: DataTypes.UUID,
      allowNull: true,
      field: 'from_plan_id',
      references: {
        model: 'subscription_plans',
        key: 'id',
      },
      onDelete: 'SET NULL',
    },
    toPlanId: {
      type: DataTypes.UUID,
      allowNull: true,
      field: 'to_plan_id',
      references: {
        model: 'subscription_plans',
        key: 'id',
      },
      onDelete: 'SET NULL',
    },
    action: {
      type: DataTypes.ENUM(...Object.values(SubscriptionHistoryAction)),
      allowNull: false,
    },
    previousExpiresAt: {
      type: DataTypes.DATE,
      allowNull: true,
      field: 'previous_expires_at',
    },
    newExpiresAt: {
      type: DataTypes.DATE,
      allowNull: true,
      field: 'new_expires_at',
    },
    performedBy: {
      type: DataTypes.UUID,
      allowNull: true,
      field: 'performed_by',
      references: {
        model: 'users',
        key: 'id',
      },
      onDelete: 'SET NULL',
    },
    reason: {
      type: DataTypes.TEXT,
      allowNull: true,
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
    tableName: 'subscription_history',
    modelName: 'SubscriptionHistory',
    indexes: [
      { fields: ['hotel_id'] },
      { fields: ['subscription_id'] },
      { fields: ['action'] },
    ],
  },
);

module.exports = { SubscriptionHistory };
