const { DataTypes, Model } = require('sequelize');
const { sequelize } = require('../../config/database');

class KhataEntry extends Model {}

KhataEntry.init(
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
    orderId: {
      type: DataTypes.UUID,
      allowNull: true,
      field: 'order_id',
      references: { model: 'orders', key: 'id' },
      onDelete: 'SET NULL',
    },
    customerName: {
      type: DataTypes.STRING(120),
      allowNull: false,
      field: 'customer_name',
    },
    customerPhone: {
      type: DataTypes.STRING(20),
      allowNull: false,
      field: 'customer_phone',
    },
    orderNumber: {
      type: DataTypes.STRING(40),
      allowNull: true,
      field: 'order_number',
    },
    entryType: {
      type: DataTypes.ENUM('DEBIT', 'CREDIT'),
      allowNull: false,
      field: 'entry_type',
    },
    amount: {
      type: DataTypes.DECIMAL(10, 2),
      allowNull: false,
    },
    paymentMethod: {
      type: DataTypes.STRING(30),
      allowNull: true,
      field: 'payment_method',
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
    tableName: 'khata_entries',
    modelName: 'KhataEntry',
    indexes: [
      { fields: ['hotel_id', 'customer_phone'] },
      { fields: ['hotel_id', 'created_at'] },
    ],
  },
);

module.exports = { KhataEntry };
