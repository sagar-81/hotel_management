const { DataTypes, Model } = require('sequelize');
const { sequelize } = require('../../config/database');
const { PlanType } = require('../../core/constants/roles');

class SubscriptionPlan extends Model {}

SubscriptionPlan.init(
  {
    id: {
      type: DataTypes.UUID,
      defaultValue: DataTypes.UUIDV4,
      primaryKey: true,
    },
    name: {
      type: DataTypes.STRING(100),
      allowNull: false,
    },
    code: {
      type: DataTypes.STRING(50),
      allowNull: false,
      unique: true,
    },
    description: {
      type: DataTypes.TEXT,
      allowNull: true,
    },
    planType: {
      type: DataTypes.ENUM(...Object.values(PlanType)),
      allowNull: false,
      field: 'plan_type',
    },
    monthlyPrice: {
      type: DataTypes.DECIMAL(10, 2),
      allowNull: false,
      defaultValue: '0.00',
      field: 'monthly_price',
    },
    yearlyPrice: {
      type: DataTypes.DECIMAL(10, 2),
      allowNull: false,
      defaultValue: '0.00',
      field: 'yearly_price',
    },
    trialDays: {
      type: DataTypes.INTEGER,
      allowNull: false,
      defaultValue: 0,
      field: 'trial_days',
    },
    durationDays: {
      type: DataTypes.INTEGER,
      allowNull: true,
      field: 'duration_days',
    },
    maxHotels: {
      type: DataTypes.INTEGER,
      allowNull: false,
      defaultValue: 1,
      field: 'max_hotels',
    },
    maxMenuItems: {
      type: DataTypes.INTEGER,
      allowNull: false,
      defaultValue: 25,
      field: 'max_menu_items',
    },
    maxStaffAccounts: {
      type: DataTypes.INTEGER,
      allowNull: false,
      defaultValue: 2,
      field: 'max_staff_accounts',
    },
    maxTables: {
      type: DataTypes.INTEGER,
      allowNull: false,
      defaultValue: 5,
      field: 'max_tables',
    },
    features: {
      type: DataTypes.JSON,
      allowNull: false,
      defaultValue: {},
    },
    isActive: {
      type: DataTypes.BOOLEAN,
      allowNull: false,
      defaultValue: true,
      field: 'is_active',
    },
    archivedAt: {
      type: DataTypes.DATE,
      allowNull: true,
      field: 'archived_at',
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
    tableName: 'subscription_plans',
    modelName: 'SubscriptionPlan',
    indexes: [
      { unique: true, fields: ['code'] },
      { fields: ['plan_type'] },
      { fields: ['is_active'] },
    ],
  },
);

module.exports = { SubscriptionPlan };
