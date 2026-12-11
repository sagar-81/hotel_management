'use strict';

/** @type {import('sequelize-cli').Migration} */
module.exports = {
  async up(queryInterface, Sequelize) {
    const hotels = await queryInterface.describeTable('hotels');
    if (!hotels.gst_enabled) {
      await queryInterface.addColumn('hotels', 'gst_enabled', {
        type: Sequelize.BOOLEAN,
        allowNull: false,
        defaultValue: false,
        after: 'tax_rate',
      });
    }
    if (!hotels.gst_percentage) {
      await queryInterface.addColumn('hotels', 'gst_percentage', {
        type: Sequelize.DECIMAL(5, 2),
        allowNull: false,
        defaultValue: '5.00',
        after: 'gst_enabled',
      });
    }
    if (!hotels.platform_fee_enabled) {
      await queryInterface.addColumn('hotels', 'platform_fee_enabled', {
        type: Sequelize.BOOLEAN,
        allowNull: false,
        defaultValue: false,
        after: 'gst_percentage',
      });
    }
    if (!hotels.platform_fee_amount) {
      await queryInterface.addColumn('hotels', 'platform_fee_amount', {
        type: Sequelize.DECIMAL(10, 2),
        allowNull: false,
        defaultValue: '0.00',
        after: 'platform_fee_enabled',
      });
    }

    const orders = await queryInterface.describeTable('orders');
    if (!orders.coupon_code) {
      await queryInterface.addColumn('orders', 'coupon_code', {
        type: Sequelize.STRING(32),
        allowNull: true,
        after: 'subtotal_amount',
      });
    }
    if (!orders.discount_amount) {
      await queryInterface.addColumn('orders', 'discount_amount', {
        type: Sequelize.DECIMAL(10, 2),
        allowNull: false,
        defaultValue: '0.00',
        after: 'coupon_code',
      });
    }
    if (!orders.platform_fee_amount) {
      await queryInterface.addColumn('orders', 'platform_fee_amount', {
        type: Sequelize.DECIMAL(10, 2),
        allowNull: false,
        defaultValue: '0.00',
        after: 'tax_amount',
      });
    }

    await queryInterface.createTable('coupons', {
      id: {
        type: Sequelize.UUID,
        defaultValue: Sequelize.UUIDV4,
        primaryKey: true,
      },
      hotel_id: {
        type: Sequelize.UUID,
        allowNull: false,
        references: { model: 'hotels', key: 'id' },
        onDelete: 'CASCADE',
      },
      code: {
        type: Sequelize.STRING(32),
        allowNull: false,
      },
      description: {
        type: Sequelize.STRING(255),
        allowNull: true,
      },
      discount_type: {
        type: Sequelize.ENUM('PERCENTAGE', 'FIXED'),
        allowNull: false,
        defaultValue: 'PERCENTAGE',
      },
      discount_value: {
        type: Sequelize.DECIMAL(10, 2),
        allowNull: false,
      },
      min_order_amount: {
        type: Sequelize.DECIMAL(10, 2),
        allowNull: false,
        defaultValue: '0.00',
      },
      max_discount_amount: {
        type: Sequelize.DECIMAL(10, 2),
        allowNull: true,
      },
      is_active: {
        type: Sequelize.BOOLEAN,
        allowNull: false,
        defaultValue: true,
      },
      expires_at: {
        type: Sequelize.DATE,
        allowNull: true,
      },
      created_at: {
        type: Sequelize.DATE,
        allowNull: false,
      },
      updated_at: {
        type: Sequelize.DATE,
        allowNull: false,
      },
    });
    await queryInterface.addIndex('coupons', ['hotel_id', 'code'], {
      unique: true,
    });
  },

  async down(queryInterface) {
    await queryInterface.dropTable('coupons');
  },
};
