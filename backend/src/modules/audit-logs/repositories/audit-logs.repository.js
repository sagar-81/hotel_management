const { AuditLog, User } = require('../../../database/models');

class AuditLogsRepository {
  async create(data, transaction) {
    return AuditLog.create(data, { transaction });
  }

  async findAll(options) {
    const where = {};

    if (options.action) {
      where.action = options.action;
    }
    if (options.targetType) {
      where.targetType = options.targetType;
    }
    if (options.adminUserId) {
      where.adminUserId = options.adminUserId;
    }

    return AuditLog.findAndCountAll({
      where,
      include: [
        {
          model: User,
          as: 'adminUser',
          attributes: ['id', 'email', 'fullName'],
        },
      ],
      limit: options.limit,
      offset: (options.page - 1) * options.limit,
      order: [['createdAt', 'DESC']],
    });
  }
}

const auditLogsRepository = new AuditLogsRepository();

module.exports = {
  AuditLogsRepository,
  auditLogsRepository,
};
