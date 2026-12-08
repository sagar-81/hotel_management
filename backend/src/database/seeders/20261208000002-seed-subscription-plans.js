'use strict';

const crypto = require('crypto');

/** @type {import('sequelize-cli').Migration} */
module.exports = {
  async up(queryInterface) {
    const now = new Date();
    const freePlanId = crypto.randomUUID();
    const basicPlanId = crypto.randomUUID();
    const proPlanId = crypto.randomUUID();
    const enterprisePlanId = crypto.randomUUID();

    await queryInterface.bulkInsert('subscription_plans', [
      {
        id: freePlanId,
        name: 'Free Starter',
        code: 'FREE',
        description: 'Basic hotel profile, limited menu items, QR menu, basic order management',
        plan_type: 'FREE',
        monthly_price: '0.00',
        yearly_price: '0.00',
        trial_days: 0,
        duration_days: null,
        max_hotels: 1,
        max_menu_items: 20,
        max_staff_accounts: 1,
        max_tables: 5,
        features: JSON.stringify({
          qrMenu: true,
          orderManagement: true,
          customerManagement: false,
          basicAnalytics: true,
          advancedAnalytics: false,
          staffAccounts: false,
          prioritySupport: false,
        }),
        is_active: true,
        created_at: now,
        updated_at: now,
      },
      {
        id: basicPlanId,
        name: 'Basic Plan',
        code: 'BASIC',
        description: 'Higher menu limits, order management, customer management, basic analytics',
        plan_type: 'PAID',
        monthly_price: '29.00',
        yearly_price: '290.00',
        trial_days: 14,
        duration_days: 30,
        max_hotels: 1,
        max_menu_items: 100,
        max_staff_accounts: 5,
        max_tables: 20,
        features: JSON.stringify({
          qrMenu: true,
          orderManagement: true,
          customerManagement: true,
          basicAnalytics: true,
          advancedAnalytics: false,
          staffAccounts: true,
          prioritySupport: false,
        }),
        is_active: true,
        created_at: now,
        updated_at: now,
      },
      {
        id: proPlanId,
        name: 'Pro Plan',
        code: 'PRO',
        description: 'Advanced analytics, multiple tables, staff accounts, advanced reports',
        plan_type: 'PAID',
        monthly_price: '79.00',
        yearly_price: '790.00',
        trial_days: 14,
        duration_days: 30,
        max_hotels: 3,
        max_menu_items: 500,
        max_staff_accounts: 20,
        max_tables: 75,
        features: JSON.stringify({
          qrMenu: true,
          orderManagement: true,
          customerManagement: true,
          basicAnalytics: true,
          advancedAnalytics: true,
          staffAccounts: true,
          prioritySupport: false,
        }),
        is_active: true,
        created_at: now,
        updated_at: now,
      },
      {
        id: enterprisePlanId,
        name: 'Enterprise Plan',
        code: 'ENTERPRISE',
        description: 'Highest limits, advanced reports, priority support, configurable features',
        plan_type: 'PAID',
        monthly_price: '199.00',
        yearly_price: '1990.00',
        trial_days: 30,
        duration_days: 30,
        max_hotels: 25,
        max_menu_items: 5000,
        max_staff_accounts: 100,
        max_tables: 500,
        features: JSON.stringify({
          qrMenu: true,
          orderManagement: true,
          customerManagement: true,
          basicAnalytics: true,
          advancedAnalytics: true,
          staffAccounts: true,
          prioritySupport: true,
        }),
        is_active: true,
        created_at: now,
        updated_at: now,
      },
    ]);
  },

  async down(queryInterface) {
    await queryInterface.bulkDelete('subscription_plans', null, {});
  },
};
