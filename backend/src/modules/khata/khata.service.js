const { Op } = require('sequelize');
const { BadRequestError } = require('../../core/errors/AppError');
const { KhataEntry, Order } = require('../../database/models');

class KhataService {
  normalizePhone(raw) {
    const digits = String(raw || '').replace(/\D/g, '');
    return digits.length >= 10 ? digits.slice(-10) : '';
  }

  async listVendorKhata(hotelId, { search = '', phone = '' } = {}) {
    const where = { hotelId };
    const cleanPhone = this.normalizePhone(phone);
    if (cleanPhone) {
      where.customerPhone = cleanPhone;
    }

    const rawEntries = await KhataEntry.findAll({
      where,
      include: [
        {
          model: Order,
          as: 'order',
          attributes: ['id', 'orderNumber', 'totalAmount', 'createdAt', 'status'],
          required: false,
        },
      ],
      order: [['createdAt', 'DESC']],
      limit: 500,
    });

    const grouped = new Map();
    for (const row of rawEntries) {
      const plain = row.toJSON ? row.toJSON() : { ...row };
      const key = plain.customerPhone || 'unknown';
      if (!grouped.has(key)) {
        grouped.set(key, {
          customerName: plain.customerName,
          customerPhone: plain.customerPhone,
          totalDebitCents: 0,
          totalCreditCents: 0,
          lastEntryAt: plain.createdAt,
          entries: [],
        });
      }
      const bucket = grouped.get(key);
      if (plain.customerName && (!bucket.customerName || bucket.customerName === 'Guest')) {
        bucket.customerName = plain.customerName;
      }
      const amtCents = Math.round(Number(plain.amount || 0) * 100);
      if (plain.entryType === 'CREDIT') {
        bucket.totalCreditCents += amtCents;
      } else {
        bucket.totalDebitCents += amtCents;
      }
      bucket.entries.push({
        id: plain.id,
        orderId: plain.orderId,
        orderNumber: plain.orderNumber || plain.order?.orderNumber || null,
        entryType: plain.entryType,
        amount: (amtCents / 100).toFixed(2),
        paymentMethod: plain.paymentMethod || null,
        note: plain.note || null,
        createdAt: plain.createdAt,
      });
    }

    const q = String(search || '').trim().toLowerCase();
    let totalDebitCents = 0;
    let totalCreditCents = 0;
    const customers = [];

    for (const bucket of grouped.values()) {
      const balanceCents = bucket.totalDebitCents - bucket.totalCreditCents;
      if (q) {
        const nameHit = (bucket.customerName || '').toLowerCase().includes(q);
        const phoneHit = (bucket.customerPhone || '').toLowerCase().includes(q);
        if (!nameHit && !phoneHit) continue;
      }
      totalDebitCents += bucket.totalDebitCents;
      totalCreditCents += bucket.totalCreditCents;
      customers.push({
        customerName: bucket.customerName,
        customerPhone: bucket.customerPhone,
        totalDebit: (bucket.totalDebitCents / 100).toFixed(2),
        totalCredit: (bucket.totalCreditCents / 100).toFixed(2),
        balance: (balanceCents / 100).toFixed(2),
        isSettled: balanceCents <= 0,
        lastEntryAt: bucket.lastEntryAt,
        entries: bucket.entries,
      });
    }

    customers.sort((a, b) => Number(b.balance) - Number(a.balance));

    const pendingCents = Math.max(0, totalDebitCents - totalCreditCents);
    return {
      summary: {
        totalPendingAmount: (pendingCents / 100).toFixed(2),
        totalDebitAmount: (totalDebitCents / 100).toFixed(2),
        totalCollectedAmount: (totalCreditCents / 100).toFixed(2),
        customerCount: customers.length,
        pendingCustomersCount: customers.filter((c) => Number(c.balance) > 0).length,
      },
      customers,
    };
  }

  async settleCustomerKhata(hotelId, actorUserId, input = {}) {
    const customerPhone = this.normalizePhone(input.customerPhone);
    if (!customerPhone) {
      throw new BadRequestError('Valid 10-digit customer mobile number is required.');
    }
    const amountCents = Math.round(Number(input.amount || 0) * 100);
    if (!Number.isFinite(amountCents) || amountCents <= 0) {
      throw new BadRequestError('Payment amount must be greater than 0.');
    }

    let customerName = String(input.customerName || '').trim();
    if (!customerName) {
      const prev = await KhataEntry.findOne({
        where: { hotelId, customerPhone },
        order: [['createdAt', 'DESC']],
      });
      customerName = prev?.customerName || 'Regular Customer';
    }

    const entry = await KhataEntry.create({
      hotelId,
      orderId: null,
      orderNumber: null,
      customerName,
      customerPhone,
      entryType: 'CREDIT',
      amount: (amountCents / 100).toFixed(2),
      paymentMethod: String(input.paymentMethod || 'CASH').toUpperCase(),
      note: String(input.note || '').trim() || 'Khata payment received',
      recordedByUserId: actorUserId,
    });

    return entry;
  }

  async getCustomerKhataStatement(hotelId, rawPhone) {
    const phone = this.normalizePhone(rawPhone);
    if (!phone) {
      throw new BadRequestError('Valid 10-digit mobile number is required.');
    }
    const result = await this.listVendorKhata(hotelId, { phone });
    const customer = result.customers[0] || {
      customerName: null,
      customerPhone: phone,
      totalDebit: '0.00',
      totalCredit: '0.00',
      balance: '0.00',
      isSettled: true,
      lastEntryAt: null,
      entries: [],
    };
    return customer;
  }
}

const khataService = new KhataService();

module.exports = { KhataService, khataService };
