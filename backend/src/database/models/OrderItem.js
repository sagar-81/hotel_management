const { DataTypes, Model } = require('sequelize');
const { sequelize } = require('../../config/database');
const { MealCourse } = require('../../core/constants/roles');

class OrderItem extends Model {}

OrderItem.init(
  {
    id: {
      type: DataTypes.UUID,
      defaultValue: DataTypes.UUIDV4,
      primaryKey: true,
    },
    orderId: {
      type: DataTypes.UUID,
      allowNull: false,
      field: 'order_id',
      references: { model: 'orders', key: 'id' },
      onDelete: 'CASCADE',
    },
    hotelId: {
      type: DataTypes.UUID,
      allowNull: false,
      field: 'hotel_id',
      references: { model: 'hotels', key: 'id' },
      onDelete: 'CASCADE',
    },
    productId: {
      type: DataTypes.UUID,
      allowNull: true,
      field: 'product_id',
      references: { model: 'products', key: 'id' },
      onDelete: 'SET NULL',
    },
    productName: {
      type: DataTypes.STRING(150),
      allowNull: false,
      field: 'product_name',
    },
    productNameLocal: {
      type: DataTypes.STRING(150),
      allowNull: true,
      field: 'product_name_local',
    },
    specialInstructions: {
      type: DataTypes.STRING(300),
      allowNull: true,
      field: 'special_instructions',
    },
    mealCourse: {
      type: DataTypes.ENUM(...Object.values(MealCourse)),
      allowNull: false,
      defaultValue: MealCourse.MAIN_COURSE,
      field: 'meal_course',
    },
    unitPrice: {
      type: DataTypes.DECIMAL(10, 2),
      allowNull: false,
      field: 'unit_price',
    },
    quantity: {
      type: DataTypes.INTEGER,
      allowNull: false,
      defaultValue: 1,
    },
    lineTotal: {
      type: DataTypes.DECIMAL(10, 2),
      allowNull: false,
      field: 'line_total',
    },
    selectedVariant: {
      type: DataTypes.JSON,
      allowNull: true,
      field: 'selected_variant',
    },
    selectedAddons: {
      type: DataTypes.JSON,
      allowNull: false,
      defaultValue: [],
      field: 'selected_addons',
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
    tableName: 'order_items',
    modelName: 'OrderItem',
    indexes: [
      { fields: ['order_id'] },
      { fields: ['hotel_id'] },
    ],
  },
);

module.exports = { OrderItem };
