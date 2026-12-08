'use strict';

/** @type {import('sequelize-cli').Migration} */
module.exports = {
  async up(queryInterface, Sequelize) {
    await queryInterface.addColumn('hotels', 'hotel_code', {
      type: Sequelize.STRING(32),
      allowNull: true,
    });

    await queryInterface.sequelize.query(
      `UPDATE hotels SET hotel_code = CONCAT('HF-', UPPER(SUBSTRING(REPLACE(id, '-', ''), 1, 6))) WHERE hotel_code IS NULL;`,
    );

    await queryInterface.changeColumn('hotels', 'hotel_code', {
      type: Sequelize.STRING(32),
      allowNull: false,
      unique: true,
    });

    await queryInterface.addIndex('hotels', ['hotel_code'], {
      unique: true,
      name: 'hotels_hotel_code_unique_idx',
    });

    const columns = [
      ['owner_name', { type: Sequelize.STRING(150), allowNull: true }],
      ['owner_email', { type: Sequelize.STRING(255), allowNull: true }],
      ['owner_mobile', { type: Sequelize.STRING(30), allowNull: true }],
      ['city', { type: Sequelize.STRING(100), allowNull: true }],
      ['state', { type: Sequelize.STRING(100), allowNull: true }],
      ['country', { type: Sequelize.STRING(100), allowNull: true }],
      ['postal_code', { type: Sequelize.STRING(20), allowNull: true }],
      ['logo_url', { type: Sequelize.STRING(512), allowNull: true }],
      ['cover_image_url', { type: Sequelize.STRING(512), allowNull: true }],
      ['category', { type: Sequelize.STRING(80), allowNull: true }],
      ['last_activity_at', { type: Sequelize.DATE, allowNull: true }],
      ['archived_at', { type: Sequelize.DATE, allowNull: true }],
    ];

    for (const [name, definition] of columns) {
      await queryInterface.addColumn('hotels', name, definition);
    }

    await queryInterface.changeColumn('hotels', 'status', {
      type: Sequelize.ENUM('PENDING', 'ACTIVE', 'INACTIVE', 'SUSPENDED'),
      allowNull: false,
      defaultValue: 'ACTIVE',
    });

    await queryInterface.addIndex('hotels', ['last_activity_at'], {
      name: 'hotels_last_activity_at_idx',
    });
    await queryInterface.addIndex('hotels', ['archived_at'], {
      name: 'hotels_archived_at_idx',
    });
  },

  async down(queryInterface, Sequelize) {
    await queryInterface.removeIndex('hotels', 'hotels_archived_at_idx');
    await queryInterface.removeIndex('hotels', 'hotels_last_activity_at_idx');
    await queryInterface.removeIndex('hotels', 'hotels_hotel_code_unique_idx');

    await queryInterface.changeColumn('hotels', 'status', {
      type: Sequelize.ENUM('PENDING', 'ACTIVE', 'SUSPENDED'),
      allowNull: false,
      defaultValue: 'ACTIVE',
    });

    const cols = [
      'archived_at',
      'last_activity_at',
      'category',
      'cover_image_url',
      'logo_url',
      'postal_code',
      'country',
      'state',
      'city',
      'owner_mobile',
      'owner_email',
      'owner_name',
      'hotel_code',
    ];

    for (const col of cols) {
      await queryInterface.removeColumn('hotels', col);
    }
  },
};
