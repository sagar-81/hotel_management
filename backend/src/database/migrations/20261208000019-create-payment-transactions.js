'use strict';

/** @type {import('sequelize-cli').Migration} */
module.exports = {
  async up(queryInterface, Sequelize) {
    await queryInterface.createTable('payment_transactions', {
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
        allowNull: true,
        references: { model: 'orders', key: 'id' },
        onUpdate: 'CASCADE',
        onDelete: 'SET NULL',
      },
      subscription_id: {
        type: Sequelize.UUID,
        allowNull: true,
        references: { model: 'subscriptions', key: 'id' },
        onUpdate: 'CASCADE',
        onDelete: 'SET NULL',
      },
      transaction_type: {
        type: Sequelize.ENUM('ORDER_PAYMENT', 'SUBSCRIPTION_PAYMENT'),
        allowNull: false,
        defaultValue: 'ORDER_PAYMENT',
      },
      gateway: { type: Sequelize.STRING(40), allowNull: false },
      payment_method: {
        type: Sequelize.ENUM('ONLINE_RAZORPAY', 'CASH'),
        allowNull: false,
      },
      amount: { type: Sequelize.DECIMAL(10, 2), allowNull: false },
      tax_amount: { type: Sequelize.DECIMAL(10, 2), allowNull: false, defaultValue: 0.0 },
      currency: { type: Sequelize.STRING(3), allowNull: false, defaultValue: 'INR' },
      status: {
        type: Sequelize.ENUM('INITIATED', 'PENDING', 'SUCCESS', 'FAILED', 'REFUNDED', 'PARTIALLY_REFUNDED'),
        allowNull: false,
        defaultValue: 'INITIATED',
      },
      idempotency_key: { type: Sequelize.STRING(100), allowNull: false, unique: true },
      gateway_order_id: { type: Sequelize.STRING(120), allowNull: true },
      gateway_payment_id: { type: Sequelize.STRING(120), allowNull: true },
      gateway_signature_verified: { type: Sequelize.BOOLEAN, allowNull: false, defaultValue: false },
      recorded_by: {
        type: Sequelize.UUID,
        allowNull: true,
        references: { model: 'users', key: 'id' },
        onUpdate: 'CASCADE',
        onDelete: 'SET NULL',
      },
      failure_reason: { type: Sequelize.STRING(500), allowNull: true },
      created_at: { type: Sequelize.DATE, allowNull: false, defaultValue: Sequelize.literal('CURRENT_TIMESTAMP') },
      updated_at: { type: Sequelize.DATE, allowNull: false, defaultValue: Sequelize.literal('CURRENT_TIMESTAMP') },
    });

    await queryInterface.addIndex('payment_transactions', ['idempotency_key'], {
      unique: true,
      name: 'payment_tx_idempotency_unique_idx',
    });
    await queryInterface.addIndex('payment_transactions', ['hotel_id'], { name: 'payment_tx_hotel_id_idx' });
    await queryInterface.addIndex('payment_transactions', ['order_id'], { name: 'payment_tx_order_id_idx' });
    await queryInterface.addIndex('payment_transactions', ['status'], { name: 'payment_tx_status_idx' });
    await queryInterface.addIndex('payment_transactions', ['transaction_type'], { name: 'payment_tx_type_idx' });
    await queryInterface.addIndex('payment_transactions', ['created_at'], { name: 'payment_tx_created_at_idx' });
  },

  async down(queryInterface) {
    await queryInterface.dropTable('payment_transactions');
  },
};
