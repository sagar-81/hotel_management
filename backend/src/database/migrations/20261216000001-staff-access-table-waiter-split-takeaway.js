'use strict';

module.exports = {
  async up(queryInterface, Sequelize) {
    await queryInterface.sequelize.query(
      "ALTER TABLE users MODIFY COLUMN role ENUM('ADMIN','HOTEL_VENDOR','WAITER','KITCHEN_STAFF','CUSTOMER') NOT NULL;",
    );

    const waitersDesc = await queryInterface.describeTable('waiters');
    if (!waitersDesc.user_id) {
      await queryInterface.sequelize.query(
        'ALTER TABLE `waiters` ADD COLUMN `user_id` CHAR(36) CHARACTER SET utf8mb4 COLLATE utf8mb4_bin NULL, ADD CONSTRAINT `fk_waiters_user` FOREIGN KEY (`user_id`) REFERENCES `users` (`id`) ON DELETE SET NULL;',
      );
    }

    const kitchenDesc = await queryInterface.describeTable('kitchen_staff');
    if (!kitchenDesc.user_id) {
      await queryInterface.sequelize.query(
        'ALTER TABLE `kitchen_staff` ADD COLUMN `user_id` CHAR(36) CHARACTER SET utf8mb4 COLLATE utf8mb4_bin NULL, ADD CONSTRAINT `fk_kitchen_staff_user` FOREIGN KEY (`user_id`) REFERENCES `users` (`id`) ON DELETE SET NULL;',
      );
    }

    const tablesDesc = await queryInterface.describeTable('tables');
    if (!tablesDesc.default_waiter_id) {
      await queryInterface.sequelize.query(
        'ALTER TABLE `tables` ADD COLUMN `default_waiter_id` CHAR(36) CHARACTER SET utf8mb4 COLLATE utf8mb4_bin NULL, ADD CONSTRAINT `fk_tables_default_waiter` FOREIGN KEY (`default_waiter_id`) REFERENCES `waiters` (`id`) ON DELETE SET NULL;',
      );
    }

    const productsDesc = await queryInterface.describeTable('products');
    if (!productsDesc.name_local) {
      await queryInterface.addColumn('products', 'name_local', {
        type: Sequelize.STRING(150),
        allowNull: true,
      });
    }

    const ordersDesc = await queryInterface.describeTable('orders');
    if (!ordersDesc.is_takeaway) {
      await queryInterface.addColumn('orders', 'is_takeaway', {
        type: Sequelize.BOOLEAN,
        allowNull: false,
        defaultValue: false,
      });
    }
    if (!ordersDesc.payment_split) {
      await queryInterface.addColumn('orders', 'payment_split', {
        type: Sequelize.JSON,
        allowNull: true,
      });
    }
  },

  async down(queryInterface) {
    await queryInterface.removeColumn('orders', 'payment_split');
    await queryInterface.removeColumn('orders', 'is_takeaway');
    await queryInterface.removeColumn('products', 'name_local');
    await queryInterface.removeColumn('tables', 'default_waiter_id');
    await queryInterface.removeColumn('kitchen_staff', 'user_id');
    await queryInterface.removeColumn('waiters', 'user_id');
  },
};
