'use strict';

/** @type {import('sequelize-cli').Migration} */
module.exports = {
  async up(queryInterface, Sequelize) {
    await queryInterface.addColumn('support_tickets', 'channel_type', {
      type: Sequelize.ENUM('CUSTOMER_HOTEL', 'ADMIN_VENDOR'),
      allowNull: false,
      defaultValue: 'CUSTOMER_HOTEL',
    });

    await queryInterface.addIndex('support_tickets', ['channel_type'], {
      name: 'support_tickets_channel_type_idx',
    });

    await queryInterface.changeColumn('support_messages', 'message', {
      type: Sequelize.TEXT,
      allowNull: true,
    });

    await queryInterface.addColumn('support_messages', 'message_type', {
      type: Sequelize.ENUM('TEXT', 'IMAGE', 'STICKER'),
      allowNull: false,
      defaultValue: 'TEXT',
    });
    await queryInterface.addColumn('support_messages', 'media_url', {
      type: Sequelize.STRING(512),
      allowNull: true,
    });
    await queryInterface.addColumn('support_messages', 'sticker_code', {
      type: Sequelize.STRING(80),
      allowNull: true,
    });
    await queryInterface.addColumn('support_messages', 'delivery_status', {
      type: Sequelize.ENUM('SENT', 'DELIVERED', 'READ'),
      allowNull: false,
      defaultValue: 'SENT',
    });
    await queryInterface.addColumn('support_messages', 'delivered_at', {
      type: Sequelize.DATE,
      allowNull: true,
    });
    await queryInterface.addColumn('support_messages', 'read_at', {
      type: Sequelize.DATE,
      allowNull: true,
    });
  },

  async down(queryInterface, Sequelize) {
    await queryInterface.removeIndex('support_tickets', 'support_tickets_channel_type_idx');
    await queryInterface.removeColumn('support_tickets', 'channel_type');

    await queryInterface.changeColumn('support_messages', 'message', {
      type: Sequelize.TEXT,
      allowNull: false,
    });

    const cols = [
      'read_at',
      'delivered_at',
      'delivery_status',
      'sticker_code',
      'media_url',
      'message_type',
    ];
    for (const col of cols) {
      await queryInterface.removeColumn('support_messages', col);
    }
  },
};
