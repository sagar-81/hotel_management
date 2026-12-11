'use strict';

const argon2 = require('argon2');
const crypto = require('crypto');

/** @type {import('sequelize-cli').Migration} */
module.exports = {
  async up(queryInterface) {
    const now = new Date();
    const defaultPasswordHash = await argon2.hash('HotelFlow@123', {
      type: argon2.argon2id,
      memoryCost: 65536,
      timeCost: 3,
      parallelism: 4,
    });

    const adminId = crypto.randomUUID();
    const vendorOneId = crypto.randomUUID();
    const vendorTwoId = crypto.randomUUID();
    const customerId = crypto.randomUUID();

    const hotelOneId = crypto.randomUUID();
    const hotelTwoId = crypto.randomUUID();

    await queryInterface.bulkInsert('users', [
      {
        id: adminId,
        email: 'admin@hotelflow.local',
        password_hash: defaultPasswordHash,
        full_name: 'HotelFlow Platform Admin',
        phone: '+10000000001',
        role: 'ADMIN',
        is_active: true,
        created_at: now,
        updated_at: now,
      },
      {
        id: vendorOneId,
        email: 'vendor.grand@hotelflow.local',
        password_hash: defaultPasswordHash,
        full_name: 'Grand Horizon Manager',
        phone: '+10000000002',
        role: 'HOTEL_VENDOR',
        is_active: true,
        created_at: now,
        updated_at: now,
      },
      {
        id: vendorTwoId,
        email: 'vendor.bistro@hotelflow.local',
        password_hash: defaultPasswordHash,
        full_name: 'Seaside Bistro Manager',
        phone: '+10000000003',
        role: 'HOTEL_VENDOR',
        is_active: true,
        created_at: now,
        updated_at: now,
      },
      {
        id: customerId,
        email: 'customer@hotelflow.local',
        password_hash: defaultPasswordHash,
        full_name: 'Demo Customer',
        phone: '+10000000004',
        role: 'CUSTOMER',
        is_active: true,
        created_at: now,
        updated_at: now,
      },
    ]);

    await queryInterface.bulkInsert('hotels', [
      {
        id: hotelOneId,
        hotel_code: 'HF-GRAND1',
        name: 'Grand Horizon Hotel',
        slug: 'grand-horizon-hotel',
        owner_name: 'Grand Horizon Group',
        owner_email: 'owner@grandhorizon.local',
        email: 'contact@grandhorizon.local',
        phone: '+12125550101',
        address: '100 Skyline Blvd',
        city: 'New York',
        state: 'NY',
        country: 'USA',
        postal_code: '10001',
        category: 'Luxury Hotel',
        currency: 'INR',
        tax_rate: '8.88',
        status: 'ACTIVE',
        last_activity_at: now,
        created_at: now,
        updated_at: now,
      },
      {
        id: hotelTwoId,
        hotel_code: 'HF-SEASD1',
        name: 'Seaside Bistro & Inn',
        slug: 'seaside-bistro-inn',
        owner_name: 'Seaside Hospitality',
        owner_email: 'owner@seasidebistro.local',
        email: 'contact@seasidebistro.local',
        phone: '+13055550102',
        address: '42 Ocean Drive',
        city: 'Miami',
        state: 'FL',
        country: 'USA',
        postal_code: '33139',
        category: 'Boutique Inn & Restaurant',
        currency: 'INR',
        tax_rate: '7.00',
        status: 'ACTIVE',
        last_activity_at: now,
        created_at: now,
        updated_at: now,
      },
    ]);

    await queryInterface.bulkInsert('hotel_users', [
      {
        id: crypto.randomUUID(),
        hotel_id: hotelOneId,
        user_id: vendorOneId,
        is_primary_owner: true,
        is_active: true,
        created_at: now,
        updated_at: now,
      },
      {
        id: crypto.randomUUID(),
        hotel_id: hotelTwoId,
        user_id: vendorTwoId,
        is_primary_owner: true,
        is_active: true,
        created_at: now,
        updated_at: now,
      },
    ]);
  },

  async down(queryInterface) {
    await queryInterface.bulkDelete('hotel_users', null, {});
    await queryInterface.bulkDelete('hotels', null, {});
    await queryInterface.bulkDelete('users', null, {});
  },
};
