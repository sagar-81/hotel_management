const { DataTypes, Model } = require('sequelize');
const { sequelize } = require('../../config/database');

class HotelExpense extends Model {}

HotelExpense.init(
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
    category: {
      type: DataTypes.STRING(60),
      allowNull: false,
      defaultValue: 'Mandi / Vegetables',
    },
    title: {
      type: DataTypes.STRING(150),
      allowNull: false,
    },
    amount: {
      type: DataTypes.DECIMAL(10, 2),
      allowNull: false,
    },
    paymentMode: {
      type: DataTypes.ENUM('CASH', 'UPI'),
      allowNull: false,
      defaultValue: 'CASH',
      field: 'payment_mode',
    },
    expenseDate: {
      type: DataTypes.DATEONLY,
      allowNull: false,
      field: 'expense_date',
    },
    note: {
      type: DataTypes.STRING(300),
      allowNull: true,
    },
    recordedByUserId: {
      type: DataTypes.UUID,
      allowNull: true,
      field: 'recorded_by_user_id',
    },
  },
  {
    sequelize,
    modelName: 'HotelExpense',
    tableName: 'hotel_expenses',
    timestamps: true,
    underscored: true,
  },
);

module.exports = { HotelExpense };
