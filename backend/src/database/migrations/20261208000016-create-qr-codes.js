'use strict';

/** @type {import('sequelize-cli').Migration} */
module.exports = {
  async up(queryInterface, Sequelize) {
    await queryInterface.createTable('qr_codes', {
      id: { type: Sequelize.UUID, defaultValue: Sequelize.UUIDV4, primaryKey: true, allowNull: false },
      hotel_id: {
        type: Sequelize.UUID,
        allowNull: false,
        references: { model: 'hotels', key: 'id' },
        onUpdate: 'CASCADE',
        onDelete: 'CASCADE',
      },
      table_id: {
        type: Sequelize.UUID,
        allowNull: false,
        references: { model: 'tables', key: 'id' },
        onUpdate: 'CASCADE',
        onDelete: 'CASCADE',
      },
      public_token: { type: Sequelize.STRING(64), allowNull: false, unique: true },
      is_active: { type: Sequelize.BOOLEAN, allowNull: false, defaultValue: true },
      created_at: { type: Sequelize.DATE, allowNull: false, defaultValue: Sequelize.literal('CURRENT_TIMESTAMP') },
      updated_at: { type: Sequelize.DATE, allowNull: false, defaultValue: Sequelize.literal('CURRENT_TIMESTAMP') },
    });

    await queryInterface.addIndex('qr_codes', ['public_token'], {
      unique: true,
      name: 'qr_codes_public_token_unique_idx',
    });
    await queryInterface.addIndex('qr_codes', ['hotel_id'], { name: 'qr_codes_hotel_id_idx' });
    await queryInterface.addIndex('qr_codes', ['table_id'], { name: 'qr_codes_table_id_idx' });
  },

  async down(queryInterface) {
    await queryInterface.dropTable('qr_codes');
  },
};
