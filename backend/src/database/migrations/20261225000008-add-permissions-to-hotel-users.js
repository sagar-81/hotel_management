'use strict';

module.exports = {
  async up(queryInterface, Sequelize) {
    const table = await queryInterface.describeTable('hotel_users');
    if (!table.permissions) {
      await queryInterface.addColumn('hotel_users', 'permissions', {
        type: Sequelize.JSON,
        allowNull: true,
      });
    }
  },

  async down(queryInterface) {
    const table = await queryInterface.describeTable('hotel_users');
    if (table.permissions) {
      await queryInterface.removeColumn('hotel_users', 'permissions');
    }
  },
};
