'use strict';

/** @type {import('sequelize-cli').Migration} */
module.exports = {
  async up(queryInterface, Sequelize) {
    await queryInterface.addColumn('hotels', 'payment_mode', {
      type: Sequelize.ENUM('DIRECT_UPI', 'RAZORPAY'),
      allowNull: false,
      defaultValue: 'DIRECT_UPI',
    });
  },

  async down(queryInterface) {
    await queryInterface.removeColumn('hotels', 'payment_mode');
  },
};
