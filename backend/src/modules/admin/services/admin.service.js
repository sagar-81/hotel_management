const { col, fn, Op } = require('sequelize');
const {
  HotelStatus,
  PaymentStatus,
  SubscriptionStatus,
  SubscriptionType,
  TransactionType,
  UserRole,
} = require('../../../core/constants/roles');
const {
  resolveDateRange,
  startOfDay,
} = require('../../../core/utils/dateRange');
const {
  AuditLog,
  Hotel,
  HotelUser,
  Order,
  PaymentTransaction,
  ProductRating,
  RefreshToken,
  sequelize,
  Subscription,
  SubscriptionPlan,
  SupportTicket,
  User,
} = require('../../../database/models');
const { NotFoundError, ValidationError } = require('../../../core/errors/AppError');
const { normalizePagination } = require('../../../core/utils/pagination');
const { buildPaginationMeta } = require('../../../core/utils/response');
const { hotelsRepository } = require('../../hotels/repositories/hotels.repository');

class AdminService {
  async getDashboardSummary(filters = {}) {
    const now = new Date();
    const todayStart = startOfDay(now);
    const weekStart = startOfDay(new Date(now.getTime() - 6 * 24 * 60 * 60 * 1000));
    const monthStart = new Date(now.getFullYear(), now.getMonth(), 1, 0, 0, 0, 0);
    const yearStart = new Date(now.getFullYear(), 0, 1, 0, 0, 0, 0);
    const sevenDaysAgo = new Date(now.getTime() - 7 * 24 * 60 * 60 * 1000);
    const thirtyDaysAgo = new Date(now.getTime() - 30 * 24 * 60 * 60 * 1000);
    const sevenDaysAhead = new Date(now.getTime() + 7 * 24 * 60 * 60 * 1000);

    const period = resolveDateRange(
      filters.range,
      filters.startDate,
      filters.endDate,
    );

    const notArchived = { archivedAt: { [Op.is]: null } };

    const [
      hotelStatusCounts,
      registeredToday,
      registeredThisWeek,
      registeredThisMonth,
      registeredInPeriod,
      onFreeSubscription,
      onPaidSubscription,
      withExpiredSubscription,
      totalSubscriptions,
      todayNewSubscriptions,
      monthlyNewSubscriptions,
      activeSubscriptions,
      freeSubscriptions,
      paidSubscriptions,
      expiredSubscriptions,
      cancelledSubscriptions,
      expiringSoonSubscriptions,
      renewalsToday,
      activeHotelsInPeriod,
      activeHotelsToday,
      activeHotelsThisWeek,
      inactive7Days,
      inactive30Days,
      totalCustomers,
      totalVendorAccounts,
      dailyOrdersAcrossHotels,
      todayRevenueRaw,
      weeklyRevenueRaw,
      monthlyRevenueRaw,
      yearlyRevenueRaw,
      lifetimeRevenueRaw,
      subscriptionRevenueRaw,
      successfulTransactions,
      failedTransactions,
      pendingTransactions,
      refundedTransactions,
      planDistributionRaw,
      dailyRegistrationsRaw,
    ] = await Promise.all([
      hotelsRepository.countByStatus(),
      Hotel.count({
        where: { ...notArchived, createdAt: { [Op.gte]: todayStart } },
      }),
      Hotel.count({
        where: { ...notArchived, createdAt: { [Op.gte]: weekStart } },
      }),
      Hotel.count({
        where: { ...notArchived, createdAt: { [Op.gte]: monthStart } },
      }),
      Hotel.count({
        where: {
          ...notArchived,
          createdAt: { [Op.between]: [period.from, period.to] },
        },
      }),
      Subscription.count({
        distinct: true,
        col: 'hotel_id',
        where: {
          status: SubscriptionStatus.ACTIVE,
          subscriptionType: SubscriptionType.FREE,
        },
      }),
      Subscription.count({
        distinct: true,
        col: 'hotel_id',
        where: {
          status: SubscriptionStatus.ACTIVE,
          subscriptionType: SubscriptionType.PAID,
        },
      }),
      Subscription.count({
        distinct: true,
        col: 'hotel_id',
        where: { status: SubscriptionStatus.EXPIRED },
      }),
      Subscription.count(),
      Subscription.count({ where: { createdAt: { [Op.gte]: todayStart } } }),
      Subscription.count({ where: { createdAt: { [Op.gte]: monthStart } } }),
      Subscription.count({ where: { status: SubscriptionStatus.ACTIVE } }),
      Subscription.count({
        where: {
          status: SubscriptionStatus.ACTIVE,
          subscriptionType: SubscriptionType.FREE,
        },
      }),
      Subscription.count({
        where: {
          status: SubscriptionStatus.ACTIVE,
          subscriptionType: SubscriptionType.PAID,
        },
      }),
      Subscription.count({ where: { status: SubscriptionStatus.EXPIRED } }),
      Subscription.count({ where: { status: SubscriptionStatus.CANCELLED } }),
      Subscription.count({
        where: {
          status: SubscriptionStatus.ACTIVE,
          isPermanent: false,
          expiresAt: { [Op.between]: [now, sevenDaysAhead] },
        },
      }),
      Subscription.count({ where: { renewedAt: { [Op.gte]: todayStart } } }),
      Hotel.count({
        where: {
          ...notArchived,
          status: HotelStatus.ACTIVE,
          lastActivityAt: { [Op.between]: [period.from, period.to] },
        },
      }),
      Hotel.count({
        where: {
          ...notArchived,
          status: HotelStatus.ACTIVE,
          lastActivityAt: { [Op.gte]: todayStart },
        },
      }),
      Hotel.count({
        where: {
          ...notArchived,
          status: HotelStatus.ACTIVE,
          lastActivityAt: { [Op.gte]: weekStart },
        },
      }),
      Hotel.count({
        where: {
          ...notArchived,
          [Op.or]: [
            { lastActivityAt: { [Op.lt]: sevenDaysAgo } },
            { lastActivityAt: { [Op.is]: null } },
          ],
        },
      }),
      Hotel.count({
        where: {
          ...notArchived,
          [Op.or]: [
            { lastActivityAt: { [Op.lt]: thirtyDaysAgo } },
            { lastActivityAt: { [Op.is]: null } },
          ],
        },
      }),
      User.count({ where: { role: UserRole.CUSTOMER, isActive: true } }),
      User.count({ where: { role: UserRole.HOTEL_VENDOR, isActive: true } }),
      Order.count({ where: { createdAt: { [Op.gte]: todayStart } } }),
      PaymentTransaction.sum('amount', {
        where: { status: PaymentStatus.SUCCESS, createdAt: { [Op.gte]: todayStart } },
      }),
      PaymentTransaction.sum('amount', {
        where: { status: PaymentStatus.SUCCESS, createdAt: { [Op.gte]: weekStart } },
      }),
      PaymentTransaction.sum('amount', {
        where: { status: PaymentStatus.SUCCESS, createdAt: { [Op.gte]: monthStart } },
      }),
      PaymentTransaction.sum('amount', {
        where: { status: PaymentStatus.SUCCESS, createdAt: { [Op.gte]: yearStart } },
      }),
      PaymentTransaction.sum('amount', {
        where: { status: PaymentStatus.SUCCESS },
      }),
      PaymentTransaction.sum('amount', {
        where: {
          status: PaymentStatus.SUCCESS,
          transactionType: TransactionType.SUBSCRIPTION_PAYMENT,
        },
      }),
      PaymentTransaction.count({ where: { status: PaymentStatus.SUCCESS } }),
      PaymentTransaction.count({ where: { status: PaymentStatus.FAILED } }),
      PaymentTransaction.count({ where: { status: PaymentStatus.PENDING } }),
      PaymentTransaction.count({
        where: {
          status: { [Op.in]: [PaymentStatus.REFUNDED, PaymentStatus.PARTIALLY_REFUNDED] },
        },
      }),
      Subscription.findAll({
        attributes: [
          'planId',
          [fn('COUNT', col('Subscription.id')), 'count'],
        ],
        where: { status: SubscriptionStatus.ACTIVE },
        include: [
          {
            model: SubscriptionPlan,
            as: 'plan',
            attributes: ['name', 'code'],
          },
        ],
        group: ['planId', 'plan.id'],
        raw: true,
        nest: true,
      }),
      Hotel.findAll({
        attributes: [
          [fn('DATE', col('created_at')), 'date'],
          [fn('COUNT', col('id')), 'count'],
        ],
        where: {
          ...notArchived,
          createdAt: { [Op.between]: [period.from, period.to] },
        },
        group: [fn('DATE', col('created_at'))],
        order: [[fn('DATE', col('created_at')), 'ASC']],
        raw: true,
      }),
    ]);

    return {
      period: {
        range: filters.range || 'last_30_days',
        from: period.from,
        to: period.to,
      },
      hotels: {
        total: hotelStatusCounts.total,
        enabledActive: hotelStatusCounts.active,
        inactive: hotelStatusCounts.inactive,
        pending: hotelStatusCounts.pending,
        suspended: hotelStatusCounts.suspended,
        registeredToday,
        registeredThisWeek,
        registeredThisMonth,
        registeredInPeriod,
        onFreeSubscription,
        onPaidSubscription,
        withExpiredSubscription,
      },
      subscriptions: {
        total: totalSubscriptions,
        todayNew: todayNewSubscriptions,
        monthlyNew: monthlyNewSubscriptions,
        active: activeSubscriptions,
        free: freeSubscriptions,
        paid: paidSubscriptions,
        expired: expiredSubscriptions,
        cancelled: cancelledSubscriptions,
        expiringSoon: expiringSoonSubscriptions,
        renewalsToday,
      },
      revenue: {
        todayRevenue: Number(todayRevenueRaw || 0).toFixed(2),
        weeklyRevenue: Number(weeklyRevenueRaw || 0).toFixed(2),
        monthlyRevenue: Number(monthlyRevenueRaw || 0).toFixed(2),
        yearlyRevenue: Number(yearlyRevenueRaw || 0).toFixed(2),
        lifetimeRevenue: Number(lifetimeRevenueRaw || 0).toFixed(2),
        subscriptionRevenue: Number(subscriptionRevenueRaw || 0).toFixed(2),
        successfulTransactions,
        failedTransactions,
        pendingTransactions,
        refundedTransactions,
      },
      activity: {
        activeHotelsInPeriod,
        activeHotelsToday,
        activeHotelsThisWeek,
        inactive7Days,
        inactive30Days,
        dailyOrdersAcrossHotels,
        totalCustomers,
        totalVendorAccounts,
      },
      graphs: {
        subscriptionPlanDistribution: planDistributionRaw.map((row) => ({
          planId: row.planId,
          planName: row.plan?.name ?? 'Unknown',
          planCode: row.plan?.code ?? 'UNKNOWN',
          count: Number(row.count),
        })),
        dailyHotelRegistrations: dailyRegistrationsRaw.map((row) => ({
          date: row.date,
          count: Number(row.count),
        })),
      },
    };
  }

  async listUsers(query = {}) {
    const where = {};
    if (query.role) {
      where.role = String(query.role).toUpperCase();
    }
    if (query.search) {
      const term = `%${String(query.search).trim()}%`;
      where[Op.or] = [
        { email: { [Op.like]: term } },
        { fullName: { [Op.like]: term } },
        { phone: { [Op.like]: term } },
      ];
    }

    const { page, limit, offset } = normalizePagination(query);
    const { rows, count } = await User.findAndCountAll({
      where,
      attributes: [
        'id',
        'email',
        'fullName',
        'phone',
        'role',
        'hotelId',
        'isActive',
        'createdAt',
      ],
      limit,
      offset,
      order: [['createdAt', 'DESC']],
    });

    return {
      items: rows.map((u) => u.toJSON()),
      meta: buildPaginationMeta({ page, limit, total: count }),
    };
  }

  async deleteUser(userId, actingAdminId) {
    if (actingAdminId && String(userId) === String(actingAdminId)) {
      throw new ValidationError('You cannot delete your own admin account');
    }

    const user = await User.findByPk(userId);
    if (!user) {
      throw new NotFoundError('User not found');
    }

    return sequelize.transaction(async (transaction) => {
      await RefreshToken.destroy({ where: { userId }, transaction });
      await HotelUser.destroy({ where: { userId }, transaction });
      await Order.update(
        { customerId: null },
        { where: { customerId: userId }, transaction },
      );
      await SupportTicket.update(
        { customerId: null },
        { where: { customerId: userId }, transaction },
      );
      await ProductRating.update(
        { customerId: null },
        { where: { customerId: userId }, transaction },
      );
      await AuditLog.update(
        { adminUserId: null },
        { where: { adminUserId: userId }, transaction },
      );

      const email = user.email;
      const role = user.role;
      await user.destroy({ transaction });

      return { id: userId, email, role, deleted: true };
    });
  }
}

const adminService = new AdminService();

module.exports = {
  AdminService,
  adminService,
};
