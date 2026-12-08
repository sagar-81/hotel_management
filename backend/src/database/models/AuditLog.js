const { DataTypes, Model } = require('sequelize');
const { sequelize } = require('../../config/database');

class AuditLog extends Model {}

AuditLog.init(
  {
    id: {
      type: DataTypes.UUID,
      defaultValue: DataTypes.UUIDV4,
      primaryKey: true,
    },
    adminUserId: {
      type: DataTypes.UUID,
      allowNull: true,
      field: 'admin_user_id',
      references: {
        model: 'users',
        key: 'id',
      },
      onDelete: 'SET NULL',
    },
    action: {
      type: DataTypes.STRING(100),
      allowNull: false,
    },
    targetType: {
      type: DataTypes.STRING(60),
      allowNull: false,
      field: 'target_type',
    },
    targetId: {
      type: DataTypes.STRING(64),
      allowNull: true,
      field: 'target_id',
    },
    oldValue: {
      type: DataTypes.JSON,
      allowNull: true,
      field: 'old_value',
    },
    newValue: {
      type: DataTypes.JSON,
      allowNull: true,
      field: 'new_value',
    },
    ipAddress: {
      type: DataTypes.STRING(64),
      allowNull: true,
      field: 'ip_address',
    },
    requestId: {
      type: DataTypes.STRING(64),
      allowNull: true,
      field: 'request_id',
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
    tableName: 'audit_logs',
    modelName: 'AuditLog',
    indexes: [
      { fields: ['admin_user_id'] },
      { fields: ['action'] },
      { fields: ['target_type', 'target_id'] },
      { fields: ['created_at'] },
    ],
  },
);

module.exports = { AuditLog };
