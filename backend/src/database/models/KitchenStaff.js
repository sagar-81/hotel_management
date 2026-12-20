const { DataTypes, Model } = require('sequelize');
const { sequelize } = require('../../config/database');

class KitchenStaff extends Model {}

KitchenStaff.init(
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
    roleLabel: {
      type: DataTypes.STRING(60),
      allowNull: false,
      defaultValue: 'Kitchen Staff',
      field: 'role_label',
    },
    isActive: {
      type: DataTypes.BOOLEAN,
      allowNull: false,
      defaultValue: true,
      field: 'is_active',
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
    modelName: 'KitchenStaff',
    tableName: 'kitchen_staff',
    timestamps: true,
    underscored: true,
  },
);

module.exports = { KitchenStaff };
