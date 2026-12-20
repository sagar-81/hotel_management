const { DataTypes, Model } = require('sequelize');
const { sequelize } = require('../../config/database');

class StaffAttendance extends Model {}

StaffAttendance.init(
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
    attendanceDate: {
      type: DataTypes.DATEONLY,
      allowNull: false,
      field: 'attendance_date',
    },
    status: {
      type: DataTypes.ENUM('PRESENT', 'HALF_DAY', 'ABSENT'),
      allowNull: false,
      defaultValue: 'PRESENT',
    },
  },
  {
    sequelize,
    modelName: 'StaffAttendance',
    tableName: 'staff_attendance',
    timestamps: true,
    underscored: true,
  },
);

module.exports = { StaffAttendance };
