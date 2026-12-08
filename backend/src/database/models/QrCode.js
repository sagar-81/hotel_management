const { DataTypes, Model } = require('sequelize');
const { sequelize } = require('../../config/database');

class QrCode extends Model {}

QrCode.init(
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
      references: { model: 'hotels', key: 'id' },
      onDelete: 'CASCADE',
    },
    tableId: {
      type: DataTypes.UUID,
      allowNull: false,
      field: 'table_id',
      references: { model: 'tables', key: 'id' },
      onDelete: 'CASCADE',
    },
    publicToken: {
      type: DataTypes.STRING(64),
      allowNull: false,
      unique: true,
      field: 'public_token',
    },
    isActive: {
      type: DataTypes.BOOLEAN,
      allowNull: false,
      defaultValue: true,
      field: 'is_active',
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
    tableName: 'qr_codes',
    modelName: 'QrCode',
    indexes: [
      { unique: true, fields: ['public_token'] },
      { fields: ['hotel_id'] },
      { fields: ['table_id'] },
    ],
  },
);

module.exports = { QrCode };
