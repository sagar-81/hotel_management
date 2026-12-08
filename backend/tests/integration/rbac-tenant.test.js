const request = require('supertest');
const { createApp } = require('../../src/app');
const { HotelStatus, UserRole } = require('../../src/core/constants/roles');
const { signAccessToken } = require('../../src/core/utils/jwt');
const { hotelsRepository } = require('../../src/modules/hotels/repositories/hotels.repository');
const { adminService } = require('../../src/modules/admin/services/admin.service');
const { subscriptionsService } = require('../../src/modules/subscriptions/services/subscriptions.service');

const HOTEL_A_ID = 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa';
const HOTEL_B_ID = 'bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb';

const adminToken = signAccessToken({
  sub: '11111111-1111-4111-8111-111111111111',
  email: 'admin@hotelflow.local',
  role: UserRole.ADMIN,
  hotelId: null,
});

const vendorAToken = signAccessToken({
  sub: '22222222-2222-4222-8222-222222222222',
  email: 'vendor.a@hotelflow.local',
  role: UserRole.HOTEL_VENDOR,
  hotelId: HOTEL_A_ID,
});

const customerToken = signAccessToken({
  sub: '33333333-3333-4333-8333-333333333333',
  email: 'customer@hotelflow.local',
  role: UserRole.CUSTOMER,
  hotelId: null,
});

describe('RBAC, Tenant Isolation & API Standards Integration Tests', () => {
  const app = createApp();

  beforeEach(() => {
    vi.restoreAllMocks();
  });

  it('serves OpenAPI Swagger JSON specification at /docs.json', async () => {
    const res = await request(app).get('/docs.json');

    expect(res.status).toBe(200);
    expect(res.body.openapi).toBe('3.0.3');
    expect(res.body.info.title).toBe('HotelFlow API');
  });

  it('returns standardized 422 validation error for invalid login payload', async () => {
    const res = await request(app)
      .post('/api/v1/auth/admin/login')
      .send({ email: 'not-an-email', password: '' });

    expect(res.status).toBe(422);
    expect(res.body.success).toBe(false);
    expect(res.body.message).toBe('Validation failed');
    expect(Array.isArray(res.body.errors)).toBe(true);
    expect(res.body.errors.length).toBeGreaterThan(0);
  });

  it('rejects unauthenticated access to protected routes with 401', async () => {
    const res = await request(app).get('/api/v1/admin/dashboard');

    expect(res.status).toBe(401);
    expect(res.body.success).toBe(false);
  });

  it('enforces RBAC: rejects CUSTOMER and HOTEL_VENDOR from admin routes with 403', async () => {
    const customerRes = await request(app)
      .get('/api/v1/admin/dashboard')
      .set('Authorization', `Bearer ${customerToken}`);

    expect(customerRes.status).toBe(403);
    expect(customerRes.body.success).toBe(false);

    const vendorRes = await request(app)
      .get('/api/v1/admin/dashboard')
      .set('Authorization', `Bearer ${vendorAToken}`);

    expect(vendorRes.status).toBe(403);
    expect(vendorRes.body.success).toBe(false);
  });

  it('allows ADMIN to access admin dashboard', async () => {
    vi.spyOn(adminService, 'getDashboardSummary').mockResolvedValue({
      period: { range: 'last_30_days', from: new Date(), to: new Date() },
      hotels: { total: 2, enabledActive: 2 },
      subscriptions: { total: 2, active: 2 },
      activity: { activeHotelsInPeriod: 2 },
      graphs: { subscriptionPlanDistribution: [], dailyHotelRegistrations: [] },
    });

    const res = await request(app)
      .get('/api/v1/admin/dashboard?range=last_30_days')
      .set('Authorization', `Bearer ${adminToken}`);

    expect(res.status).toBe(200);
    expect(res.body.success).toBe(true);
    expect(res.body.data.hotels.total).toBe(2);
  });

  it('enforces ADMIN-only access on subscription plans and validates payloads', async () => {
    const vendorRes = await request(app)
      .get('/api/v1/admin/subscriptions/plans')
      .set('Authorization', `Bearer ${vendorAToken}`);
    expect(vendorRes.status).toBe(403);

    const invalidPlanRes = await request(app)
      .post('/api/v1/admin/subscriptions/plans')
      .set('Authorization', `Bearer ${adminToken}`)
      .send({ name: 'A', code: 'invalid code' });
    expect(invalidPlanRes.status).toBe(422);

    vi.spyOn(subscriptionsService, 'createPlan').mockResolvedValue({
      id: '44444444-4444-4444-8444-444444444444',
      name: 'Pro Plan',
      code: 'PRO',
      planType: 'PAID',
      monthlyPrice: '79.00',
    });

    const createRes = await request(app)
      .post('/api/v1/admin/subscriptions/plans')
      .set('Authorization', `Bearer ${adminToken}`)
      .send({
        name: 'Pro Plan',
        code: 'PRO',
        planType: 'PAID',
        monthlyPrice: '79.00',
        yearlyPrice: '790.00',
      });
    expect(createRes.status).toBe(201);
    expect(createRes.body.data.code).toBe('PRO');
  });

  it('enforces tenant isolation: vendor A can access Hotel A but is blocked from Hotel B', async () => {
    const mockHotelA = {
      id: HOTEL_A_ID,
      name: 'Hotel A',
      slug: 'hotel-a',
      email: 'a@hotelflow.local',
      phone: null,
      address: null,
      currency: 'USD',
      taxRate: '8.00',
      status: HotelStatus.ACTIVE,
      createdAt: new Date(),
      updatedAt: new Date(),
    };

    vi.spyOn(hotelsRepository, 'findById').mockImplementation(async (id) => {
      if (id === HOTEL_A_ID) return mockHotelA;
      return null;
    });

    const ownHotelRes = await request(app)
      .get(`/api/v1/vendor/hotels/${HOTEL_A_ID}`)
      .set('Authorization', `Bearer ${vendorAToken}`);

    expect(ownHotelRes.status).toBe(200);
    expect(ownHotelRes.body.success).toBe(true);
    expect(ownHotelRes.body.data.id).toBe(HOTEL_A_ID);

    const crossTenantRes = await request(app)
      .get(`/api/v1/vendor/hotels/${HOTEL_B_ID}`)
      .set('Authorization', `Bearer ${vendorAToken}`);

    expect(crossTenantRes.status).toBe(403);
    expect(crossTenantRes.body.success).toBe(false);
    expect(crossTenantRes.body.message).toContain('Cross-tenant access denied');
  });

  it('enforces tenant isolation via X-Hotel-Id header', async () => {
    const crossTenantHeaderRes = await request(app)
      .get('/api/v1/vendor/dashboard')
      .set('Authorization', `Bearer ${vendorAToken}`)
      .set('X-Hotel-Id', HOTEL_B_ID);

    expect(crossTenantHeaderRes.status).toBe(403);
    expect(crossTenantHeaderRes.body.success).toBe(false);
  });

  it('allows ADMIN to access any hotel via vendor scoped endpoint', async () => {
    const mockHotelB = {
      id: HOTEL_B_ID,
      name: 'Hotel B',
      slug: 'hotel-b',
      email: 'b@hotelflow.local',
      phone: null,
      address: null,
      currency: 'USD',
      taxRate: '7.00',
      status: HotelStatus.ACTIVE,
      createdAt: new Date(),
      updatedAt: new Date(),
    };

    vi.spyOn(hotelsRepository, 'findById').mockResolvedValue(mockHotelB);

    const res = await request(app)
      .get(`/api/v1/vendor/hotels/${HOTEL_B_ID}`)
      .set('Authorization', `Bearer ${adminToken}`);

    expect(res.status).toBe(200);
    expect(res.body.data.id).toBe(HOTEL_B_ID);
  });
});
