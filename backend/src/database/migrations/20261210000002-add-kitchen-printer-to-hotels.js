'use strict';

/** @type {import('sequelize-cli').Migration} */
module.exports = {
  async up(queryInterface, Sequelize) {
    await queryInterface.addColumn('hotels', 'kitchen_printer_ip', {
      type: Sequelize.STRING(64),
      allowNull: true,
    });
    await queryInterface.addColumn('hotels', 'kitchen_printer_port', {
      type: Sequelize.INTEGER,
      allowNull: false,
      defaultValue: 9100,
    });
    await queryInterface.addColumn('hotels', 'auto_print_kot', {
      type: Sequelize.BOOLEAN,
      allowNull: false,
      defaultValue: false,
    });
  },

  async down(queryInterface) {
    await queryInterface.removeColumn('hotels', 'auto_print_kot');
    await queryInterface.removeColumn('hotels', 'kitchen_printer_port');
    await queryInterface.removeColumn('hotels', 'kitchen_printer_ip');
  },
};
