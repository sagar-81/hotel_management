const { Op } = require('sequelize');
const { BadRequestError, NotFoundError } = require('../../core/errors/AppError');
const { OrderStatus } = require('../../core/constants/roles');
const {
  DailyGallaClosing,
  HotelExpense,
  Order,
} = require('../../database/models');

class GallaService {
  _todayIstDate() {
    const now = new Date();
    const istMs = now.getTime() + 5.5 * 60 * 60 * 1000;
    return new Date(istMs).toISOString().slice(0, 10);
  }

  _istDayBounds(dateStr) {
    const clean = /^\d{4}-\d{2}-\d{2}$/.test(String(dateStr || '').trim())
      ? String(dateStr).trim()
      : this._todayIstDate();
    const start = new Date(`${clean}T00:00:00.000+05:30`);
    const end = new Date(`${clean}T23:59:59.999+05:30`);
    return { dateStr: clean, start, end };
  }

  async getDailyGalla(hotelId, dateInput) {
    const { dateStr, start, end } = this._istDayBounds(dateInput);

    const [paidOrders, expenses, closing, history] = await Promise.all([
      Order.findAll({
        where: {
          hotelId,
          status: OrderStatus.PAID,
          updatedAt: { [Op.between]: [start, end] },
        },
        attributes: [
          'id',
          'totalAmount',
          'isCredit',
          'paymentMethod',
          'paymentSplit',
        ],
      }),
      HotelExpense.findAll({
        where: { hotelId, expenseDate: dateStr },
        order: [['createdAt', 'DESC']],
      }),
      DailyGallaClosing.findOne({
        where: { hotelId, businessDate: dateStr },
      }),
      DailyGallaClosing.findAll({
        where: { hotelId },
        order: [['businessDate', 'DESC']],
        limit: 14,
      }),
    ]);

    let cashSalesCents = 0;
    let upiSalesCents = 0;
    let khataGivenCents = 0;
    let cashOrderCount = 0;
    let upiOrderCount = 0;
    let splitOrderCount = 0;
    let khataOrderCount = 0;

    for (const o of paidOrders) {
      const totalCents = Math.round(Number(o.totalAmount || 0) * 100);
      if (o.isCredit || String(o.paymentMethod || '').toUpperCase() === 'KHATA') {
        khataGivenCents += totalCents;
        khataOrderCount++;
        continue;
      }
      const split = o.paymentSplit;
      if (split && typeof split === 'object') {
        const cashPart = Math.round(Number(split.cashAmount || 0) * 100);
        const upiPart = Math.round(Number(split.upiAmount || 0) * 100);
        if (cashPart > 0 || upiPart > 0) {
          cashSalesCents += cashPart;
          upiSalesCents += upiPart;
          splitOrderCount++;
          if (cashPart > 0) cashOrderCount++;
          if (upiPart > 0) upiOrderCount++;
          continue;
        }
      }
      const method = String(o.paymentMethod || '').toUpperCase();
      if (method === 'UPI' || method === 'ONLINE' || method === 'RAZORPAY' || method === 'CARD') {
        upiSalesCents += totalCents;
        upiOrderCount++;
      } else {
        cashSalesCents += totalCents;
        cashOrderCount++;
      }
    }

    let cashExpensesCents = 0;
    let upiExpensesCents = 0;
    for (const exp of expenses) {
      const amtCents = Math.round(Number(exp.amount || 0) * 100);
      if (exp.paymentMode === 'UPI') {
        upiExpensesCents += amtCents;
      } else {
        cashExpensesCents += amtCents;
      }
    }

    const openingCashCents = Math.round(Number(closing?.openingCash || 0) * 100);
    const expectedDrawerCashCents =
      openingCashCents + cashSalesCents - cashExpensesCents;
    const totalCollectedSalesCents = cashSalesCents + upiSalesCents;
    const totalExpensesCents = cashExpensesCents + upiExpensesCents;
    const netProfitCents = totalCollectedSalesCents - totalExpensesCents;

    return {
      date: dateStr,
      summary: {
        openingCash: (openingCashCents / 100).toFixed(2),
        cashSales: (cashSalesCents / 100).toFixed(2),
        upiSales: (upiSalesCents / 100).toFixed(2),
        totalCollectedSales: (totalCollectedSalesCents / 100).toFixed(2),
        khataGiven: (khataGivenCents / 100).toFixed(2),
        cashOrderCount,
        upiOrderCount,
        splitOrderCount,
        khataOrderCount,
        totalPaidOrderCount: paidOrders.length,
        cashExpenses: (cashExpensesCents / 100).toFixed(2),
        upiExpenses: (upiExpensesCents / 100).toFixed(2),
        totalExpenses: (totalExpensesCents / 100).toFixed(2),
        expectedDrawerCash: (expectedDrawerCashCents / 100).toFixed(2),
        actualDrawerCash:
          closing?.actualDrawerCash != null
            ? Number(closing.actualDrawerCash).toFixed(2)
            : null,
        variance:
          closing?.isClosed && closing?.actualDrawerCash != null
            ? (
                Number(closing.actualDrawerCash) -
                expectedDrawerCashCents / 100
              ).toFixed(2)
            : '0.00',
        netProfit: (netProfitCents / 100).toFixed(2),
        isClosed: Boolean(closing?.isClosed),
        closingNote: closing?.note || null,
      },
      expenses,
      history,
    };
  }

  async setOpeningCash(hotelId, dateInput, openingCashInput) {
    const { dateStr } = this._istDayBounds(dateInput);
    const amt = Number(openingCashInput || 0);
    if (!Number.isFinite(amt) || amt < 0) {
      throw new BadRequestError('Opening cash must be 0 or greater');
    }

    const existing = await DailyGallaClosing.findOne({
      where: { hotelId, businessDate: dateStr },
    });
    if (existing) {
      await existing.update({ openingCash: amt.toFixed(2) });
    } else {
      await DailyGallaClosing.create({
        hotelId,
        businessDate: dateStr,
        openingCash: amt.toFixed(2),
      });
    }
    return this.getDailyGalla(hotelId, dateStr);
  }

  async addExpense(hotelId, actorUserId, input) {
    const amt = Number(input.amount || 0);
    if (!Number.isFinite(amt) || amt <= 0) {
      throw new BadRequestError('Expense amount must be greater than 0');
    }
    const title = String(input.title || '').trim();
    if (title.length < 2) {
      throw new BadRequestError('Expense title is required');
    }
    const { dateStr } = this._istDayBounds(input.expenseDate);
    await HotelExpense.create({
      hotelId,
      category: String(input.category || 'Mandi / Vegetables').trim(),
      title,
      amount: amt.toFixed(2),
      paymentMode: String(input.paymentMode || 'CASH').toUpperCase() === 'UPI'
        ? 'UPI'
        : 'CASH',
      expenseDate: dateStr,
      note: input.note ? String(input.note).trim() : null,
      recordedByUserId: actorUserId,
    });
    return this.getDailyGalla(hotelId, dateStr);
  }

  async deleteExpense(hotelId, expenseId) {
    const exp = await HotelExpense.findOne({ where: { id: expenseId, hotelId } });
    if (!exp) {
      throw new NotFoundError('Expense entry not found');
    }
    const dateStr = exp.expenseDate;
    await exp.destroy();
    return this.getDailyGalla(hotelId, dateStr);
  }

  async closeDailyGalla(hotelId, actorUserId, input) {
    const { dateStr } = this._istDayBounds(input.date);
    const actual = Number(input.actualDrawerCash);
    if (!Number.isFinite(actual) || actual < 0) {
      throw new BadRequestError('Valid counted drawer cash amount is required');
    }

    const current = await this.getDailyGalla(hotelId, dateStr);
    const s = current.summary;
    const expected = Number(s.expectedDrawerCash || 0);
    const variance = actual - expected;

    const existing = await DailyGallaClosing.findOne({
      where: { hotelId, businessDate: dateStr },
    });
    const payload = {
      openingCash: s.openingCash,
      cashSales: s.cashSales,
      upiSales: s.upiSales,
      cashExpenses: s.cashExpenses,
      upiExpenses: s.upiExpenses,
      khataGiven: s.khataGiven,
      expectedDrawerCash: s.expectedDrawerCash,
      actualDrawerCash: actual.toFixed(2),
      variance: variance.toFixed(2),
      netProfit: s.netProfit,
      isClosed: true,
      note: input.note ? String(input.note).trim() : null,
      closedByUserId: actorUserId,
    };

    if (existing) {
      await existing.update(payload);
    } else {
      await DailyGallaClosing.create({
        hotelId,
        businessDate: dateStr,
        ...payload,
      });
    }

    return this.getDailyGalla(hotelId, dateStr);
  }
}

const gallaService = new GallaService();

module.exports = { GallaService, gallaService };
