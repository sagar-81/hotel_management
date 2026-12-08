'use strict';

/** @type {import('sequelize-cli').Migration} */
module.exports = {
  async up(queryInterface, Sequelize) {
    await queryInterface.createTable('payment_webhook_events', {
      id: { type: Sequelize.UUID, defaultValue: Sequelize.UUIDV4, primaryKey: true, allowNull: false },
      hotel_id: {
        type: Sequelize.UUID,
        allowNull: true,
        references: { model: 'hotels', key: 'id' },
        onUpdate: 'CASCADE',
        onDelete: 'SET NULL',
      },
      provider: { type: Sequelize.STRING(40), allowNull: false },
      event_id: { type: Sequelize.STRING(120), allowNull: false, unique: true },
      event_type: { type: Sequelize.STRING(100), allowNull: false },
      signature_verified: { type: Sequelize.BOOLEAN, allowNull: false, defaultValue: false },
      payload: { type: Sequelize.JSON, allowNull: false },
      processed_at: { type: Sequelize.DATE, allowNull: true },
      created_at: { type: Sequelize.DATE, allowNull: false, defaultValue: Sequelize.literal('CURRENT_TIMESTAMP') },
      updated_at: { type: Sequelize.DATE, allowNull: false, defaultValue: Sequelize.literal('CURRENT_TIMESTAMP') },
    });

    await queryInterface.addIndex('payment_webhook_events', ['event_id'], {
      unique: true,
      name: 'payment_webhook_events_event_id_unique_idx',
    });
    await queryInterface.addIndex('payment_webhook_events', ['hotel_id'], {
      name: 'payment_webhook_events_hotel_id_idx',
    });
  },

  async down(queryInterface) {
    await queryInterface.dropTable('payment_webhook_events');
  },
};
