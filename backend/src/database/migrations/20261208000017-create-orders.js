'use strict';

/** @type {import('sequelize-cli').Migration} */
module.exports = {
  async up(queryInterface, Sequelize) {
    await queryInterface.createTable('orders', {
      id: { type: Sequelize.UUID, defaultValue: Sequelize.UUIDV4, primaryKey: true, allowNull: false },
      hotel_id: {
        type: Sequelize.UUID,
        allowNull: false,
        references: { model: 'hotels', key: 'id' },
        onUpdate: 'CASCADE',
        onDelete: 'CASCADE',
      },
      table_id: {
        type: Sequelize.UUID,
        allowNull: true,
        references: { model: 'tables', key: 'id' },
        onUpdate: 'CASCADE',
        onDelete: 'SET NULL',
      },
      customer_id: {
        type: Sequelize.UUID,
        allowNull: true,
        references: { model: 'users', key: 'id' },
        onUpdate: 'CASCADE',
        onDelete: 'SET NULL',
      },
      order_number: { type: Sequelize.STRING(32), allowNull: false },
      status: {
        type: Sequelize.ENUM(
          'PENDING',
          'ACCEPTED',
          'PREPARING',
          'READY',
          'SERVED',
          'PAYMENT_PENDING',
          'PAID',
          'CANCELLED',
          'REJECTED',
          'REFUND_PENDING',
          'REFUNDED',
        ),
        allowNull: false,
        defaultValue: 'PENDING',
      },
      subtotal_amount: { type: Sequelize.DECIMAL(10, 2), allowNull: false, defaultValue: 0.0 },
      tax_amount: { type: Sequelize.DECIMAL(10, 2), allowNull: false, defaultValue: 0.0 },
      total_amount: { type: Sequelize.DECIMAL(10, 2), allowNull: false, defaultValue: 0.0 },
      notes: { type: Sequelize.TEXT, allowNull: true },
      rejection_reason: { type: Sequelize.STRING(500), allowNull: true },
      created_at: { type: Sequelize.DATE, allowNull: false, defaultValue: Sequelize.literal('CURRENT_TIMESTAMP') },
      updated_at: { type: Sequelize.DATE, allowNull: false, defaultValue: Sequelize.literal('CURRENT_TIMESTAMP') },
    });

    await queryInterface.addIndex('orders', ['hotel_id', 'order_number'], {
      unique: true,
      name: 'orders_hotel_order_number_unique_idx',
    });
    await queryInterface.addIndex('orders', ['hotel_id'], { name: 'orders_hotel_id_idx' });
    await queryInterface.addIndex('orders', ['hotel_id', 'status'], { name: 'orders_hotel_status_idx' });
    await queryInterface.addIndex('orders', ['customer_id'], { name: 'orders_customer_id_idx' });
    await queryInterface.addIndex('orders', ['created_at'], { name: 'orders_created_at_idx' });
  },

  async down(queryInterface) {
    await queryInterface.dropTable('orders');
  },
};
