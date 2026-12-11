'use strict';

/** @type {import('sequelize-cli').Migration} */
module.exports = {
  async up(queryInterface, Sequelize) {
    const table = await queryInterface.describeTable('products');
    if (!table.images) {
      await queryInterface.addColumn('products', 'images', {
        type: Sequelize.JSON,
        allowNull: true,
        after: 'image_url',
      });
    }
  },

  async down(queryInterface) {
    const table = await queryInterface.describeTable('products');
    if (table.images) {
      await queryInterface.removeColumn('products', 'images');
    }
  },
};
