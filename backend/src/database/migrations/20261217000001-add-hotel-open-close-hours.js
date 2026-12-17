'use strict';

module.exports = {
  async up(queryInterface, Sequelize) {
    const table = await queryInterface.describeTable('hotels');
    if (!table.open_time) {
      await queryInterface.addColumn('hotels', 'open_time', {
        type: Sequelize.STRING(5),
        allowNull: true,
      });
    }
    if (!table.close_time) {
      await queryInterface.addColumn('hotels', 'close_time', {
        type: Sequelize.STRING(5),
        allowNull: true,
      });
    }
    if (!table.closing_alert_minutes) {
      await queryInterface.addColumn('hotels', 'closing_alert_minutes', {
        type: Sequelize.INTEGER,
        allowNull: false,
        defaultValue: 30,
      });
    }
    if (!table.last_order_cutoff_minutes) {
      await queryInterface.addColumn('hotels', 'last_order_cutoff_minutes', {
        type: Sequelize.INTEGER,
        allowNull: false,
        defaultValue: 0,
      });
    }
  },

  async down(queryInterface) {
    const table = await queryInterface.describeTable('hotels');
    if (table.last_order_cutoff_minutes) {
      await queryInterface.removeColumn('hotels', 'last_order_cutoff_minutes');
    }
    if (table.closing_alert_minutes) {
      await queryInterface.removeColumn('hotels', 'closing_alert_minutes');
    }
    if (table.close_time) {
      await queryInterface.removeColumn('hotels', 'close_time');
    }
    if (table.open_time) {
      await queryInterface.removeColumn('hotels', 'open_time');
    }
  },
};
