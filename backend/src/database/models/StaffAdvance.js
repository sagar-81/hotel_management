const { DataTypes, Model } = require('sequelize');
const { sequelize } = require('../../config/database');

class StaffAdvance extends Model {}

StaffAdvance.init(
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
    staffType: {
      type: DataTypes.ENUM('WAITER', 'KITCHEN'),
      allowNull: false,
      field: 'staff_type',
    },
    staffId: {
      type: DataTypes.UUID,
      allowNull: false,
      field: 'staff_id',
    },
    staffName: {
      type: DataTypes.STRING(150),
      allowNull: false,
      field: 'staff_name',
    },
    amount: {
      type: DataTypes.DECIMAL(10, 2),
      allowNull: false,
    },
    advanceDate: {
      type: DataTypes.DATEONLY,
      allowNull: false,
      field: 'advance_date',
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
    modelName: 'StaffAdvance',
    tableName: 'staff_advances',
    timestamps: true,
    underscored: true,
  },
);

module.exports = { StaffAdvance };
