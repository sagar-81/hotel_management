const { DataTypes, Model } = require('sequelize');
const { sequelize } = require('../../config/database');

class Receipt extends Model {}

Receipt.init(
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
      allowNull: false,
      unique: true,
      field: 'order_id',
      references: { model: 'orders', key: 'id' },
      onDelete: 'CASCADE',
    },
    paymentTransactionId: {
      type: DataTypes.UUID,
      allowNull: false,
      field: 'payment_transaction_id',
      references: { model: 'payment_transactions', key: 'id' },
      onDelete: 'CASCADE',
    },
    receiptNumber: {
      type: DataTypes.STRING(40),
      allowNull: false,
      unique: true,
      field: 'receipt_number',
    },
    subtotalAmount: {
      type: DataTypes.DECIMAL(10, 2),
      allowNull: false,
      field: 'subtotal_amount',
    },
    taxAmount: {
      type: DataTypes.DECIMAL(10, 2),
      allowNull: false,
      field: 'tax_amount',
    },
    totalAmount: {
      type: DataTypes.DECIMAL(10, 2),
      allowNull: false,
      field: 'total_amount',
    },
    currency: {
      type: DataTypes.STRING(3),
      allowNull: false,
    },
    paymentMethod: {
      type: DataTypes.STRING(40),
      allowNull: false,
      field: 'payment_method',
    },
    issuedAt: {
      type: DataTypes.DATE,
      allowNull: false,
      field: 'issued_at',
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
    tableName: 'receipts',
    modelName: 'Receipt',
    indexes: [
      { unique: true, fields: ['receipt_number'] },
      { unique: true, fields: ['order_id'] },
      { fields: ['hotel_id'] },
    ],
  },
);

module.exports = { Receipt };
