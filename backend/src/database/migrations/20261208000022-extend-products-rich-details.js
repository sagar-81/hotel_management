'use strict';

/** @type {import('sequelize-cli').Migration} */
module.exports = {
  async up(queryInterface, Sequelize) {
    await queryInterface.addColumn('products', 'dietary_type', {
      type: Sequelize.ENUM('VEG', 'NON_VEG', 'EGG', 'VEGAN'),
      allowNull: false,
      defaultValue: 'VEG',
    });
    await queryInterface.addColumn('products', 'spice_level', {
      type: Sequelize.ENUM('MILD', 'MEDIUM', 'SPICY'),
      allowNull: true,
    });
    await queryInterface.addColumn('products', 'preparation_video_url', {
      type: Sequelize.STRING(512),
      allowNull: true,
    });
    await queryInterface.addColumn('products', 'ingredients', {
      type: Sequelize.JSON,
      allowNull: false,
    });
    await queryInterface.addColumn('products', 'show_ingredients', {
      type: Sequelize.BOOLEAN,
      allowNull: false,
      defaultValue: true,
    });
    await queryInterface.addColumn('products', 'show_video', {
      type: Sequelize.BOOLEAN,
      allowNull: false,
      defaultValue: true,
    });
    await queryInterface.addColumn('products', 'show_ratings', {
      type: Sequelize.BOOLEAN,
      allowNull: false,
      defaultValue: true,
    });
    await queryInterface.addColumn('products', 'average_rating', {
      type: Sequelize.DECIMAL(3, 2),
      allowNull: false,
      defaultValue: 0.0,
    });
    await queryInterface.addColumn('products', 'rating_count', {
      type: Sequelize.INTEGER,
      allowNull: false,
      defaultValue: 0,
    });

    await queryInterface.addIndex('products', ['hotel_id', 'dietary_type'], {
      name: 'products_hotel_dietary_type_idx',
    });
  },

  async down(queryInterface) {
    await queryInterface.removeIndex('products', 'products_hotel_dietary_type_idx');
    const cols = [
      'rating_count',
      'average_rating',
      'show_ratings',
      'show_video',
      'show_ingredients',
      'ingredients',
      'preparation_video_url',
      'spice_level',
      'dietary_type',
    ];
    for (const col of cols) {
      await queryInterface.removeColumn('products', col);
    }
  },
};
