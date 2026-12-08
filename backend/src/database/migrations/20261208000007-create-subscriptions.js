'use strict';

/** @type {import('sequelize-cli').Migration} */
module.exports = {
  async up(queryInterface, Sequelize) {
    await queryInterface.createTable('subscriptions', {
      id: {
        type: Sequelize.UUID,
        defaultValue: Sequelize.UUIDV4,
        primaryKey: true,
        allowNull: false,
      },
      hotel_id: {
        type: Sequelize.UUID,
        allowNull: false,
        references: {
          model: 'hotels',
          key: 'id',
        },
        onUpdate: 'CASCADE',
        onDelete: 'CASCADE',
      },
      plan_id: {
        type: Sequelize.UUID,
        allowNull: false,
        references: {
          model: 'subscription_plans',
          key: 'id',
        },
        onUpdate: 'CASCADE',
        onDelete: 'RESTRICT',
      },
      subscription_type: {
        type: Sequelize.ENUM('FREE', 'PAID', 'TRIAL'),
        allowNull: false,
      },
      billing_cycle: {
        type: Sequelize.ENUM('MONTHLY', 'YEARLY', 'CUSTOM', 'LIFETIME'),
        allowNull: false,
      },
      status: {
        type: Sequelize.ENUM('ACTIVE', 'EXPIRED', 'CANCELLED', 'SUSPENDED'),
        allowNull: false,
        defaultValue: 'ACTIVE',
      },
      is_permanent: {
        type: Sequelize.BOOLEAN,
        allowNull: false,
        defaultValue: false,
      },
      starts_at: {
        type: Sequelize.DATE,
        allowNull: false,
      },
      expires_at: {
        type: Sequelize.DATE,
        allowNull: true,
      },
      renewed_at: {
        type: Sequelize.DATE,
        allowNull: true,
      },
      cancelled_at: {
        type: Sequelize.DATE,
        allowNull: true,
      },
      price_amount: {
        type: Sequelize.DECIMAL(10, 2),
        allowNull: false,
        defaultValue: 0.0,
      },
      notes: {
        type: Sequelize.TEXT,
        allowNull: true,
      },
      created_by: {
        type: Sequelize.UUID,
        allowNull: true,
        references: {
          model: 'users',
          key: 'id',
        },
        onUpdate: 'CASCADE',
        onDelete: 'SET NULL',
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

    await queryInterface.addIndex('subscriptions', ['hotel_id'], {
      name: 'subscriptions_hotel_id_idx',
    });
    await queryInterface.addIndex('subscriptions', ['plan_id'], {
      name: 'subscriptions_plan_id_idx',
    });
    await queryInterface.addIndex('subscriptions', ['status'], {
      name: 'subscriptions_status_idx',
    });
    await queryInterface.addIndex('subscriptions', ['subscription_type'], {
      name: 'subscriptions_type_idx',
    });
    await queryInterface.addIndex('subscriptions', ['expires_at'], {
      name: 'subscriptions_expires_at_idx',
    });
  },

  async down(queryInterface) {
    await queryInterface.dropTable('subscriptions');
  },
};
