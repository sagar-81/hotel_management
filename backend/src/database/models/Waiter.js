const { DataTypes, Model } = require('sequelize');
const { sequelize } = require('../../config/database');

class Waiter extends Model {}

Waiter.init(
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
    userId: {
      type: DataTypes.UUID,
      allowNull: true,
      field: 'user_id',
      references: { model: 'users', key: 'id' },
      onDelete: 'SET NULL',
    },
    name: {
      type: DataTypes.STRING(120),
      allowNull: false,
    },
    phone: {
      type: DataTypes.STRING(20),
      allowNull: false,
    },
    photoUrl: {
      type: DataTypes.STRING(512),
      allowNull: true,
      field: 'photo_url',
    },
    isActive: {
      type: DataTypes.BOOLEAN,
      allowNull: false,
      defaultValue: true,
      field: 'is_active',
    },
    isOnline: {
      type: DataTypes.BOOLEAN,
      allowNull: false,
      defaultValue: true,
      field: 'is_online',
    },
    monthlySalary: {
      type: DataTypes.DECIMAL(10, 2),
      allowNull: false,
      defaultValue: 0,
      field: 'monthly_salary',
    },
  },
  {
    sequelize,
    modelName: 'Waiter',
    tableName: 'waiters',
    timestamps: true,
    underscored: true,
  },
);

module.exports = { Waiter };
