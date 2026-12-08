const { DataTypes, Model } = require('sequelize');
const { sequelize } = require('../../config/database');
const {
  PaymentMethod,
  PaymentStatus,
  TransactionType,
} = require('../../core/constants/roles');

class PaymentTransaction extends Model {}

PaymentTransaction.init(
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
    subscriptionId: {
      type: DataTypes.UUID,
      allowNull: true,
      field: 'subscription_id',
      references: { model: 'subscriptions', key: 'id' },
      onDelete: 'SET NULL',
    },
    transactionType: {
      type: DataTypes.ENUM(...Object.values(TransactionType)),
      allowNull: false,
      defaultValue: TransactionType.ORDER_PAYMENT,
      field: 'transaction_type',
    },
    gateway: {
      type: DataTypes.STRING(40),
      allowNull: false,
    },
    paymentMethod: {
      type: DataTypes.ENUM(...Object.values(PaymentMethod)),
      allowNull: false,
      field: 'payment_method',
    },
    amount: {
      type: DataTypes.DECIMAL(10, 2),
      allowNull: false,
    },
    taxAmount: {
      type: DataTypes.DECIMAL(10, 2),
      allowNull: false,
      defaultValue: '0.00',
      field: 'tax_amount',
    },
    currency: {
      type: DataTypes.STRING(3),
      allowNull: false,
      defaultValue: 'INR',
    },
    status: {
      type: DataTypes.ENUM(...Object.values(PaymentStatus)),
      allowNull: false,
      defaultValue: PaymentStatus.INITIATED,
    },
    idempotencyKey: {
      type: DataTypes.STRING(100),
      allowNull: false,
      unique: true,
      field: 'idempotency_key',
    },
    gatewayOrderId: {
      type: DataTypes.STRING(120),
      allowNull: true,
      field: 'gateway_order_id',
    },
    gatewayPaymentId: {
      type: DataTypes.STRING(120),
      allowNull: true,
      field: 'gateway_payment_id',
    },
    gatewaySignatureVerified: {
      type: DataTypes.BOOLEAN,
      allowNull: false,
      defaultValue: false,
      field: 'gateway_signature_verified',
    },
    recordedBy: {
      type: DataTypes.UUID,
      allowNull: true,
      field: 'recorded_by',
      references: { model: 'users', key: 'id' },
      onDelete: 'SET NULL',
    },
    failureReason: {
      type: DataTypes.STRING(500),
      allowNull: true,
      field: 'failure_reason',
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
    tableName: 'payment_transactions',
    modelName: 'PaymentTransaction',
    indexes: [
      { unique: true, fields: ['idempotency_key'] },
      { fields: ['hotel_id'] },
      { fields: ['order_id'] },
      { fields: ['status'] },
      { fields: ['transaction_type'] },
      { fields: ['created_at'] },
    ],
  },
);

module.exports = { PaymentTransaction };
