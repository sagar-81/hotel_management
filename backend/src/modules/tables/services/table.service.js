const crypto = require('crypto');
const { OrderStatus } = require('../../../core/constants/roles');
const { ConflictError, NotFoundError } = require('../../../core/errors/AppError');
const { resolveDateRange, startOfDay } = require('../../../core/utils/dateRange');
const { sequelize } = require('../../../database/models');
const { tableRepository } = require('../repositories/table.repository');

function buildQrPayload(qr) {
  return {
    id: qr.id,
    hotelId: qr.hotelId,
    tableId: qr.tableId,
    publicToken: qr.publicToken,
    qrUrl: `/qr/${qr.publicToken}`,
    isActive: qr.isActive,
    createdAt: qr.createdAt,
  };
}

class TableService {
  constructor(repo = tableRepository) {
    this.repo = repo;
  }

  async listTables(hotelId) {
    return this.repo.findAllByHotel(hotelId);
  }

  async createTable(hotelId, input) {
    const existing = await this.repo.findByNumberAndHotel(
      input.tableNumber,
      hotelId,
    );
    if (existing) {
      throw new ConflictError('A table with this table number already exists');
    }

    return this.repo.create({
      hotelId,
      tableNumber: input.tableNumber,
      capacity: input.capacity,
      isActive: input.isActive,
    });
  }

  async bulkAddTables(hotelId, input) {
    const existingTables = await this.repo.findAllByHotel(hotelId);
    const existingNumbers = new Set(
      existingTables.map((t) => String(t.tableNumber).toUpperCase()),
    );

    const toCreate = [];
    let num = input.startNumber;
    while (toCreate.length < input.count) {
      const candidate = `${input.prefix}${String(num).padStart(2, '0')}`;
      num += 1;
      if (!existingNumbers.has(candidate.toUpperCase())) {
        toCreate.push({
          hotelId,
          tableNumber: candidate,
          capacity: input.capacity,
          isActive: true,
        });
        existingNumbers.add(candidate.toUpperCase());
      }
    }

    return sequelize.transaction(async (transaction) => {
      return this.repo.bulkCreateTables(toCreate, transaction);
    });
  }

  async updateTable(hotelId, tableId, input) {
    const table = await this.repo.findByIdAndHotel(tableId, hotelId);
    if (!table) {
      throw new NotFoundError('Table not found');
    }

    if (input.tableNumber && input.tableNumber !== table.tableNumber) {
      const duplicate = await this.repo.findByNumberAndHotel(
        input.tableNumber,
        hotelId,
      );
      if (duplicate) {
        throw new ConflictError('A table with this table number already exists');
      }
    }

    return this.repo.update(table, input);
  }

  async generateQrCode(hotelId, tableId) {
    const table = await this.repo.findByIdAndHotel(tableId, hotelId);
    if (!table) {
      throw new NotFoundError('Table not found');
    }

    const publicToken = crypto.randomBytes(16).toString('hex');

    const qr = await sequelize.transaction(async (transaction) => {
      await this.repo.deactivateTableQrCodes(table.id, transaction);
      return this.repo.createQrCode(
        {
          hotelId,
          tableId: table.id,
          publicToken,
          isActive: true,
        },
        transaction,
      );
    });

    return buildQrPayload(qr);
  }

  async getLatestQrCode(hotelId, tableId) {
    const table = await this.repo.findByIdAndHotel(tableId, hotelId);
    if (!table) {
      throw new NotFoundError('Table not found');
    }

    const latest = await this.repo.findLatestQrByTable(table.id, hotelId);
    if (!latest) {
      return this.generateQrCode(hotelId, tableId);
    }

    return buildQrPayload(latest);
  }

  async getDownloadableQrSvg(hotelId, tableId) {
    const table = await this.repo.findByIdAndHotel(tableId, hotelId);
    if (!table) {
      throw new NotFoundError('Table not found');
    }

    const qr = await this.getLatestQrCode(hotelId, tableId);
    const svg = [
      '<svg xmlns="http://www.w3.org/2000/svg" width="320" height="220" viewBox="0 0 320 220">',
      '<rect width="320" height="220" rx="16" fill="#FFFFFF" stroke="#2563EB" stroke-width="4"/>',
      `<text x="160" y="55" font-family="Arial, sans-serif" font-size="22" font-weight="bold" text-anchor="middle" fill="#0F172A">Table ${table.tableNumber}</text>`,
      '<text x="160" y="95" font-family="Arial, sans-serif" font-size="14" text-anchor="middle" fill="#2563EB">Scan QR to View Menu &amp; Order</text>',
      `<rect x="24" y="115" width="272" height="50" rx="8" fill="#F8FAFC" stroke="#CBD5E1"/>`,
      `<text x="160" y="145" font-family="monospace" font-size="11" text-anchor="middle" fill="#334155">${qr.qrUrl}</text>`,
      '<text x="160" y="195" font-family="Arial, sans-serif" font-size="11" text-anchor="middle" fill="#64748B">Powered by HotelFlow</text>',
      '</svg>',
    ].join('');

    return {
      filename: `table-${table.tableNumber}-qr.svg`,
      svg,
      qr,
    };
  }

  async getTableWiseAnalytics(hotelId, filters = {}) {
    const isAllTime = filters.range === 'all_time';
    const period = isAllTime
      ? { from: null, to: null }
      : resolveDateRange(filters.range || 'today', filters.startDate, filters.endDate);

    const todayStart = startOfDay(new Date());

    const [tables, orders] = await Promise.all([
      this.repo.findAllByHotel(hotelId),
      this.repo.findOrdersForAnalytics(hotelId, period.from, period.to),
    ]);

    const statsMap = new Map();
    for (const table of tables) {
      statsMap.set(table.id, {
        tableId: table.id,
        tableNumber: table.tableNumber,
        capacity: table.capacity,
        isActive: table.isActive,
        totalOrders: 0,
        paidOrders: 0,
        cancelledOrders: 0,
        totalEarningsCents: 0,
        todayOrders: 0,
        todayEarningsCents: 0,
      });
    }

    for (const order of orders) {
      if (!order.tableId || !statsMap.has(order.tableId)) continue;
      const entry = statsMap.get(order.tableId);
      entry.totalOrders += 1;

      const isCancelled =
        order.status === OrderStatus.CANCELLED ||
        order.status === OrderStatus.REJECTED;
      if (isCancelled) {
        entry.cancelledOrders += 1;
      }

      const isPaid = order.status === OrderStatus.PAID;
      const amountCents = Math.round(Number(order.totalAmount || 0) * 100);
      if (isPaid) {
        entry.paidOrders += 1;
        entry.totalEarningsCents += amountCents;
      }

      const createdAt = new Date(order.createdAt);
      if (createdAt >= todayStart) {
        entry.todayOrders += 1;
        if (isPaid) {
          entry.todayEarningsCents += amountCents;
        }
      }
    }

    const tableAnalytics = Array.from(statsMap.values())
      .map((item) => ({
        tableId: item.tableId,
        tableNumber: item.tableNumber,
        capacity: item.capacity,
        isActive: item.isActive,
        totalOrders: item.totalOrders,
        paidOrders: item.paidOrders,
        cancelledOrders: item.cancelledOrders,
        totalEarnings: (item.totalEarningsCents / 100).toFixed(2),
        todayOrders: item.todayOrders,
        todayEarnings: (item.todayEarningsCents / 100).toFixed(2),
      }))
      .sort((a, b) => b.totalOrders - a.totalOrders || Number(b.totalEarnings) - Number(a.totalEarnings));

    return {
      range: filters.range || 'today',
      topTable: tableAnalytics.length > 0 ? tableAnalytics[0] : null,
      tables: tableAnalytics,
    };
  }
}

const tableService = new TableService();

module.exports = {
  TableService,
  tableService,
};
