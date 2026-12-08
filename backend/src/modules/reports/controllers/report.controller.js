const { sendSuccess } = require('../../../core/utils/response');
const { reportService } = require('../services/report.service');

class ReportController {
  async getAdminRevenueReport(req, res, next) {
    try {
      const report = await reportService.getAdminRevenueReport(req.query);
      sendSuccess(res, report, 'Admin revenue report retrieved successfully');
    } catch (error) {
      next(error);
    }
  }

  async exportAdminTransactionsCsv(req, res, next) {
    try {
      const csv = await reportService.exportTransactionsCsv(req.query, null);
      res.setHeader('Content-Type', 'text/csv; charset=utf-8');
      res.setHeader(
        'Content-Disposition',
        'attachment; filename="hotelflow-transactions.csv"',
      );
      res.status(200).send(csv);
    } catch (error) {
      next(error);
    }
  }

  async getVendorSalesReport(req, res, next) {
    try {
      const report = await reportService.getVendorSalesReport(
        req.tenantId,
        req.query,
      );
      sendSuccess(res, report, 'Vendor sales report retrieved successfully');
    } catch (error) {
      next(error);
    }
  }

  async exportVendorSalesCsv(req, res, next) {
    try {
      const csv = await reportService.exportTransactionsCsv(
        req.query,
        req.tenantId,
      );
      res.setHeader('Content-Type', 'text/csv; charset=utf-8');
      res.setHeader(
        'Content-Disposition',
        'attachment; filename="vendor-sales-transactions.csv"',
      );
      res.status(200).send(csv);
    } catch (error) {
      next(error);
    }
  }
}

const reportController = new ReportController();

module.exports = {
  ReportController,
  reportController,
};
