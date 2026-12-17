const { resolveDateRange } = require('../../../core/utils/dateRange');
const { reportRepository } = require('../repositories/report.repository');

function escapeCsvCell(value) {
  const str = String(value ?? '');
  const sanitized = /^[=+\-@]/.test(str) ? `'${str}` : str;
  if (/[",\n\r]/.test(sanitized)) {
    return `"${sanitized.replace(/"/g, '""')}"`;
  }
  return sanitized;
}

function toCsvString(headers, rows) {
  const headerLine = headers.map(escapeCsvCell).join(',');
  const dataLines = rows.map((row) => row.map(escapeCsvCell).join(','));
  return [headerLine, ...dataLines].join('\n');
}

class ReportService {
  constructor(repo = reportRepository) {
    this.repo = repo;
  }

  async getAdminRevenueReport(filters = {}) {
    const period = resolveDateRange(
      filters.range,
      filters.startDate,
      filters.endDate,
    );
    const metrics = await this.repo.getAdminRevenueMetrics(
      period.from,
      period.to,
    );

    return {
      period: {
        range: filters.range || 'last_30_days',
        from: period.from,
        to: period.to,
      },
      ...metrics,
    };
  }

  async getVendorSalesReport(hotelId, filters = {}) {
    const period = resolveDateRange(
      filters.range,
      filters.startDate,
      filters.endDate,
    );
    const metrics = await this.repo.getVendorSalesMetrics(
      hotelId,
      period.from,
      period.to,
    );

    return {
      hotelId,
      period: {
        range: filters.range || 'last_30_days',
        from: period.from,
        to: period.to,
      },
      ...metrics,
    };
  }

  async exportTransactionsCsv(filters = {}, hotelId = null) {
    const period = resolveDateRange(
      filters.range,
      filters.startDate,
      filters.endDate,
    );
    const transactions = await this.repo.findTransactionsForExport(
      period.from,
      period.to,
      hotelId,
    );

    const headers = [
      'Transaction ID',
      'Hotel Code',
      'Hotel Name',
      'Type',
      'Gateway',
      'Method',
      'Amount',
      'Tax',
      'Currency',
      'Status',
      'Created At',
    ];

    const rows = transactions.map((tx) => [
      tx.id,
      tx.hotel?.hotelCode ?? '',
      tx.hotel?.name ?? '',
      tx.transactionType,
      tx.gateway,
      tx.paymentMethod,
      String(tx.amount),
      String(tx.taxAmount),
      tx.currency,
      tx.status,
      tx.createdAt instanceof Date
        ? tx.createdAt.toISOString()
        : String(tx.createdAt),
    ]);

    return toCsvString(headers, rows);
  }

  async exportVendorOrdersCsv(filters = {}, hotelId) {
    const period = resolveDateRange(
      filters.range,
      filters.startDate,
      filters.endDate,
    );
    const orders = await this.repo.findOrdersForExport(
      period.from,
      period.to,
      hotelId,
    );

    const headers = [
      'Order Number',
      'Date & Time',
      'Table',
      'Customer',
      'Phone',
      'Waiter',
      'Status',
      'Subtotal (INR)',
      'Discount (INR)',
      'GST (INR)',
      'Platform Fee (INR)',
      'Tip (INR)',
      'Grand Total (INR)',
    ];

    const rows = orders.map((o) => [
      o.orderNumber,
      o.createdAt instanceof Date ? o.createdAt.toISOString() : String(o.createdAt),
      o.table?.tableNumber ?? 'Counter',
      o.customerName ?? 'Guest',
      o.customerPhone ?? '',
      o.waiter?.name ?? '',
      o.status,
      String(o.subtotalAmount ?? '0.00'),
      String(o.discountAmount ?? '0.00'),
      String(o.taxAmount ?? '0.00'),
      String(o.platformFeeAmount ?? '0.00'),
      String(o.tipAmount ?? '0.00'),
      String(o.totalAmount ?? '0.00'),
    ]);

    return toCsvString(headers, rows);
  }
}

const reportService = new ReportService();

module.exports = {
  ReportService,
  reportService,
  escapeCsvCell,
  toCsvString,
};
