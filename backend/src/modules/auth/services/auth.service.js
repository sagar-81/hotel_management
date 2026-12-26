const crypto = require('crypto');
const { UserRole } = require('../../../core/constants/roles');
const {
  ConflictError,
  ForbiddenError,
  UnauthorizedError,
} = require('../../../core/errors/AppError');
const {
  getRefreshTokenExpiryDate,
  signAccessToken,
  signRefreshToken,
  verifyRefreshToken,
} = require('../../../core/utils/jwt');
const {
  hashPassword,
  hashToken,
  verifyPassword,
} = require('../../../core/utils/password');
const { normalizePhone } = require('../../../core/utils/phone');
const { sequelize } = require('../../../database/models');
const { toAuthUserView } = require('../dto/auth.dto');
const { authRepository } = require('../repositories/auth.repository');

class AuthService {
  constructor(repo = authRepository) {
    this.repo = repo;
  }

  async loginWithRole(input, expectedRole, metadata = {}) {
    const rawIdentifier = String(
      input.identifier || input.email || input.phone || '',
    ).trim();
    const staffRoles = [
      UserRole.HOTEL_VENDOR,
      UserRole.WAITER,
      UserRole.KITCHEN_STAFF,
    ];
    const allowedRoles =
      expectedRole === UserRole.HOTEL_VENDOR ? staffRoles : [expectedRole];

    let user = null;
    if (rawIdentifier.includes('@')) {
      user = await this.repo.findUserByEmail(rawIdentifier.toLowerCase());
      if (!user) {
        throw new UnauthorizedError('Invalid email/mobile number or password');
      }
      if (!allowedRoles.includes(user.role)) {
        throw new ForbiddenError('Access denied for this login portal');
      }
    } else {
      const candidates = typeof this.repo.findUsersByPhone === 'function'
        ? await this.repo.findUsersByPhone(rawIdentifier)
        : [];
      if (candidates.length === 0) {
        throw new UnauthorizedError('Invalid email/mobile number or password');
      }
      const roleMatched = candidates.filter((u) => allowedRoles.includes(u.role));
      if (roleMatched.length === 0) {
        throw new ForbiddenError('Access denied for this login portal');
      }
      for (const candidate of roleMatched) {
        if (await verifyPassword(candidate.passwordHash, input.password)) {
          user = candidate;
          break;
        }
      }
      if (!user) {
        throw new UnauthorizedError('Invalid email/mobile number or password');
      }
    }

    const isPasswordValid = await verifyPassword(
      user.passwordHash,
      input.password,
    );
    if (!isPasswordValid) {
      throw new UnauthorizedError('Invalid email/mobile number or password');
    }

    if (!user.isActive) {
      throw new ForbiddenError('Account is deactivated');
    }

    const membership = [
      UserRole.HOTEL_VENDOR,
      UserRole.WAITER,
      UserRole.KITCHEN_STAFF,
    ].includes(user.role)
      ? await this.repo.findActiveHotelMembershipForUser(user.id)
      : null;
    const hotelId = membership ? membership.hotelId : null;
    if (
      [
        UserRole.HOTEL_VENDOR,
        UserRole.WAITER,
        UserRole.KITCHEN_STAFF,
      ].includes(user.role) &&
      !hotelId
    ) {
      throw new ForbiddenError(
        'Staff/Vendor account is not assigned to an active hotel',
      );
    }
    const tokens = await this.issueSessionTokens(
      user.id,
      user.email,
      user.role,
      hotelId,
      metadata,
    );

    await this.repo.updateLastLogin(user.id);

    return {
      user: toAuthUserView(user, hotelId, membership),
      tokens,
    };
  }

  async registerCustomer(input, metadata = {}) {
    const existing = await this.repo.findUserByEmail(input.email);
    if (existing) {
      throw new ConflictError('An account with this email already exists');
    }

    const passwordHash = await hashPassword(input.password);
    const normalizedPhone = normalizePhone(input.phone);

    const createdUser = await sequelize.transaction(async (transaction) => {
      const user = await this.repo.createUser(
        {
          email: input.email,
          passwordHash,
          fullName: input.fullName,
          phone: normalizedPhone,
          role: UserRole.CUSTOMER,
        },
        transaction,
      );

      if (normalizedPhone && typeof this.repo.linkGuestOrdersByPhone === 'function') {
        await this.repo.linkGuestOrdersByPhone(
          user.id,
          normalizedPhone,
          transaction,
        );
      }

      return user;
    });

    const tokens = await this.issueSessionTokens(
      createdUser.id,
      createdUser.email,
      createdUser.role,
      null,
      metadata,
    );

    return {
      user: toAuthUserView(createdUser, null),
      tokens,
    };
  }

  async refreshSession(rawRefreshToken, metadata = {}) {
    const payload = verifyRefreshToken(rawRefreshToken);
    const currentHash = hashToken(rawRefreshToken);

    const storedToken = await this.repo.findRefreshTokenByHash(currentHash);
    if (!storedToken) {
      throw new UnauthorizedError('Refresh token is not recognized');
    }

    // Reuse detection: if an already-revoked token is replayed, revoke all active tokens for the user
    if (storedToken.revokedAt) {
      await this.repo.revokeAllUserRefreshTokens(storedToken.userId);
      throw new UnauthorizedError('Refresh token has been revoked');
    }

    if (storedToken.expiresAt.getTime() <= Date.now()) {
      throw new UnauthorizedError('Refresh token has expired');
    }

    const user = await this.repo.findUserById(payload.sub);
    if (!user || !user.isActive) {
      throw new UnauthorizedError('User account is unavailable');
    }

    const hotelId = await this.resolveHotelContext(user.id, user.role);

    const newRefreshToken = signRefreshToken({
      sub: user.id,
      jti: crypto.randomUUID(),
    });
    const newRefreshHash = hashToken(newRefreshToken);

    await sequelize.transaction(async (transaction) => {
      await this.repo.revokeRefreshToken(
        currentHash,
        newRefreshHash,
        transaction,
      );
      await this.repo.createRefreshToken(
        {
          userId: user.id,
          tokenHash: newRefreshHash,
          expiresAt: getRefreshTokenExpiryDate(),
          userAgent: metadata.userAgent ?? null,
          ipAddress: metadata.ipAddress ?? null,
        },
        transaction,
      );
    });

    const newAccessToken = signAccessToken({
      sub: user.id,
      email: user.email,
      role: user.role,
      hotelId,
    });

    return {
      user: toAuthUserView(user, hotelId),
      tokens: {
        accessToken: newAccessToken,
        refreshToken: newRefreshToken,
      },
    };
  }

  async logout(rawRefreshToken) {
    const tokenHash = hashToken(rawRefreshToken);
    await this.repo.revokeRefreshToken(tokenHash);
  }

  async getCurrentUser(userId) {
    const user = await this.repo.findUserById(userId);
    if (!user || !user.isActive) {
      throw new UnauthorizedError('User account not found or inactive');
    }

    const membership = [
      UserRole.HOTEL_VENDOR,
      UserRole.WAITER,
      UserRole.KITCHEN_STAFF,
    ].includes(user.role)
      ? await this.repo.findActiveHotelMembershipForUser(user.id)
      : null;
    const hotelId = membership ? membership.hotelId : null;

    return toAuthUserView(user, hotelId, membership);
  }

  async forgotPassword(email) {
    await this.repo.findUserByEmail(email);
    return { accepted: true };
  }

  async resolveHotelContext(userId, role) {
    if (
      ![
        UserRole.HOTEL_VENDOR,
        UserRole.WAITER,
        UserRole.KITCHEN_STAFF,
      ].includes(role)
    ) {
      return null;
    }

    const hotelId = await this.repo.findActiveHotelIdForUser(userId);
    if (!hotelId) {
      throw new ForbiddenError(
        'Staff/Vendor account is not assigned to an active hotel',
      );
    }

    return hotelId;
  }

  async issueSessionTokens(userId, email, role, hotelId, metadata) {
    const accessToken = signAccessToken({
      sub: userId,
      email,
      role,
      hotelId,
    });

    const refreshToken = signRefreshToken({
      sub: userId,
      jti: crypto.randomUUID(),
    });

    await this.repo.createRefreshToken({
      userId,
      tokenHash: hashToken(refreshToken),
      expiresAt: getRefreshTokenExpiryDate(),
      userAgent: metadata.userAgent ?? null,
      ipAddress: metadata.ipAddress ?? null,
    });

    return { accessToken, refreshToken };
  }
}

const authService = new AuthService();

module.exports = {
  AuthService,
  authService,
};
