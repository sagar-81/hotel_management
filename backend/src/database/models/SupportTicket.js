const { DataTypes, Model } = require('sequelize');
const { sequelize } = require('../../config/database');
const {
  ChatChannelType,
  SupportTicketStatus,
} = require('../../core/constants/roles');

class SupportTicket extends Model {}

SupportTicket.init(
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
    guestName: {
      type: DataTypes.STRING(120),
      allowNull: true,
      field: 'guest_name',
    },
    guestContact: {
      type: DataTypes.STRING(120),
      allowNull: true,
      field: 'guest_contact',
    },
    subject: {
      type: DataTypes.STRING(200),
      allowNull: false,
    },
    channelType: {
      type: DataTypes.ENUM(...Object.values(ChatChannelType)),
      allowNull: false,
      defaultValue: ChatChannelType.CUSTOMER_HOTEL,
      field: 'channel_type',
    },
    status: {
      type: DataTypes.ENUM(...Object.values(SupportTicketStatus)),
      allowNull: false,
      defaultValue: SupportTicketStatus.OPEN,
    },
    lastMessageAt: {
      type: DataTypes.DATE,
      allowNull: false,
      field: 'last_message_at',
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
    tableName: 'support_tickets',
    modelName: 'SupportTicket',
    indexes: [
      { fields: ['hotel_id'] },
      { fields: ['hotel_id', 'status'] },
      { fields: ['customer_id'] },
    ],
  },
);

module.exports = { SupportTicket };
