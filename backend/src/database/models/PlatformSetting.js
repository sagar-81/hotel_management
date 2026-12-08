const { DataTypes, Model } = require('sequelize');
const { sequelize } = require('../../config/database');

class PlatformSetting extends Model {}

PlatformSetting.init(
  {
    id: {
      type: DataTypes.UUID,
      defaultValue: DataTypes.UUIDV4,
      primaryKey: true,
    },
    settingKey: {
      type: DataTypes.STRING(100),
      allowNull: false,
      unique: true,
      field: 'setting_key',
    },
    settingValue: {
      type: DataTypes.JSON,
      allowNull: false,
      defaultValue: {},
      field: 'setting_value',
    },
    description: {
      type: DataTypes.STRING(255),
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
    tableName: 'platform_settings',
    modelName: 'PlatformSetting',
    indexes: [{ unique: true, fields: ['setting_key'] }],
  },
);

module.exports = { PlatformSetting };
