'use strict';

module.exports = {
  async up(queryInterface, Sequelize) {
    const table = await queryInterface.describeTable('orders');
    if (!table.estimated_prep_minutes) {
      await queryInterface.addColumn('orders', 'estimated_prep_minutes', {
        type: Sequelize.INTEGER,
        allowNull: false,
        defaultValue: 10,
      });
    }
    if (!table.extra_prep_minutes) {
      await queryInterface.addColumn('orders', 'extra_prep_minutes', {
        type: Sequelize.INTEGER,
        allowNull: false,
        defaultValue: 0,
      });
    }
    if (!table.estimated_ready_at) {
      await queryInterface.addColumn('orders', 'estimated_ready_at', {
        type: Sequelize.DATE,
        allowNull: true,
      });
    }
  },

  async down(queryInterface) {
    const table = await queryInterface.describeTable('orders');
    if (table.estimated_ready_at) {
      await queryInterface.removeColumn('orders', 'estimated_ready_at');
    }
    if (table.extra_prep_minutes) {
      await queryInterface.removeColumn('orders', 'extra_prep_minutes');
    }
    if (table.estimated_prep_minutes) {
      await queryInterface.removeColumn('orders', 'estimated_prep_minutes');
    }
  },
};
