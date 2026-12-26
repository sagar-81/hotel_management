const { Op } = require('sequelize');
const { HotelUser, Order, RefreshToken, User } = require('../../../database/models');

class AuthRepository {
  async findUserByEmail(email) {
    return User.findOne({ where: { email } });
  }

  async findUsersByPhone(rawPhone) {
    const clean = String(rawPhone || '').trim();
    const digits = clean.replace(/\D/g, '');
    if (digits.length < 10) return [];
    const last10 = digits.slice(-10);
    return User.findAll({
      where: {
        [Op.or]: [
          { phone: clean },
          { phone: digits },
          { phone: last10 },
          { phone: `+91${last10}` },
          { phone: { [Op.like]: `%${last10}` } },
        ],
      },
      order: [
        ['isActive', 'DESC'],
        ['createdAt', 'ASC'],
      ],
    });
  }

  async findUserById(id) {
    return User.findByPk(id);
  }

  async createUser(params, transaction) {
    return User.create(
      {
        email: params.email,
        passwordHash: params.passwordHash,
        fullName: params.fullName,
        phone: params.phone ?? null,
        role: params.role,
      },
      { transaction },
    );
  }

  async updateLastLogin(userId) {
    await User.update({ lastLoginAt: new Date() }, { where: { id: userId } });
  }

  async findActiveHotelMembershipForUser(userId) {
    return HotelUser.findOne({
      where: {
        userId,
        isActive: true,
      },
      order: [
        ['isPrimaryOwner', 'DESC'],
        ['createdAt', 'ASC'],
      ],
    });
  }

  async findActiveHotelIdForUser(userId) {
    const membership = await this.findActiveHotelMembershipForUser(userId);
    return membership ? membership.hotelId : null;
  }

  async linkGuestOrdersByPhone(userId, normalizedPhone, transaction) {
    if (!normalizedPhone) return 0;
    const [updatedCount] = await Order.update(
      { customerId: userId },
      {
        where: {
          customerId: { [Op.is]: null },
          customerPhone: normalizedPhone,
        },
        transaction,
      },
    );
    return updatedCount;
  }

  async createRefreshToken(params, transaction) {
    return RefreshToken.create(
      {
        userId: params.userId,
        tokenHash: params.tokenHash,
        expiresAt: params.expiresAt,
        userAgent: params.userAgent ?? null,
        ipAddress: params.ipAddress ?? null,
      },
      { transaction },
    );
  }

  async findRefreshTokenByHash(tokenHash) {
    return RefreshToken.findOne({ where: { tokenHash } });
  }

  async revokeRefreshToken(tokenHash, replacedByTokenHash, transaction) {
    await RefreshToken.update(
      {
        revokedAt: new Date(),
        replacedByTokenHash: replacedByTokenHash ?? null,
      },
      {
        where: {
          tokenHash,
          revokedAt: { [Op.is]: null },
        },
        transaction,
      },
    );
  }

  async revokeAllUserRefreshTokens(userId, transaction) {
    await RefreshToken.update(
      { revokedAt: new Date() },
      {
        where: {
          userId,
          revokedAt: { [Op.is]: null },
        },
        transaction,
      },
    );
  }
}

const authRepository = new AuthRepository();

module.exports = {
  AuthRepository,
  authRepository,
};
