const jwt = require('jsonwebtoken');
const {
  isValidOrderTransition,
  OrderStatus,
  UserRole,
} = require('../../src/core/constants/roles');
const {
  signAccessToken,
  signRefreshToken,
  verifyAccessToken,
  verifyRefreshToken,
} = require('../../src/core/utils/jwt');
const {
  hashPassword,
  hashToken,
  verifyPassword,
} = require('../../src/core/utils/password');

describe('Security & Domain Utilities', () => {
  it('hashes and verifies passwords with Argon2id', async () => {
    const plain = 'HotelFlow@2026!';
    const hash = await hashPassword(plain);

    expect(hash).not.toBe(plain);
    expect(hash.startsWith('$argon2id$')).toBe(true);
    expect(await verifyPassword(hash, plain)).toBe(true);
    expect(await verifyPassword(hash, 'wrong-password')).toBe(false);
  });

  it('produces deterministic SHA-256 hashes for tokens', () => {
    const token = 'sample-refresh-token';
    const h1 = hashToken(token);
    const h2 = hashToken(token);

    expect(h1).toBe(h2);
    expect(h1).toHaveLength(64);
    expect(h1).not.toBe(token);
  });

  it('signs and verifies access tokens with issuer and audience', () => {
    const token = signAccessToken({
      sub: '11111111-1111-4111-8111-111111111111',
      email: 'vendor@hotelflow.local',
      role: UserRole.HOTEL_VENDOR,
      hotelId: '22222222-2222-4222-8222-222222222222',
    });

    const decoded = verifyAccessToken(token);
    expect(decoded.sub).toBe('11111111-1111-4111-8111-111111111111');
    expect(decoded.role).toBe(UserRole.HOTEL_VENDOR);
    expect(decoded.hotelId).toBe('22222222-2222-4222-8222-222222222222');
  });

  it('rejects access tokens signed with wrong issuer or secret', () => {
    const badToken = jwt.sign(
      {
        sub: '11111111-1111-4111-8111-111111111111',
        role: UserRole.ADMIN,
        type: 'access',
      },
      process.env.JWT_ACCESS_SECRET,
      { issuer: 'wrong-issuer', audience: 'hotelflow-clients' },
    );

    expect(() => verifyAccessToken(badToken)).toThrow();
  });

  it('signs and verifies refresh tokens', () => {
    const token = signRefreshToken({
      sub: '11111111-1111-4111-8111-111111111111',
      jti: '33333333-3333-4333-8333-333333333333',
    });

    const decoded = verifyRefreshToken(token);
    expect(decoded.sub).toBe('11111111-1111-4111-8111-111111111111');
    expect(decoded.type).toBe('refresh');
  });

  it('enforces valid order status transitions', () => {
    expect(
      isValidOrderTransition(OrderStatus.PENDING, OrderStatus.ACCEPTED),
    ).toBe(true);
    expect(isValidOrderTransition(OrderStatus.PENDING, OrderStatus.PAID)).toBe(
      false,
    );
    expect(
      isValidOrderTransition(OrderStatus.PAYMENT_PENDING, OrderStatus.PAID),
    ).toBe(true);
    expect(
      isValidOrderTransition(OrderStatus.PAID, OrderStatus.CANCELLED),
    ).toBe(false);
  });
});
