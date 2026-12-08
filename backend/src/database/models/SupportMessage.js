const { DataTypes, Model } = require('sequelize');
const { sequelize } = require('../../config/database');
const {
  ChatMessageType,
  MessageDeliveryStatus,
  UserRole,
} = require('../../core/constants/roles');

class SupportMessage extends Model {}

SupportMessage.init(
  {
    id: {
      type: DataTypes.UUID,
      defaultValue: DataTypes.UUIDV4,
      primaryKey: true,
    },
    ticketId: {
      type: DataTypes.UUID,
      allowNull: false,
      field: 'ticket_id',
      references: { model: 'support_tickets', key: 'id' },
      onDelete: 'CASCADE',
    },
    hotelId: {
      type: DataTypes.UUID,
      allowNull: false,
      field: 'hotel_id',
      references: { model: 'hotels', key: 'id' },
      onDelete: 'CASCADE',
    },
    senderRole: {
      type: DataTypes.ENUM(...Object.values(UserRole)),
      allowNull: false,
      field: 'sender_role',
    },
    senderId: {
      type: DataTypes.UUID,
      allowNull: true,
      field: 'sender_id',
    },
    messageType: {
      type: DataTypes.ENUM(...Object.values(ChatMessageType)),
      allowNull: false,
      defaultValue: ChatMessageType.TEXT,
      field: 'message_type',
    },
    message: {
      type: DataTypes.TEXT,
      allowNull: true,
    },
    mediaUrl: {
      type: DataTypes.STRING(512),
      allowNull: true,
      field: 'media_url',
    },
    stickerCode: {
      type: DataTypes.STRING(80),
      allowNull: true,
      field: 'sticker_code',
    },
    deliveryStatus: {
      type: DataTypes.ENUM(...Object.values(MessageDeliveryStatus)),
      allowNull: false,
      defaultValue: MessageDeliveryStatus.SENT,
      field: 'delivery_status',
    },
    deliveredAt: {
      type: DataTypes.DATE,
      allowNull: true,
      field: 'delivered_at',
    },
    readAt: {
      type: DataTypes.DATE,
      allowNull: true,
      field: 'read_at',
    },
    isRead: {
      type: DataTypes.BOOLEAN,
      allowNull: false,
      defaultValue: false,
      field: 'is_read',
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
    tableName: 'support_messages',
    modelName: 'SupportMessage',
    indexes: [{ fields: ['ticket_id'] }, { fields: ['hotel_id'] }],
  },
);

module.exports = { SupportMessage };
