const { DataTypes, Model } = require('sequelize');
const { sequelize } = require('../../config/database');
const { DietaryType, MealCourse, SpiceLevel } = require('../../core/constants/roles');

class Product extends Model {}

Product.init(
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
    categoryId: {
      type: DataTypes.UUID,
      allowNull: false,
      field: 'category_id',
      references: { model: 'categories', key: 'id' },
      onDelete: 'RESTRICT',
    },
    name: {
      type: DataTypes.STRING(150),
      allowNull: false,
    },
    nameLocal: {
      type: DataTypes.STRING(150),
      allowNull: true,
      field: 'name_local',
    },
    description: {
      type: DataTypes.TEXT,
      allowNull: true,
    },
    dietaryType: {
      type: DataTypes.ENUM(...Object.values(DietaryType)),
      allowNull: false,
      defaultValue: DietaryType.VEG,
      field: 'dietary_type',
    },
    mealCourse: {
      type: DataTypes.ENUM(...Object.values(MealCourse)),
      allowNull: false,
      defaultValue: MealCourse.MAIN_COURSE,
      field: 'meal_course',
    },
    spiceLevel: {
      type: DataTypes.ENUM(...Object.values(SpiceLevel)),
      allowNull: true,
      field: 'spice_level',
    },
    price: {
      type: DataTypes.DECIMAL(10, 2),
      allowNull: false,
    },
    stockQuantity: {
      type: DataTypes.INTEGER,
      allowNull: true,
      field: 'stock_quantity',
    },
    imageUrl: {
      type: DataTypes.STRING(512),
      allowNull: true,
      field: 'image_url',
    },
    images: {
      type: DataTypes.JSON,
      allowNull: false,
      defaultValue: [],
    },
    preparationVideoUrl: {
      type: DataTypes.STRING(512),
      allowNull: true,
      field: 'preparation_video_url',
    },
    ingredients: {
      type: DataTypes.JSON,
      allowNull: false,
      defaultValue: [],
    },
    showIngredients: {
      type: DataTypes.BOOLEAN,
      allowNull: false,
      defaultValue: true,
      field: 'show_ingredients',
    },
    showVideo: {
      type: DataTypes.BOOLEAN,
      allowNull: false,
      defaultValue: true,
      field: 'show_video',
    },
    showRatings: {
      type: DataTypes.BOOLEAN,
      allowNull: false,
      defaultValue: true,
      field: 'show_ratings',
    },
    averageRating: {
      type: DataTypes.DECIMAL(3, 2),
      allowNull: false,
      defaultValue: '0.00',
      field: 'average_rating',
    },
    ratingCount: {
      type: DataTypes.INTEGER,
      allowNull: false,
      defaultValue: 0,
      field: 'rating_count',
    },
    isAvailable: {
      type: DataTypes.BOOLEAN,
      allowNull: false,
      defaultValue: true,
      field: 'is_available',
    },
    isOutOfStock: {
      type: DataTypes.BOOLEAN,
      allowNull: false,
      defaultValue: false,
      field: 'is_out_of_stock',
    },
    preparationTimeMins: {
      type: DataTypes.INTEGER,
      allowNull: true,
      field: 'preparation_time_mins',
    },
    variants: {
      type: DataTypes.JSON,
      allowNull: false,
      defaultValue: [],
    },
    addons: {
      type: DataTypes.JSON,
      allowNull: false,
      defaultValue: [],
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
    tableName: 'products',
    modelName: 'Product',
    indexes: [
      { fields: ['hotel_id'] },
      { fields: ['category_id'] },
      { fields: ['hotel_id', 'is_available'] },
      { fields: ['hotel_id', 'dietary_type'] },
    ],
  },
);

module.exports = { Product };
