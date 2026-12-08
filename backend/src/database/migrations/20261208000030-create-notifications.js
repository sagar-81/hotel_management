'use strict';

/** @type {import('sequelize-cli').Migration} */
module.exports = {
  async up(queryInterface, Sequelize) {
    await queryInterface.createTable('notifications', {
      id: { type: Sequelize.UUID, defaultValue: Sequelize.UUIDV4, primaryKey: true, allowNull: false },
      hotel_id: {
        type: Sequelize.UUID,
        allowNull: true,
        references: { model: 'hotels', key: 'id' },
        onUpdate: 'CASCADE',
        onDelete: 'CASCADE',
      },
      recipient_role: {
        type: Sequelize.ENUM('ADMIN', 'HOTEL_VENDOR', 'CUSTOMER'),
        allowNull: false,
      },
      recipient_user_id: { type: Sequelize.UUID, allowNull: true },
      type: {
        type: Sequelize.ENUM(
          'NEW_ORDER',
          'ORDER_STATUS_UPDATED',
          'PAYMENT_RECEIVED',
          'PAYMENT_FAILED',
          'SUPPORT_MESSAGE',
          'SUBSCRIPTION_EXPIRING',
        ),
        allowNull: false,
      },
      title: { type: Sequelize.STRING(180), allowNull: false },
      body: { type: Sequelize.STRING(500), allowNull: false },
      metadata: { type: Sequelize.JSON, allowNull: false },
      play_sound: { type: Sequelize.BOOLEAN, allowNull: false, defaultValue: true },
      is_read: { type: Sequelize.BOOLEAN, allowNull: false, defaultValue: false },
      read_at: { type: Sequelize.DATE, allowNull: true },
      created_at: { type: Sequelize.DATE, allowNull: false, defaultValue: Sequelize.literal('CURRENT_TIMESTAMP') },
      updated_at: { type: Sequelize.DATE, allowNull: false, defaultValue: Sequelize.literal('CURRENT_TIMESTAMP') },
    });

    await queryInterface.addIndex('notifications', ['hotel_id', 'is_read'], {
      name: 'notifications_hotel_read_idx',
    });
    await queryInterface.addIndex('notifications', ['recipient_role'], {
      name: 'notifications_role_idx',
    });
    await queryInterface.addIndex('notifications', ['created_at'], {
      name: 'notifications_created_at_idx',
    });
  },

  async down(queryInterface) {
    await queryInterface.dropTable('notifications');
  },
};
