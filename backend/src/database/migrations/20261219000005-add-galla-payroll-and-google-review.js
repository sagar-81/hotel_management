'use strict';

module.exports = {
  async up(queryInterface, Sequelize) {
    await queryInterface.createTable('hotel_expenses', {
      id: {
        type: 'CHAR(36) CHARACTER SET utf8mb4 COLLATE utf8mb4_bin',
        primaryKey: true,
        allowNull: false,
      },
      hotel_id: {
        type: 'CHAR(36) CHARACTER SET utf8mb4 COLLATE utf8mb4_bin',
        allowNull: false,
        references: { model: 'hotels', key: 'id' },
        onDelete: 'CASCADE',
      },
      category: {
        type: Sequelize.STRING(60),
        allowNull: false,
        defaultValue: 'Mandi / Vegetables',
      },
      title: {
        type: Sequelize.STRING(150),
        allowNull: false,
      },
      amount: {
        type: Sequelize.DECIMAL(10, 2),
        allowNull: false,
      },
      payment_mode: {
        type: Sequelize.ENUM('CASH', 'UPI'),
        allowNull: false,
        defaultValue: 'CASH',
      },
      expense_date: {
        type: Sequelize.DATEONLY,
        allowNull: false,
      },
      note: {
        type: Sequelize.STRING(300),
        allowNull: true,
      },
      recorded_by_user_id: {
        type: 'CHAR(36) CHARACTER SET utf8mb4 COLLATE utf8mb4_bin',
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
    await queryInterface.addIndex('hotel_expenses', ['hotel_id', 'expense_date']);

    await queryInterface.createTable('daily_galla_closings', {
      id: {
        type: 'CHAR(36) CHARACTER SET utf8mb4 COLLATE utf8mb4_bin',
        primaryKey: true,
        allowNull: false,
      },
      hotel_id: {
        type: 'CHAR(36) CHARACTER SET utf8mb4 COLLATE utf8mb4_bin',
        allowNull: false,
        references: { model: 'hotels', key: 'id' },
        onDelete: 'CASCADE',
      },
      business_date: {
        type: Sequelize.DATEONLY,
        allowNull: false,
      },
      opening_cash: {
        type: Sequelize.DECIMAL(10, 2),
        allowNull: false,
        defaultValue: 0,
      },
      cash_sales: {
        type: Sequelize.DECIMAL(10, 2),
        allowNull: false,
        defaultValue: 0,
      },
      upi_sales: {
        type: Sequelize.DECIMAL(10, 2),
        allowNull: false,
        defaultValue: 0,
      },
      cash_expenses: {
        type: Sequelize.DECIMAL(10, 2),
        allowNull: false,
        defaultValue: 0,
      },
      upi_expenses: {
        type: Sequelize.DECIMAL(10, 2),
        allowNull: false,
        defaultValue: 0,
      },
      khata_given: {
        type: Sequelize.DECIMAL(10, 2),
        allowNull: false,
        defaultValue: 0,
      },
      expected_drawer_cash: {
        type: Sequelize.DECIMAL(10, 2),
        allowNull: false,
        defaultValue: 0,
      },
      actual_drawer_cash: {
        type: Sequelize.DECIMAL(10, 2),
        allowNull: true,
      },
      variance: {
        type: Sequelize.DECIMAL(10, 2),
        allowNull: false,
        defaultValue: 0,
      },
      net_profit: {
        type: Sequelize.DECIMAL(10, 2),
        allowNull: false,
        defaultValue: 0,
      },
      is_closed: {
        type: Sequelize.BOOLEAN,
        allowNull: false,
        defaultValue: false,
      },
      note: {
        type: Sequelize.STRING(300),
        allowNull: true,
      },
      closed_by_user_id: {
        type: 'CHAR(36) CHARACTER SET utf8mb4 COLLATE utf8mb4_bin',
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
    await queryInterface.addIndex('daily_galla_closings', ['hotel_id', 'business_date'], {
      unique: true,
    });

    await queryInterface.createTable('staff_attendance', {
      id: {
        type: 'CHAR(36) CHARACTER SET utf8mb4 COLLATE utf8mb4_bin',
        primaryKey: true,
        allowNull: false,
      },
      hotel_id: {
        type: 'CHAR(36) CHARACTER SET utf8mb4 COLLATE utf8mb4_bin',
        allowNull: false,
        references: { model: 'hotels', key: 'id' },
        onDelete: 'CASCADE',
      },
      staff_type: {
        type: Sequelize.ENUM('WAITER', 'KITCHEN'),
        allowNull: false,
      },
      staff_id: {
        type: 'CHAR(36) CHARACTER SET utf8mb4 COLLATE utf8mb4_bin',
        allowNull: false,
      },
      staff_name: {
        type: Sequelize.STRING(150),
        allowNull: false,
      },
      attendance_date: {
        type: Sequelize.DATEONLY,
        allowNull: false,
      },
      status: {
        type: Sequelize.ENUM('PRESENT', 'HALF_DAY', 'ABSENT'),
        allowNull: false,
        defaultValue: 'PRESENT',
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
      'staff_attendance',
      ['hotel_id', 'staff_type', 'staff_id', 'attendance_date'],
      { unique: true },
    );

    await queryInterface.createTable('staff_advances', {
      id: {
        type: 'CHAR(36) CHARACTER SET utf8mb4 COLLATE utf8mb4_bin',
        primaryKey: true,
        allowNull: false,
      },
      hotel_id: {
        type: 'CHAR(36) CHARACTER SET utf8mb4 COLLATE utf8mb4_bin',
        allowNull: false,
        references: { model: 'hotels', key: 'id' },
        onDelete: 'CASCADE',
      },
      staff_type: {
        type: Sequelize.ENUM('WAITER', 'KITCHEN'),
        allowNull: false,
      },
      staff_id: {
        type: 'CHAR(36) CHARACTER SET utf8mb4 COLLATE utf8mb4_bin',
        allowNull: false,
      },
      staff_name: {
        type: Sequelize.STRING(150),
        allowNull: false,
      },
      amount: {
        type: Sequelize.DECIMAL(10, 2),
        allowNull: false,
      },
      advance_date: {
        type: Sequelize.DATEONLY,
        allowNull: false,
      },
      note: {
        type: Sequelize.STRING(300),
        allowNull: true,
      },
      recorded_by_user_id: {
        type: 'CHAR(36) CHARACTER SET utf8mb4 COLLATE utf8mb4_bin',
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
    await queryInterface.addIndex('staff_advances', ['hotel_id', 'advance_date']);

    const waitersTable = await queryInterface.describeTable('waiters');
    if (!waitersTable.monthly_salary) {
      await queryInterface.addColumn('waiters', 'monthly_salary', {
        type: Sequelize.DECIMAL(10, 2),
        allowNull: false,
        defaultValue: 0,
      });
    }

    const kitchenTable = await queryInterface.describeTable('kitchen_staff');
    if (!kitchenTable.monthly_salary) {
      await queryInterface.addColumn('kitchen_staff', 'monthly_salary', {
        type: Sequelize.DECIMAL(10, 2),
        allowNull: false,
        defaultValue: 0,
      });
    }

    const hotelsTable = await queryInterface.describeTable('hotels');
    if (!hotelsTable.google_review_url) {
      await queryInterface.addColumn('hotels', 'google_review_url', {
        type: Sequelize.STRING(512),
        allowNull: true,
      });
    }
  },

  async down(queryInterface) {
    await queryInterface.dropTable('staff_advances');
    await queryInterface.dropTable('staff_attendance');
    await queryInterface.dropTable('daily_galla_closings');
    await queryInterface.dropTable('hotel_expenses');
  },
};
