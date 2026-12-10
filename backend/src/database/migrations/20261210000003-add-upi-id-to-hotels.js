'use strict';

/** @type {import('sequelize-cli').Migration} */
module.exports = {
  async up(queryInterface, Sequelize) {
    await queryInterface.addColumn('hotels', 'upi_id', {
      type: Sequelize.STRING(120),
      allowNull: true,
    });
    await queryInterface.addColumn('hotels', 'upi_payee_name', {
      type: Sequelize.STRING(150),
      allowNull: true,
    });
  },

  async down(queryInterface) {
    await queryInterface.removeColumn('hotels', 'upi_payee_name');
    await queryInterface.removeColumn('hotels', 'upi_id');
  },
};
