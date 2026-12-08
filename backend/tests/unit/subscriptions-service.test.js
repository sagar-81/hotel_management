const {
  BillingCycle,
  PlanType,
  SubscriptionHistoryAction,
  SubscriptionStatus,
  SubscriptionType,
} = require('../../src/core/constants/roles');
const { ConflictError } = require('../../src/core/errors/AppError');
const { Hotel, sequelize } = require('../../src/database/models');
const {
  SubscriptionsService,
} = require('../../src/modules/subscriptions/services/subscriptions.service');

describe('SubscriptionsService Unit Tests', () => {
  it('creates a subscription plan and rejects duplicate codes', async () => {
    const mockRepo = {
      findPlanByCode: vi
        .fn()
        .mockResolvedValueOnce(null)
        .mockResolvedValueOnce({ id: 'plan-1', code: 'PRO' }),
      createPlan: vi.fn().mockResolvedValue({
        id: 'plan-1',
        name: 'Pro Plan',
        code: 'PRO',
        planType: PlanType.PAID,
        monthlyPrice: '79.00',
        yearlyPrice: '790.00',
        trialDays: 14,
        maxHotels: 3,
        maxMenuItems: 500,
        maxStaffAccounts: 20,
        maxTables: 75,
        features: { analytics: true },
        isActive: true,
      }),
    };

    const service = new SubscriptionsService(mockRepo);
    const created = await service.createPlan({
      name: 'Pro Plan',
      code: 'PRO',
      planType: PlanType.PAID,
      monthlyPrice: '79.00',
      yearlyPrice: '790.00',
    });

    expect(created.code).toBe('PRO');
    expect(created.monthlyPrice).toBe('79.00');

    await expect(
      service.createPlan({
        name: 'Pro Plan Duplicate',
        code: 'PRO',
        planType: PlanType.PAID,
      }),
    ).rejects.toThrow(ConflictError);
  });

  it('grants a permanent free subscription and records history without deleting past records', async () => {
    vi.spyOn(sequelize, 'transaction').mockImplementation(async (fn) => fn({}));
    vi.spyOn(Hotel, 'findByPk').mockResolvedValue({ id: 'hotel-1' });

    const freePlan = {
      id: 'plan-free',
      name: 'Free Starter',
      code: 'FREE',
      planType: PlanType.FREE,
      monthlyPrice: '0.00',
      yearlyPrice: '0.00',
      isActive: true,
      archivedAt: null,
    };

    const mockRepo = {
      findPlanById: vi.fn().mockResolvedValue(freePlan),
      findCurrentHotelSubscription: vi.fn().mockResolvedValue(null),
      createSubscription: vi.fn().mockImplementation(async (data) => ({
        id: 'sub-1',
        ...data,
      })),
      createHistoryEntry: vi.fn().mockResolvedValue({ id: 'hist-1' }),
    };

    const service = new SubscriptionsService(mockRepo);
    const sub = await service.assignOrChangeHotelSubscription(
      'hotel-1',
      {
        planId: 'plan-free',
        billingCycle: BillingCycle.LIFETIME,
        isPermanent: true,
      },
      'admin-1',
    );

    expect(sub.subscriptionType).toBe(SubscriptionType.FREE);
    expect(sub.isPermanent).toBe(true);
    expect(sub.expiresAt).toBeNull();
    expect(sub.priceAmount).toBe('0.00');
    expect(mockRepo.createHistoryEntry).toHaveBeenCalledWith(
      expect.objectContaining({
        hotelId: 'hotel-1',
        action: SubscriptionHistoryAction.FREE_GRANTED,
      }),
      expect.anything(),
    );
  });

  it('upgrades a hotel subscription, cancels the previous one, and logs UPGRADED', async () => {
    vi.spyOn(sequelize, 'transaction').mockImplementation(async (fn) => fn({}));
    vi.spyOn(Hotel, 'findByPk').mockResolvedValue({ id: 'hotel-1' });

    const proPlan = {
      id: 'plan-pro',
      name: 'Pro Plan',
      code: 'PRO',
      planType: PlanType.PAID,
      monthlyPrice: '79.00',
      yearlyPrice: '790.00',
      durationDays: 30,
      isActive: true,
      archivedAt: null,
    };

    const previousSub = {
      id: 'sub-old',
      planId: 'plan-free',
      expiresAt: null,
      plan: { monthlyPrice: '0.00' },
      update: vi.fn().mockResolvedValue({}),
    };

    const mockRepo = {
      findPlanById: vi.fn().mockResolvedValue(proPlan),
      findCurrentHotelSubscription: vi.fn().mockResolvedValue(previousSub),
      updateSubscription: vi.fn().mockResolvedValue(previousSub),
      createSubscription: vi.fn().mockImplementation(async (data) => ({
        id: 'sub-new',
        ...data,
      })),
      createHistoryEntry: vi.fn().mockResolvedValue({ id: 'hist-2' }),
    };

    const service = new SubscriptionsService(mockRepo);
    const upgraded = await service.assignOrChangeHotelSubscription(
      'hotel-1',
      {
        planId: 'plan-pro',
        billingCycle: BillingCycle.MONTHLY,
        isPermanent: false,
      },
      'admin-1',
    );

    expect(upgraded.status).toBe(SubscriptionStatus.ACTIVE);
    expect(upgraded.priceAmount).toBe('79.00');
    expect(mockRepo.updateSubscription).toHaveBeenCalledWith(
      previousSub,
      expect.objectContaining({ status: SubscriptionStatus.CANCELLED }),
      expect.anything(),
    );
    expect(mockRepo.createHistoryEntry).toHaveBeenCalledWith(
      expect.objectContaining({
        action: SubscriptionHistoryAction.UPGRADED,
        fromPlanId: 'plan-free',
        toPlanId: 'plan-pro',
      }),
      expect.anything(),
    );
  });
});
