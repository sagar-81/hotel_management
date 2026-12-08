'use strict';

/** @type {import('sequelize-cli').Migration} */
module.exports = {
  async up(queryInterface, Sequelize) {
    await queryInterface.createTable('hotel_payment_gateway_configs', {
      id: {
        type: Sequelize.UUID,
        defaultValue: Sequelize.UUIDV4,
        primaryKey: true,
        allowNull: false,
      },
      hotel_id: {
        type: Sequelize.UUID,
        allowNull: false,
        references: { model: 'hotels', key: 'id' },
        onUpdate: 'CASCADE',
        onDelete: 'CASCADE',
      },
      provider: {
        type: Sequelize.ENUM('RAZORPAY'),
        allowNull: false,
        defaultValue: 'RAZORPAY',
      },
      key_id: {
        type: Sequelize.STRING(255),
        allowNull: true,
      },
      key_secret_encrypted: {
        type: Sequelize.TEXT,
        allowNull: true,
      },
      webhook_secret_encrypted: {
        type: Sequelize.TEXT,
        allowNull: true,
      },
      is_enabled: {
        type: Sequelize.BOOLEAN,
        allowNull: false,
        defaultValue: false,
      },
      is_test_mode: {
        type: Sequelize.BOOLEAN,
        allowNull: false,
        defaultValue: true,
      },
      allowed_methods: {
        type: Sequelize.JSON,
        allowNull: false,
      },
      currency: {
        type: Sequelize.STRING(3),
        allowNull: false,
        defaultValue: 'INR',
      },
      config_status: {
        type: Sequelize.ENUM('UNCONFIGURED', 'CONFIGURED', 'DISABLED'),
        allowNull: false,
        defaultValue: 'UNCONFIGURED',
      },
      updated_by: {
        type: Sequelize.UUID,
        allowNull: true,
      },
      created_at: {
        type: Sequelize.DATE,
        allowNull: false,
        defaultValue: Sequelize.literal('CURRENT_TIMESTAMP'),
      },
      updated_at: {
        type: Sequelize.DATE,
        allowNull: false,
        defaultValue: Sequelize.literal('CURRENT_TIMESTAMP'),
      },
    });

    await queryInterface.addIndex(
      'hotel_payment_gateway_configs',
      ['hotel_id', 'provider'],
      {
        unique: true,
        name: 'hotel_pg_configs_hotel_provider_unique_idx',
      },
    );
    await queryInterface.addIndex(
      'hotel_payment_gateway_configs',
      ['hotel_id'],
      { name: 'hotel_pg_configs_hotel_id_idx' },
    );
    await queryInterface.addIndex(
      'hotel_payment_gateway_configs',
      ['config_status'],
      { name: 'hotel_pg_configs_status_idx' },
    );
  },

  async down(queryInterface) {
    await queryInterface.dropTable('hotel_payment_gateway_configs');
  },
};
