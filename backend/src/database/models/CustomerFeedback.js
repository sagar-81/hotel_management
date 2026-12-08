const { DataTypes, Model } = require('sequelize');
const { sequelize } = require('../../config/database');
const { FeedbackCategory } = require('../../core/constants/roles');

class CustomerFeedback extends Model {}

CustomerFeedback.init(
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
    customerId: {
      type: DataTypes.UUID,
      allowNull: true,
      field: 'customer_id',
      references: { model: 'users', key: 'id' },
      onDelete: 'SET NULL',
    },
    orderId: {
      type: DataTypes.UUID,
      allowNull: true,
      field: 'order_id',
      references: { model: 'orders', key: 'id' },
      onDelete: 'SET NULL',
    },
    category: {
      type: DataTypes.ENUM(...Object.values(FeedbackCategory)),
      allowNull: false,
      defaultValue: FeedbackCategory.OTHER,
    },
    rating: {
      type: DataTypes.INTEGER,
      allowNull: true,
      validate: { min: 1, max: 5 },
    },
    message: {
      type: DataTypes.TEXT,
      allowNull: false,
    },
    vendorReply: {
      type: DataTypes.TEXT,
      allowNull: true,
      field: 'vendor_reply',
    },
    repliedAt: {
      type: DataTypes.DATE,
      allowNull: true,
      field: 'replied_at',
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
    tableName: 'customer_feedback',
    modelName: 'CustomerFeedback',
    indexes: [{ fields: ['hotel_id'] }, { fields: ['customer_id'] }],
  },
);

module.exports = { CustomerFeedback };
