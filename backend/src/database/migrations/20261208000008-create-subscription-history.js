'use strict';

/** @type {import('sequelize-cli').Migration} */
module.exports = {
  async up(queryInterface, Sequelize) {
    await queryInterface.createTable('subscription_history', {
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
      subscription_id: {
        type: Sequelize.UUID,
        allowNull: false,
        references: {
          model: 'subscriptions',
          key: 'id',
        },
        onUpdate: 'CASCADE',
        onDelete: 'CASCADE',
      },
      from_plan_id: {
        type: Sequelize.UUID,
        allowNull: true,
        references: {
          model: 'subscription_plans',
          key: 'id',
        },
        onUpdate: 'CASCADE',
        onDelete: 'SET NULL',
      },
      to_plan_id: {
        type: Sequelize.UUID,
        allowNull: true,
        references: {
          model: 'subscription_plans',
          key: 'id',
        },
        onUpdate: 'CASCADE',
        onDelete: 'SET NULL',
      },
      action: {
        type: Sequelize.ENUM(
          'CREATED',
          'ASSIGNED',
          'UPGRADED',
          'DOWNGRADED',
          'EXTENDED',
          'RENEWED',
          'SUSPENDED',
          'REACTIVATED',
          'CANCELLED',
          'FREE_GRANTED',
        ),
        allowNull: false,
      },
      previous_expires_at: {
        type: Sequelize.DATE,
        allowNull: true,
      },
      new_expires_at: {
        type: Sequelize.DATE,
        allowNull: true,
      },
      performed_by: {
        type: Sequelize.UUID,
        allowNull: true,
        references: {
          model: 'users',
          key: 'id',
        },
        onUpdate: 'CASCADE',
        onDelete: 'SET NULL',
      },
      reason: {
        type: Sequelize.TEXT,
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

    await queryInterface.addIndex('subscription_history', ['hotel_id'], {
      name: 'subscription_history_hotel_id_idx',
    });
    await queryInterface.addIndex('subscription_history', ['subscription_id'], {
      name: 'subscription_history_subscription_id_idx',
    });
    await queryInterface.addIndex('subscription_history', ['action'], {
      name: 'subscription_history_action_idx',
    });
  },

  async down(queryInterface) {
    await queryInterface.dropTable('subscription_history');
  },
};
