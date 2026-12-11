const { sendCreated, sendSuccess } = require('../../../core/utils/response');
const { tableService } = require('../services/table.service');

class TableController {
  async list(req, res, next) {
    try {
      const tables = await tableService.listTables(req.tenantId);
      sendSuccess(res, tables, 'Tables retrieved successfully');
    } catch (error) {
      next(error);
    }
  }

  async create(req, res, next) {
    try {
      const created = await tableService.createTable(req.tenantId, req.body);
      sendCreated(res, created, 'Table created successfully');
    } catch (error) {
      next(error);
    }
  }

  async bulkCreate(req, res, next) {
    try {
      const created = await tableService.bulkAddTables(req.tenantId, req.body);
      sendCreated(res, created, `${created.length} tables created successfully`);
    } catch (error) {
      next(error);
    }
  }

  async update(req, res, next) {
    try {
      const updated = await tableService.updateTable(
        req.tenantId,
        String(req.params.id),
        req.body,
      );
      sendSuccess(res, updated, 'Table updated successfully');
    } catch (error) {
      next(error);
    }
  }

  async delete(req, res, next) {
    try {
      const result = await tableService.deleteTable(
        req.tenantId,
        String(req.params.id),
      );
      sendSuccess(res, result, 'Table deleted successfully');
    } catch (error) {
      next(error);
    }
  }

  async generateQr(req, res, next) {
    try {
      const qr = await tableService.regenerateQrWithPassword(
        req.tenantId,
        String(req.params.id),
        req.user?.id,
        req.body?.password,
      );
      sendCreated(res, qr, 'QR code regenerated successfully');
    } catch (error) {
      next(error);
    }
  }

  async getLatestQr(req, res, next) {
    try {
      const qr = await tableService.getLatestQrCode(
        req.tenantId,
        String(req.params.id),
      );
      sendSuccess(res, qr, 'Latest QR code retrieved successfully');
    } catch (error) {
      next(error);
    }
  }

  async downloadQr(req, res, next) {
    try {
      const result = await tableService.getDownloadableQrSvg(
        req.tenantId,
        String(req.params.id),
      );
      res.setHeader('Content-Type', 'image/svg+xml; charset=utf-8');
      res.setHeader(
        'Content-Disposition',
        `attachment; filename="${result.filename}"`,
      );
      res.status(200).send(result.svg);
    } catch (error) {
      next(error);
    }
  }

  async getAnalytics(req, res, next) {
    try {
      const analytics = await tableService.getTableWiseAnalytics(
        req.tenantId,
        req.query,
      );
      sendSuccess(res, analytics, 'Table-wise analytics retrieved successfully');
    } catch (error) {
      next(error);
    }
  }
}

const tableController = new TableController();

module.exports = {
  TableController,
  tableController,
};
