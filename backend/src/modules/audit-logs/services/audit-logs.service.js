const { buildPaginationMeta } = require('../../../core/utils/response');
const { auditLogsRepository } = require('../repositories/audit-logs.repository');

const SENSITIVE_KEYS = new Set([
  'password',
  'newpassword',
  'passwordhash',
  'password_hash',
  'secret',
  'keysecret',
  'key_secret',
  'keysecretencrypted',
  'webhooksecret',
  'webhook_secret',
  'webhooksecretencrypted',
  'token',
  'refreshtoken',
  'refresh_token',
  'accesstoken',
  'access_token',
]);

function sanitizeAuditValue(value) {
  if (value === null || value === undefined) {
    return null;
  }
  if (Array.isArray(value)) {
    return value.map(sanitizeAuditValue);
  }
  if (typeof value === 'object') {
    const clean = {};
    for (const [key, val] of Object.entries(value)) {
      if (SENSITIVE_KEYS.has(key.toLowerCase())) {
        clean[key] = '[REDACTED]';
      } else {
        clean[key] = sanitizeAuditValue(val);
      }
    }
    return clean;
  }
  return value;
}

class AuditLogsService {
  constructor(repo = auditLogsRepository) {
    this.repo = repo;
  }

  async record(entry, transaction) {
    return this.repo.create(
      {
        adminUserId: entry.adminUserId ?? null,
        action: entry.action,
        targetType: entry.targetType,
        targetId: entry.targetId ?? null,
        oldValue: sanitizeAuditValue(entry.oldValue),
        newValue: sanitizeAuditValue(entry.newValue),
        ipAddress: entry.ipAddress ?? null,
        requestId: entry.requestId ?? null,
      },
      transaction,
    );
  }

  async listAuditLogs(query) {
    const { rows, count } = await this.repo.findAll({
      page: query.page,
      limit: query.limit,
      action: query.action,
      targetType: query.targetType,
      adminUserId: query.adminUserId,
    });

    return {
      items: rows,
      meta: buildPaginationMeta(query.page, query.limit, count),
    };
  }
}

const auditLogsService = new AuditLogsService();

module.exports = {
  AuditLogsService,
  auditLogsService,
  sanitizeAuditValue,
};
