'use strict';

/** @type {import('sequelize-cli').Migration} */
module.exports = {
  async up(queryInterface, Sequelize) {
    await queryInterface.createTable('receipts', {
      id: { type: Sequelize.UUID, defaultValue: Sequelize.UUIDV4, primaryKey: true, allowNull: false },
      hotel_id: {
        type: Sequelize.UUID,
        allowNull: false,
        references: { model: 'hotels', key: 'id' },
        onUpdate: 'CASCADE',
        onDelete: 'CASCADE',
      },
      order_id: {
        type: Sequelize.UUID,
        allowNull: false,
        unique: true,
        references: { model: 'orders', key: 'id' },
        onUpdate: 'CASCADE',
        onDelete: 'CASCADE',
      },
      payment_transaction_id: {
        type: Sequelize.UUID,
        allowNull: false,
        references: { model: 'payment_transactions', key: 'id' },
        onUpdate: 'CASCADE',
        onDelete: 'CASCADE',
      },
      receipt_number: { type: Sequelize.STRING(40), allowNull: false, unique: true },
      subtotal_amount: { type: Sequelize.DECIMAL(10, 2), allowNull: false },
      tax_amount: { type: Sequelize.DECIMAL(10, 2), allowNull: false },
      total_amount: { type: Sequelize.DECIMAL(10, 2), allowNull: false },
      currency: { type: Sequelize.STRING(3), allowNull: false },
      payment_method: { type: Sequelize.STRING(40), allowNull: false },
      issued_at: { type: Sequelize.DATE, allowNull: false },
      created_at: { type: Sequelize.DATE, allowNull: false, defaultValue: Sequelize.literal('CURRENT_TIMESTAMP') },
      updated_at: { type: Sequelize.DATE, allowNull: false, defaultValue: Sequelize.literal('CURRENT_TIMESTAMP') },
    });

    await queryInterface.addIndex('receipts', ['receipt_number'], {
      unique: true,
      name: 'receipts_number_unique_idx',
    });
    await queryInterface.addIndex('receipts', ['order_id'], {
      unique: true,
      name: 'receipts_order_id_unique_idx',
    });
    await queryInterface.addIndex('receipts', ['hotel_id'], {
      name: 'receipts_hotel_id_idx',
    });
  },

  async down(queryInterface) {
    await queryInterface.dropTable('receipts');
  },
};
