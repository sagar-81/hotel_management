const { sendSuccess } = require('../../../core/utils/response');
const { auditLogsService } = require('../services/audit-logs.service');

class AuditLogsController {
  async listAuditLogs(req, res, next) {
    try {
      const result = await auditLogsService.listAuditLogs(req.query);
      sendSuccess(
        res,
        result.items,
        'Audit logs retrieved successfully',
        200,
        result.meta,
      );
    } catch (error) {
      next(error);
    }
  }
}

const auditLogsController = new AuditLogsController();

module.exports = {
  AuditLogsController,
  auditLogsController,
};
