'use strict';

/** @type {import('sequelize-cli').Migration} */
module.exports = {
  async up(queryInterface, Sequelize) {
    await queryInterface.addColumn('orders', 'customer_name', {
      type: Sequelize.STRING(120),
      allowNull: true,
    });
    await queryInterface.addColumn('orders', 'customer_phone', {
      type: Sequelize.STRING(30),
      allowNull: true,
    });
    await queryInterface.addIndex('orders', ['customer_phone'], {
      name: 'orders_customer_phone_idx',
    });
  },

  async down(queryInterface) {
    await queryInterface.removeIndex('orders', 'orders_customer_phone_idx');
    await queryInterface.removeColumn('orders', 'customer_phone');
    await queryInterface.removeColumn('orders', 'customer_name');
  },
};
