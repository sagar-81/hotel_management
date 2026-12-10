'use strict';

/** @type {import('sequelize-cli').Migration} */
module.exports = {
  async up(queryInterface, Sequelize) {
    await queryInterface.addColumn('products', 'meal_course', {
      type: Sequelize.ENUM('STARTER', 'MAIN_COURSE'),
      allowNull: false,
      defaultValue: 'MAIN_COURSE',
    });

    await queryInterface.addColumn('order_items', 'meal_course', {
      type: Sequelize.ENUM('STARTER', 'MAIN_COURSE'),
      allowNull: false,
      defaultValue: 'MAIN_COURSE',
    });
  },

  async down(queryInterface) {
    await queryInterface.removeColumn('order_items', 'meal_course');
    await queryInterface.removeColumn('products', 'meal_course');
  },
};
