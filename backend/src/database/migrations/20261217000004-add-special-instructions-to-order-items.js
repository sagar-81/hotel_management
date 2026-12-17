'use strict';

module.exports = {
  async up(queryInterface, Sequelize) {
    const desc = await queryInterface.describeTable('order_items');
    if (!desc.special_instructions) {
      await queryInterface.addColumn('order_items', 'special_instructions', {
        type: Sequelize.STRING(300),
        allowNull: true,
      });
    }
  },

  async down(queryInterface) {
    const desc = await queryInterface.describeTable('order_items');
    if (desc.special_instructions) {
      await queryInterface.removeColumn('order_items', 'special_instructions');
    }
  },
};
