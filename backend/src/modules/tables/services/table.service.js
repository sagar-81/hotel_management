const crypto = require('crypto');
const QRCode = require('qrcode');
const { OrderStatus } = require('../../../core/constants/roles');
const {
  ConflictError,
  NotFoundError,
  UnauthorizedError,
  ValidationError,
} = require('../../../core/errors/AppError');
const { verifyPassword } = require('../../../core/utils/password');
const { resolveDateRange, startOfDay } = require('../../../core/utils/dateRange');
const { assertTableLimit } = require('../../../core/utils/planLimits');
const {
  DiningTable,
  Order,
  QrCode,
  sequelize,
  User,
} = require('../../../database/models');
const { tableRepository } = require('../repositories/table.repository');

function buildQrPayload(qr, qrSvg = null) {
  const baseUrl = (process.env.CUSTOMER_WEB_URL || 'http://localhost:3000').replace(/\/$/, '');
  return {
    id: qr.id,
    hotelId: qr.hotelId,
    tableId: qr.tableId,
    publicToken: qr.publicToken,
    qrUrl: `/qr/${qr.publicToken}`,
    scanUrl: `${baseUrl}/qr/${qr.publicToken}`,
    qrSvg,
    isActive: qr.isActive,
    createdAt: qr.createdAt,
  };
}

async function generateMatrixSvg(scanUrl) {
  return QRCode.toString(scanUrl, {
    type: 'svg',
    margin: 1,
    color: { dark: '#0F172A', light: '#FFFFFF' },
  });
}

class TableService {
  constructor(repo = tableRepository) {
    this.repo = repo;
  }

  async listTables(hotelId) {
    return this.repo.findAllByHotel(hotelId);
  }

  async createTable(hotelId, input) {
    await assertTableLimit(hotelId, 1);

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
    await assertTableLimit(hotelId, input.count);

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

  async deleteTable(hotelId, tableId) {
    const table = await this.repo.findByIdAndHotel(tableId, hotelId);
    if (!table) {
      throw new NotFoundError('Table not found');
    }

    await sequelize.transaction(async (transaction) => {
      await QrCode.destroy({ where: { tableId: table.id, hotelId }, transaction });
      await Order.update(
        { tableId: null },
        { where: { tableId: table.id, hotelId }, transaction },
      );
      await DiningTable.destroy({
        where: { id: table.id, hotelId },
        transaction,
      });
    });

    return { id: tableId, deleted: true };
  }

  async regenerateQrWithPassword(hotelId, tableId, userId, password) {
    if (!password || typeof password !== 'string' || !password.trim()) {
      throw new ValidationError(
        'Login password is required to regenerate table QR.',
      );
    }

    const user = await User.findByPk(userId);
    if (!user || !user.passwordHash) {
      throw new UnauthorizedError('User account not found.');
    }

    const valid = await verifyPassword(user.passwordHash, password);
    if (!valid) {
      throw new UnauthorizedError(
        'Incorrect login password. QR code was not regenerated.',
      );
    }

    return this.generateQrCode(hotelId, tableId);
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

    const payload = buildQrPayload(qr);
    payload.qrSvg = await generateMatrixSvg(payload.scanUrl);
    return payload;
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

    const payload = buildQrPayload(latest);
    payload.qrSvg = await generateMatrixSvg(payload.scanUrl);
    return payload;
  }

  async getDownloadableQrSvg(hotelId, tableId) {
    const table = await this.repo.findByIdAndHotel(tableId, hotelId);
    if (!table) {
      throw new NotFoundError('Table not found');
    }

    const qr = await this.getLatestQrCode(hotelId, tableId);
    const rawMatrix = qr.qrSvg || (await generateMatrixSvg(qr.scanUrl));
    const viewBoxMatch = rawMatrix.match(/viewBox="0 0 (\d+) (\d+)"/);
    const matrixSize = viewBoxMatch ? Number(viewBoxMatch[1]) : 33;
    const scale = (200 / matrixSize).toFixed(4);
    const innerPaths = rawMatrix
      .replace(/^<svg[^>]*>/, '')
      .replace(/<\/svg>\s*$/, '');

    const safeTable = String(table.tableNumber)
      .replace(/&/g, '&amp;')
      .replace(/</g, '&lt;')
      .replace(/>/g, '&gt;');

    const svg = [
      '<svg xmlns="http://www.w3.org/2000/svg" width="320" height="390" viewBox="0 0 320 390">',
      '<rect width="320" height="390" rx="20" fill="#FFFFFF" stroke="#2563EB" stroke-width="4"/>',
      `<text x="160" y="48" font-family="Arial, sans-serif" font-size="24" font-weight="bold" text-anchor="middle" fill="#0F172A">Table ${safeTable}</text>`,
      '<text x="160" y="74" font-family="Arial, sans-serif" font-size="13" text-anchor="middle" fill="#2563EB">Scan QR to View Menu &amp; Order</text>',
      '<rect x="52" y="92" width="216" height="216" rx="12" fill="#FFFFFF" stroke="#E2E8F0" stroke-width="2"/>',
      `<g transform="translate(60, 100) scale(${scale})">${innerPaths}</g>`,
      `<text x="160" y="336" font-family="monospace" font-size="10" text-anchor="middle" fill="#475569">${qr.qrUrl}</text>`,
      '<text x="160" y="366" font-family="Arial, sans-serif" font-size="11" font-weight="bold" text-anchor="middle" fill="#64748B">Powered by HotelFlow</text>',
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
