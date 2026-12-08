'use strict';

/** @type {import('sequelize-cli').Migration} */
module.exports = {
  async up(queryInterface, Sequelize) {
    await queryInterface.createTable('products', {
      id: { type: Sequelize.UUID, defaultValue: Sequelize.UUIDV4, primaryKey: true, allowNull: false },
      hotel_id: {
        type: Sequelize.UUID,
        allowNull: false,
        references: { model: 'hotels', key: 'id' },
        onUpdate: 'CASCADE',
        onDelete: 'CASCADE',
      },
      category_id: {
        type: Sequelize.UUID,
        allowNull: false,
        references: { model: 'categories', key: 'id' },
        onUpdate: 'CASCADE',
        onDelete: 'RESTRICT',
      },
      name: { type: Sequelize.STRING(150), allowNull: false },
      description: { type: Sequelize.TEXT, allowNull: true },
      price: { type: Sequelize.DECIMAL(10, 2), allowNull: false },
      image_url: { type: Sequelize.STRING(512), allowNull: true },
      is_available: { type: Sequelize.BOOLEAN, allowNull: false, defaultValue: true },
      is_out_of_stock: { type: Sequelize.BOOLEAN, allowNull: false, defaultValue: false },
      preparation_time_mins: { type: Sequelize.INTEGER, allowNull: true },
      variants: { type: Sequelize.JSON, allowNull: false },
      addons: { type: Sequelize.JSON, allowNull: false },
      created_at: { type: Sequelize.DATE, allowNull: false, defaultValue: Sequelize.literal('CURRENT_TIMESTAMP') },
      updated_at: { type: Sequelize.DATE, allowNull: false, defaultValue: Sequelize.literal('CURRENT_TIMESTAMP') },
    });

    await queryInterface.addIndex('products', ['hotel_id'], { name: 'products_hotel_id_idx' });
    await queryInterface.addIndex('products', ['category_id'], { name: 'products_category_id_idx' });
    await queryInterface.addIndex('products', ['hotel_id', 'is_available'], { name: 'products_hotel_available_idx' });
  },

  async down(queryInterface) {
    await queryInterface.dropTable('products');
  },
};
