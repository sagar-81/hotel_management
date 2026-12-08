'use strict';

/** @type {import('sequelize-cli').Migration} */
module.exports = {
  async up(queryInterface, Sequelize) {
    await queryInterface.createTable('tables', {
      id: { type: Sequelize.UUID, defaultValue: Sequelize.UUIDV4, primaryKey: true, allowNull: false },
      hotel_id: {
        type: Sequelize.UUID,
        allowNull: false,
        references: { model: 'hotels', key: 'id' },
        onUpdate: 'CASCADE',
        onDelete: 'CASCADE',
      },
      table_number: { type: Sequelize.STRING(30), allowNull: false },
      capacity: { type: Sequelize.INTEGER, allowNull: false, defaultValue: 4 },
      is_active: { type: Sequelize.BOOLEAN, allowNull: false, defaultValue: true },
      created_at: { type: Sequelize.DATE, allowNull: false, defaultValue: Sequelize.literal('CURRENT_TIMESTAMP') },
      updated_at: { type: Sequelize.DATE, allowNull: false, defaultValue: Sequelize.literal('CURRENT_TIMESTAMP') },
    });

    await queryInterface.addIndex('tables', ['hotel_id', 'table_number'], {
      unique: true,
      name: 'tables_hotel_table_number_unique_idx',
    });
    await queryInterface.addIndex('tables', ['hotel_id'], { name: 'tables_hotel_id_idx' });
  },

  async down(queryInterface) {
    await queryInterface.dropTable('tables');
  },
};
