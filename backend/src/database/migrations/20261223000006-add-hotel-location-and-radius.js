'use strict';

module.exports = {
  async up(queryInterface, Sequelize) {
    const table = await queryInterface.describeTable('hotels');
    if (!table.latitude) {
      await queryInterface.addColumn('hotels', 'latitude', {
        type: Sequelize.DECIMAL(10, 7),
        allowNull: true,
      });
    }
    if (!table.longitude) {
      await queryInterface.addColumn('hotels', 'longitude', {
        type: Sequelize.DECIMAL(10, 7),
        allowNull: true,
      });
    }
    if (!table.order_radius_meters) {
      await queryInterface.addColumn('hotels', 'order_radius_meters', {
        type: Sequelize.INTEGER,
        allowNull: false,
        defaultValue: 200,
      });
    }
    if (!table.require_customer_location) {
      await queryInterface.addColumn('hotels', 'require_customer_location', {
        type: Sequelize.BOOLEAN,
        allowNull: false,
        defaultValue: false,
      });
    }
  },

  async down(queryInterface) {
    const table = await queryInterface.describeTable('hotels');
    if (table.require_customer_location) {
      await queryInterface.removeColumn('hotels', 'require_customer_location');
    }
    if (table.order_radius_meters) {
      await queryInterface.removeColumn('hotels', 'order_radius_meters');
    }
    if (table.longitude) {
      await queryInterface.removeColumn('hotels', 'longitude');
    }
    if (table.latitude) {
      await queryInterface.removeColumn('hotels', 'latitude');
    }
  },
};
