'use strict';

/** @type {import('sequelize-cli').Migration} */
module.exports = {
  async up(queryInterface, Sequelize) {
    await queryInterface.createTable('support_tickets', {
      id: { type: Sequelize.UUID, defaultValue: Sequelize.UUIDV4, primaryKey: true, allowNull: false },
      hotel_id: {
        type: Sequelize.UUID,
        allowNull: false,
        references: { model: 'hotels', key: 'id' },
        onUpdate: 'CASCADE',
        onDelete: 'CASCADE',
      },
      customer_id: {
        type: Sequelize.UUID,
        allowNull: true,
        references: { model: 'users', key: 'id' },
        onUpdate: 'CASCADE',
        onDelete: 'SET NULL',
      },
      guest_name: { type: Sequelize.STRING(120), allowNull: true },
      guest_contact: { type: Sequelize.STRING(120), allowNull: true },
      subject: { type: Sequelize.STRING(200), allowNull: false },
      status: {
        type: Sequelize.ENUM('OPEN', 'IN_PROGRESS', 'RESOLVED', 'CLOSED'),
        allowNull: false,
        defaultValue: 'OPEN',
      },
      last_message_at: { type: Sequelize.DATE, allowNull: false },
      created_at: { type: Sequelize.DATE, allowNull: false, defaultValue: Sequelize.literal('CURRENT_TIMESTAMP') },
      updated_at: { type: Sequelize.DATE, allowNull: false, defaultValue: Sequelize.literal('CURRENT_TIMESTAMP') },
    });

    await queryInterface.addIndex('support_tickets', ['hotel_id'], { name: 'support_tickets_hotel_id_idx' });
    await queryInterface.addIndex('support_tickets', ['hotel_id', 'status'], { name: 'support_tickets_hotel_status_idx' });
    await queryInterface.addIndex('support_tickets', ['customer_id'], { name: 'support_tickets_customer_id_idx' });
  },

  async down(queryInterface) {
    await queryInterface.dropTable('support_tickets');
  },
};
