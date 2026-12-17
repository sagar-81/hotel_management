'use strict';

module.exports = {
  async up(queryInterface, Sequelize) {
    const waitersDesc = await queryInterface.describeTable('waiters');
    if (!waitersDesc.is_online) {
      await queryInterface.addColumn('waiters', 'is_online', {
        type: Sequelize.BOOLEAN,
        allowNull: false,
        defaultValue: true,
      });
    }
  },

  async down(queryInterface) {
    const waitersDesc = await queryInterface.describeTable('waiters');
    if (waitersDesc.is_online) {
      await queryInterface.removeColumn('waiters', 'is_online');
    }
  },
};
