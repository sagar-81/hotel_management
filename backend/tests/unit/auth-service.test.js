const { UserRole } = require('../../src/core/constants/roles');
const {
  ForbiddenError,
  UnauthorizedError,
} = require('../../src/core/errors/AppError');
const { hashPassword } = require('../../src/core/utils/password');
const { sequelize } = require('../../src/database/models');
const { AuthService } = require('../../src/modules/auth/services/auth.service');

describe('AuthService Unit Tests', () => {
  it('logs in an admin user and stores hashed refresh token', async () => {
    const passwordHash = await hashPassword('AdminPass@123');
    const mockUser = {
      id: '11111111-1111-4111-8111-111111111111',
      email: 'admin@hotelflow.local',
      passwordHash,
      fullName: 'Platform Admin',
      phone: null,
      role: UserRole.ADMIN,
      isActive: true,
    };

    const mockRepo = {
      findUserByEmail: vi.fn().mockResolvedValue(mockUser),
      createRefreshToken: vi.fn().mockResolvedValue({}),
      updateLastLogin: vi.fn().mockResolvedValue(undefined),
    };

    const service = new AuthService(mockRepo);
    const result = await service.loginWithRole(
      { email: 'admin@hotelflow.local', password: 'AdminPass@123' },
      UserRole.ADMIN,
      {},
    );

    expect(result.user.email).toBe('admin@hotelflow.local');
    expect(result.user.role).toBe(UserRole.ADMIN);
    expect(result.user.hotelId).toBeNull();
    expect(result.tokens.accessToken).toBeTruthy();
    expect(result.tokens.refreshToken).toBeTruthy();
    expect(mockRepo.createRefreshToken).toHaveBeenCalledTimes(1);
  });

  it('rejects login when user role does not match portal', async () => {
    const passwordHash = await hashPassword('VendorPass@123');
    const mockVendor = {
      id: '22222222-2222-4222-8222-222222222222',
      email: 'vendor@hotelflow.local',
      passwordHash,
      fullName: 'Vendor User',
      role: UserRole.HOTEL_VENDOR,
      isActive: true,
    };

    const mockRepo = {
      findUserByEmail: vi.fn().mockResolvedValue(mockVendor),
    };

    const service = new AuthService(mockRepo);

    await expect(
      service.loginWithRole(
        { email: 'vendor@hotelflow.local', password: 'VendorPass@123' },
        UserRole.ADMIN,
        {},
      ),
    ).rejects.toThrow(ForbiddenError);
  });

  it('rejects vendor login when vendor has no active hotel assignment', async () => {
    const passwordHash = await hashPassword('VendorPass@123');
    const mockVendor = {
      id: '22222222-2222-4222-8222-222222222222',
      email: 'vendor@hotelflow.local',
      passwordHash,
      fullName: 'Vendor User',
      role: UserRole.HOTEL_VENDOR,
      isActive: true,
    };

    const mockRepo = {
      findUserByEmail: vi.fn().mockResolvedValue(mockVendor),
      findActiveHotelIdForUser: vi.fn().mockResolvedValue(null),
    };

    const service = new AuthService(mockRepo);

    await expect(
      service.loginWithRole(
        { email: 'vendor@hotelflow.local', password: 'VendorPass@123' },
        UserRole.HOTEL_VENDOR,
        {},
      ),
    ).rejects.toThrow(ForbiddenError);
  });

  it('rejects invalid password', async () => {
    const passwordHash = await hashPassword('CorrectPass@123');
    const mockUser = {
      id: '11111111-1111-4111-8111-111111111111',
      email: 'admin@hotelflow.local',
      passwordHash,
      role: UserRole.ADMIN,
      isActive: true,
    };

    const mockRepo = {
      findUserByEmail: vi.fn().mockResolvedValue(mockUser),
    };

    const service = new AuthService(mockRepo);

    await expect(
      service.loginWithRole(
        { email: 'admin@hotelflow.local', password: 'WrongPassword' },
        UserRole.ADMIN,
        {},
      ),
    ).rejects.toThrow(UnauthorizedError);
  });

  it('links past web guest orders by normalized phone when customer registers on app', async () => {
    vi.spyOn(sequelize, 'transaction').mockImplementation(async (fn) => fn({}));

    const mockRepo = {
      findUserByEmail: vi.fn().mockResolvedValue(null),
      createUser: vi.fn().mockResolvedValue({
        id: 'cust-new-1',
        email: 'rahul@hotelflow.local',
        fullName: 'Rahul Sharma',
        phone: '+919876543210',
        role: UserRole.CUSTOMER,
        isActive: true,
      }),
      linkGuestOrdersByPhone: vi.fn().mockResolvedValue(2),
      createRefreshToken: vi.fn().mockResolvedValue({}),
    };

    const service = new AuthService(mockRepo);
    const result = await service.registerCustomer({
      email: 'rahul@hotelflow.local',
      password: 'Password@123',
      fullName: 'Rahul Sharma',
      phone: '+91 98765-43210',
    });

    expect(result.user.id).toBe('cust-new-1');
    expect(mockRepo.linkGuestOrdersByPhone).toHaveBeenCalledWith(
      'cust-new-1',
      '+919876543210',
      expect.anything(),
    );
  });
});
