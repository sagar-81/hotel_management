const { DataTypes, Model } = require('sequelize');
const { sequelize } = require('../../config/database');
const { NotificationType, UserRole } = require('../../core/constants/roles');

class Notification extends Model {}

Notification.init(
  {
    id: {
      type: DataTypes.UUID,
      defaultValue: DataTypes.UUIDV4,
      primaryKey: true,
    },
    hotelId: {
      type: DataTypes.UUID,
      allowNull: true,
      field: 'hotel_id',
      references: { model: 'hotels', key: 'id' },
      onDelete: 'CASCADE',
    },
    recipientRole: {
      type: DataTypes.ENUM(...Object.values(UserRole)),
      allowNull: false,
      field: 'recipient_role',
    },
    recipientUserId: {
      type: DataTypes.UUID,
      allowNull: true,
      field: 'recipient_user_id',
    },
    type: {
      type: DataTypes.ENUM(...Object.values(NotificationType)),
      allowNull: false,
    },
    title: {
      type: DataTypes.STRING(180),
      allowNull: false,
    },
    body: {
      type: DataTypes.STRING(500),
      allowNull: false,
    },
    metadata: {
      type: DataTypes.JSON,
      allowNull: false,
      defaultValue: {},
    },
    playSound: {
      type: DataTypes.BOOLEAN,
      allowNull: false,
      defaultValue: true,
      field: 'play_sound',
    },
    isRead: {
      type: DataTypes.BOOLEAN,
      allowNull: false,
      defaultValue: false,
      field: 'is_read',
    },
    readAt: {
      type: DataTypes.DATE,
      allowNull: true,
      field: 'read_at',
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
    tableName: 'notifications',
    modelName: 'Notification',
    indexes: [
      { fields: ['hotel_id', 'is_read'] },
      { fields: ['recipient_role'] },
      { fields: ['created_at'] },
    ],
  },
);

module.exports = { Notification };
