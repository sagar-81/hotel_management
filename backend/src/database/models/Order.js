const { DataTypes, Model } = require('sequelize');
const { sequelize } = require('../../config/database');
const { OrderStatus } = require('../../core/constants/roles');

class Order extends Model {}

Order.init(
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
      allowNull: true,
      field: 'table_id',
      references: { model: 'tables', key: 'id' },
      onDelete: 'SET NULL',
    },
    waiterId: {
      type: DataTypes.UUID,
      allowNull: true,
      field: 'waiter_id',
      references: { model: 'waiters', key: 'id' },
      onDelete: 'SET NULL',
    },
    customerId: {
      type: DataTypes.UUID,
      allowNull: true,
      field: 'customer_id',
      references: { model: 'users', key: 'id' },
      onDelete: 'SET NULL',
    },
    customerName: {
      type: DataTypes.STRING(120),
      allowNull: true,
      field: 'customer_name',
    },
    customerPhone: {
      type: DataTypes.STRING(30),
      allowNull: true,
      field: 'customer_phone',
    },
    orderNumber: {
      type: DataTypes.STRING(32),
      allowNull: false,
      field: 'order_number',
    },
    status: {
      type: DataTypes.ENUM(...Object.values(OrderStatus)),
      allowNull: false,
      defaultValue: OrderStatus.PENDING,
    },
    subtotalAmount: {
      type: DataTypes.DECIMAL(10, 2),
      allowNull: false,
      defaultValue: '0.00',
      field: 'subtotal_amount',
    },
    couponCode: {
      type: DataTypes.STRING(32),
      allowNull: true,
      field: 'coupon_code',
    },
    discountAmount: {
      type: DataTypes.DECIMAL(10, 2),
      allowNull: false,
      defaultValue: '0.00',
      field: 'discount_amount',
    },
    taxAmount: {
      type: DataTypes.DECIMAL(10, 2),
      allowNull: false,
      defaultValue: '0.00',
      field: 'tax_amount',
    },
    platformFeeAmount: {
      type: DataTypes.DECIMAL(10, 2),
      allowNull: false,
      defaultValue: '0.00',
      field: 'platform_fee_amount',
    },
    tipAmount: {
      type: DataTypes.DECIMAL(10, 2),
      allowNull: false,
      defaultValue: '0.00',
      field: 'tip_amount',
    },
    totalAmount: {
      type: DataTypes.DECIMAL(10, 2),
      allowNull: false,
      defaultValue: '0.00',
      field: 'total_amount',
    },
    notes: {
      type: DataTypes.TEXT,
      allowNull: true,
    },
    isTakeaway: {
      type: DataTypes.BOOLEAN,
      allowNull: false,
      defaultValue: false,
      field: 'is_takeaway',
    },
    isCredit: {
      type: DataTypes.BOOLEAN,
      allowNull: false,
      defaultValue: false,
      field: 'is_credit',
    },
    paymentMethod: {
      type: DataTypes.STRING(30),
      allowNull: true,
      field: 'payment_method',
    },
    paymentSplit: {
      type: DataTypes.JSON,
      allowNull: true,
      field: 'payment_split',
    },
    rejectionReason: {
      type: DataTypes.STRING(500),
      allowNull: true,
      field: 'rejection_reason',
    },
    estimatedPrepMinutes: {
      type: DataTypes.INTEGER,
      allowNull: false,
      defaultValue: 10,
      field: 'estimated_prep_minutes',
    },
    extraPrepMinutes: {
      type: DataTypes.INTEGER,
      allowNull: false,
      defaultValue: 0,
      field: 'extra_prep_minutes',
    },
    estimatedReadyAt: {
      type: DataTypes.DATE,
      allowNull: true,
      field: 'estimated_ready_at',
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
    tableName: 'orders',
    modelName: 'Order',
    indexes: [
      { unique: true, fields: ['hotel_id', 'order_number'] },
      { fields: ['hotel_id'] },
      { fields: ['hotel_id', 'status'] },
      { fields: ['customer_id'] },
      { fields: ['customer_phone'] },
      { fields: ['created_at'] },
    ],
  },
);

module.exports = { Order };
