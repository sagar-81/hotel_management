const crypto = require('crypto');
const QRCode = require('qrcode');
const { env } = require('../../../config/environment');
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
  Hotel,
  Order,
  QrCode,
  sequelize,
  User,
  Waiter,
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

    if (input.defaultWaiterId) {
      const waiter = await Waiter.findOne({
        where: { id: input.defaultWaiterId, hotelId },
      });
      if (!waiter) {
        throw new NotFoundError('Selected default waiter not found for this hotel');
      }
    }

    return this.repo.create({
      hotelId,
      tableNumber: input.tableNumber,
      capacity: input.capacity,
      isActive: input.isActive,
      defaultWaiterId: input.defaultWaiterId ?? null,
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

    if (input.defaultWaiterId) {
      const waiter = await Waiter.findOne({
        where: { id: input.defaultWaiterId, hotelId },
      });
      if (!waiter) {
        throw new NotFoundError('Selected default waiter not found for this hotel');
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
    const [table, hotel] = await Promise.all([
      this.repo.findByIdAndHotel(tableId, hotelId),
      Hotel.findByPk(hotelId, { attributes: ['id', 'name'] }),
    ]);
    if (!table) {
      throw new NotFoundError('Table not found');
    }

    const latest = await this.repo.findLatestQrByTable(table.id, hotelId);
    if (!latest) {
      return this.generateQrCode(hotelId, tableId);
    }

    const payload = buildQrPayload(latest);
    payload.hotelName = hotel?.name || `${env.APP_NAME} Partner`;
    payload.qrSvg = await generateMatrixSvg(payload.scanUrl);
    return payload;
  }

  async getDownloadableQrSvg(hotelId, tableId) {
    const [table, hotel] = await Promise.all([
      this.repo.findByIdAndHotel(tableId, hotelId),
      Hotel.findByPk(hotelId, { attributes: ['id', 'name'] }),
    ]);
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

    const escapeXml = (val) =>
      String(val ?? '')
        .replace(/&/g, '&amp;')
        .replace(/</g, '&lt;')
        .replace(/>/g, '&gt;')
        .replace(/"/g, '&quot;');

    const safeTable = escapeXml(table.tableNumber);
    const safeHotel = escapeXml(hotel?.name || `${env.APP_NAME} Partner`);

    const svg = [
      '<svg xmlns="http://www.w3.org/2000/svg" width="360" height="504" viewBox="0 0 360 504">',
      '<rect width="360" height="504" rx="22" fill="#FFFFFF" stroke="#2563EB" stroke-width="4"/>',
      '<path d="M 0 22 Q 0 0 22 0 L 338 0 Q 360 0 360 22 L 360 76 L 0 76 Z" fill="#2563EB"/>',
      `<text x="180" y="34" font-family="Arial, sans-serif" font-size="18" font-weight="bold" text-anchor="middle" fill="#FFFFFF">${safeHotel}</text>`,
      `<text x="180" y="58" font-family="Arial, sans-serif" font-size="13" font-weight="bold" text-anchor="middle" fill="#DBEAFE">TABLE ${safeTable}</text>`,
      '<text x="180" y="102" font-family="Arial, sans-serif" font-size="16" font-weight="bold" text-anchor="middle" fill="#0F172A">SCAN &amp; ORDER YOUR FOOD</text>',
      '<text x="180" y="124" font-family="Noto Sans Devanagari, Arial, sans-serif" font-size="13" font-weight="bold" text-anchor="middle" fill="#1D4ED8">स्कॅन करा आणि तुमचे जेवण ऑर्डर करा</text>',
      '<rect x="70" y="138" width="220" height="220" rx="14" fill="#FFFFFF" stroke="#E2E8F0" stroke-width="2"/>',
      `<g transform="translate(80, 148) scale(${scale})">${innerPaths}</g>`,
      '<rect x="44" y="368" width="272" height="40" rx="10" fill="#EFF6FF" stroke="#BFDBFE" stroke-width="1"/>',
      '<text x="180" y="384" font-family="Arial, sans-serif" font-size="11" font-weight="bold" text-anchor="middle" fill="#1E3A8A">Scan using Camera or Google Lens</text>',
      '<text x="180" y="400" font-family="Noto Sans Devanagari, Arial, sans-serif" font-size="11" font-weight="bold" text-anchor="middle" fill="#1D4ED8">Camera / Google Lens ने स्कॅन करा</text>',
      '<text x="180" y="428" font-family="Arial, sans-serif" font-size="11" font-weight="bold" text-anchor="middle" fill="#0F172A">No App Needed • Live Order • UPI Pay</text>',
      '<text x="180" y="446" font-family="Noto Sans Devanagari, Arial, sans-serif" font-size="10.5" text-anchor="middle" fill="#334155">ॲपची गरज नाही • मोबाईलवरून ऑर्डर व पेमेंट करा</text>',
      `<text x="180" y="468" font-family="monospace" font-size="9" text-anchor="middle" fill="#64748B">${escapeXml(qr.qrUrl)}</text>`,
      `<text x="180" y="488" font-family="Arial, sans-serif" font-size="10.5" font-weight="bold" text-anchor="middle" fill="#64748B">Powered by ${escapeXml(env.APP_NAME)}</text>`,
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
        defaultWaiterId: table.defaultWaiterId || null,
        defaultWaiter: table.defaultWaiter
          ? {
              id: table.defaultWaiter.id,
              name: table.defaultWaiter.name,
              phone: table.defaultWaiter.phone,
              photoUrl: table.defaultWaiter.photoUrl || null,
            }
          : null,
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
        defaultWaiterId: item.defaultWaiterId,
        defaultWaiter: item.defaultWaiter,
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
