'use strict';

module.exports = {
  async up(queryInterface, Sequelize) {
    const orderItemsDesc = await queryInterface.describeTable('order_items');
    if (!orderItemsDesc.product_name_local) {
      await queryInterface.addColumn('order_items', 'product_name_local', {
        type: Sequelize.STRING(150),
        allowNull: true,
      });
    }

    const ordersDesc = await queryInterface.describeTable('orders');
    if (!ordersDesc.is_credit) {
      await queryInterface.addColumn('orders', 'is_credit', {
        type: Sequelize.BOOLEAN,
        allowNull: false,
        defaultValue: false,
      });
    }
    if (!ordersDesc.payment_method) {
      await queryInterface.addColumn('orders', 'payment_method', {
        type: Sequelize.STRING(30),
        allowNull: true,
      });
    }

    const tables = await queryInterface.showAllTables();
    const tableNames = tables.map((t) =>
      typeof t === 'string' ? t : Object.values(t)[0],
    );
    if (!tableNames.includes('khata_entries')) {
      await queryInterface.sequelize.query(`
        CREATE TABLE IF NOT EXISTS \`khata_entries\` (
          \`id\` CHAR(36) CHARACTER SET utf8mb4 COLLATE utf8mb4_bin NOT NULL,
          \`hotel_id\` CHAR(36) CHARACTER SET utf8mb4 COLLATE utf8mb4_bin NOT NULL,
          \`order_id\` CHAR(36) CHARACTER SET utf8mb4 COLLATE utf8mb4_bin NULL,
          \`customer_name\` VARCHAR(120) NOT NULL,
          \`customer_phone\` VARCHAR(20) NOT NULL,
          \`order_number\` VARCHAR(40) NULL,
          \`entry_type\` ENUM('DEBIT', 'CREDIT') NOT NULL,
          \`amount\` DECIMAL(10, 2) NOT NULL,
          \`payment_method\` VARCHAR(30) NULL,
          \`note\` VARCHAR(300) NULL,
          \`recorded_by_user_id\` CHAR(36) CHARACTER SET utf8mb4 COLLATE utf8mb4_bin NULL,
          \`created_at\` DATETIME NOT NULL DEFAULT NOW(),
          \`updated_at\` DATETIME NOT NULL DEFAULT NOW(),
          PRIMARY KEY (\`id\`),
          INDEX \`idx_khata_hotel_phone\` (\`hotel_id\`, \`customer_phone\`),
          INDEX \`idx_khata_hotel_created\` (\`hotel_id\`, \`created_at\`),
          CONSTRAINT \`fk_khata_hotel\` FOREIGN KEY (\`hotel_id\`) REFERENCES \`hotels\` (\`id\`) ON DELETE CASCADE,
          CONSTRAINT \`fk_khata_order\` FOREIGN KEY (\`order_id\`) REFERENCES \`orders\` (\`id\`) ON DELETE SET NULL
        ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
      `);
    }
  },

  async down(queryInterface) {
    await queryInterface.dropTable('khata_entries');
    await queryInterface.removeColumn('orders', 'payment_method');
    await queryInterface.removeColumn('orders', 'is_credit');
    await queryInterface.removeColumn('order_items', 'product_name_local');
  },
};
