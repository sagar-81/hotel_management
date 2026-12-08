'use strict';

/** @type {import('sequelize-cli').Migration} */
module.exports = {
  async up(queryInterface, Sequelize) {
    await queryInterface.createTable('subscription_plans', {
      id: {
        type: Sequelize.UUID,
        defaultValue: Sequelize.UUIDV4,
        primaryKey: true,
        allowNull: false,
      },
      name: {
        type: Sequelize.STRING(100),
        allowNull: false,
      },
      code: {
        type: Sequelize.STRING(50),
        allowNull: false,
        unique: true,
      },
      description: {
        type: Sequelize.TEXT,
        allowNull: true,
      },
      plan_type: {
        type: Sequelize.ENUM('FREE', 'PAID'),
        allowNull: false,
      },
      monthly_price: {
        type: Sequelize.DECIMAL(10, 2),
        allowNull: false,
        defaultValue: 0.0,
      },
      yearly_price: {
        type: Sequelize.DECIMAL(10, 2),
        allowNull: false,
        defaultValue: 0.0,
      },
      trial_days: {
        type: Sequelize.INTEGER,
        allowNull: false,
        defaultValue: 0,
      },
      duration_days: {
        type: Sequelize.INTEGER,
        allowNull: true,
      },
      max_hotels: {
        type: Sequelize.INTEGER,
        allowNull: false,
        defaultValue: 1,
      },
      max_menu_items: {
        type: Sequelize.INTEGER,
        allowNull: false,
        defaultValue: 25,
      },
      max_staff_accounts: {
        type: Sequelize.INTEGER,
        allowNull: false,
        defaultValue: 2,
      },
      max_tables: {
        type: Sequelize.INTEGER,
        allowNull: false,
        defaultValue: 5,
      },
      features: {
        type: Sequelize.JSON,
        allowNull: false,
      },
      is_active: {
        type: Sequelize.BOOLEAN,
        allowNull: false,
        defaultValue: true,
      },
      archived_at: {
        type: Sequelize.DATE,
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

    await queryInterface.addIndex('subscription_plans', ['code'], {
      unique: true,
      name: 'subscription_plans_code_unique_idx',
    });
    await queryInterface.addIndex('subscription_plans', ['plan_type'], {
      name: 'subscription_plans_plan_type_idx',
    });
    await queryInterface.addIndex('subscription_plans', ['is_active'], {
      name: 'subscription_plans_is_active_idx',
    });
  },

  async down(queryInterface) {
    await queryInterface.dropTable('subscription_plans');
  },
};
