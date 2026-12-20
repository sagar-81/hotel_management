const { DataTypes, Model } = require('sequelize');
const { sequelize } = require('../../config/database');

class DailyGallaClosing extends Model {}

DailyGallaClosing.init(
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
    businessDate: {
      type: DataTypes.DATEONLY,
      allowNull: false,
      field: 'business_date',
    },
    openingCash: {
      type: DataTypes.DECIMAL(10, 2),
      allowNull: false,
      defaultValue: 0,
      field: 'opening_cash',
    },
    cashSales: {
      type: DataTypes.DECIMAL(10, 2),
      allowNull: false,
      defaultValue: 0,
      field: 'cash_sales',
    },
    upiSales: {
      type: DataTypes.DECIMAL(10, 2),
      allowNull: false,
      defaultValue: 0,
      field: 'upi_sales',
    },
    cashExpenses: {
      type: DataTypes.DECIMAL(10, 2),
      allowNull: false,
      defaultValue: 0,
      field: 'cash_expenses',
    },
    upiExpenses: {
      type: DataTypes.DECIMAL(10, 2),
      allowNull: false,
      defaultValue: 0,
      field: 'upi_expenses',
    },
    khataGiven: {
      type: DataTypes.DECIMAL(10, 2),
      allowNull: false,
      defaultValue: 0,
      field: 'khata_given',
    },
    expectedDrawerCash: {
      type: DataTypes.DECIMAL(10, 2),
      allowNull: false,
      defaultValue: 0,
      field: 'expected_drawer_cash',
    },
    actualDrawerCash: {
      type: DataTypes.DECIMAL(10, 2),
      allowNull: true,
      field: 'actual_drawer_cash',
    },
    variance: {
      type: DataTypes.DECIMAL(10, 2),
      allowNull: false,
      defaultValue: 0,
    },
    netProfit: {
      type: DataTypes.DECIMAL(10, 2),
      allowNull: false,
      defaultValue: 0,
      field: 'net_profit',
    },
    isClosed: {
      type: DataTypes.BOOLEAN,
      allowNull: false,
      defaultValue: false,
      field: 'is_closed',
    },
    note: {
      type: DataTypes.STRING(300),
      allowNull: true,
    },
    closedByUserId: {
      type: DataTypes.UUID,
      allowNull: true,
      field: 'closed_by_user_id',
    },
  },
  {
    sequelize,
    modelName: 'DailyGallaClosing',
    tableName: 'daily_galla_closings',
    timestamps: true,
    underscored: true,
  },
);

module.exports = { DailyGallaClosing };
