'use strict';

/** @type {import('sequelize-cli').Migration} */
module.exports = {
  async up(queryInterface, Sequelize) {
    await queryInterface.addColumn('hotels', 'terms_and_conditions', {
      type: Sequelize.TEXT,
      allowNull: true,
    });
    await queryInterface.addColumn('hotels', 'privacy_policy', {
      type: Sequelize.TEXT,
      allowNull: true,
    });
  },

  async down(queryInterface) {
    await queryInterface.removeColumn('hotels', 'privacy_policy');
    await queryInterface.removeColumn('hotels', 'terms_and_conditions');
  },
};
