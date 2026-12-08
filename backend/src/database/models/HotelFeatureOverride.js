const { DataTypes, Model } = require('sequelize');
const { sequelize } = require('../../config/database');

class HotelFeatureOverride extends Model {}

HotelFeatureOverride.init(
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
    featureKey: {
      type: DataTypes.STRING(80),
      allowNull: false,
      field: 'feature_key',
    },
    isEnabled: {
      type: DataTypes.BOOLEAN,
      allowNull: false,
      field: 'is_enabled',
    },
    isAdminOverride: {
      type: DataTypes.BOOLEAN,
      allowNull: false,
      defaultValue: false,
      field: 'is_admin_override',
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
    tableName: 'hotel_feature_overrides',
    modelName: 'HotelFeatureOverride',
    indexes: [
      { unique: true, fields: ['hotel_id', 'feature_key'] },
      { fields: ['hotel_id'] },
    ],
  },
);

module.exports = { HotelFeatureOverride };
