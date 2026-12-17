const { DataTypes, Model } = require('sequelize');
const { sequelize } = require('../../config/database');

class DiningTable extends Model {}

DiningTable.init(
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
    tableNumber: {
      type: DataTypes.STRING(30),
      allowNull: false,
      field: 'table_number',
    },
    capacity: {
      type: DataTypes.INTEGER,
      allowNull: false,
      defaultValue: 4,
    },
    defaultWaiterId: {
      type: DataTypes.UUID,
      allowNull: true,
      field: 'default_waiter_id',
      references: { model: 'waiters', key: 'id' },
      onDelete: 'SET NULL',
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
    tableName: 'tables',
    modelName: 'DiningTable',
    indexes: [
      { unique: true, fields: ['hotel_id', 'table_number'] },
      { fields: ['hotel_id'] },
    ],
  },
);

module.exports = { DiningTable };
