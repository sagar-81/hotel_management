const { Op } = require('sequelize');
const { BadRequestError, NotFoundError } = require('../../core/errors/AppError');
const {
  KitchenStaff,
  StaffAdvance,
  StaffAttendance,
  Waiter,
} = require('../../database/models');

class StaffPayrollService {
  _todayIstDate() {
    const now = new Date();
    const istMs = now.getTime() + 5.5 * 60 * 60 * 1000;
    return new Date(istMs).toISOString().slice(0, 10);
  }

  _normalizeMonth(raw) {
    const clean = String(raw || '').trim();
    if (/^\d{4}-\d{2}$/.test(clean)) return clean;
    return this._todayIstDate().slice(0, 7);
  }

  _normalizeDate(raw) {
    const clean = String(raw || '').trim();
    if (/^\d{4}-\d{2}-\d{2}$/.test(clean)) return clean;
    return this._todayIstDate();
  }

  async getPayrollSummary(hotelId, { month, date } = {}) {
    const monthStr = this._normalizeMonth(month);
    const dateStr = this._normalizeDate(date);
    const [year, mon] = monthStr.split('-').map(Number);
    const daysInMonth = new Date(year, mon, 0).getDate();
    const monthStart = `${monthStr}-01`;
    const monthEnd = `${monthStr}-${String(daysInMonth).padStart(2, '0')}`;

    const [waiters, kitchenStaff, attendances, advances] = await Promise.all([
      Waiter.findAll({
        where: { hotelId, isActive: true },
        order: [['name', 'ASC']],
      }),
      KitchenStaff.findAll({
        where: { hotelId, isActive: true },
        order: [['name', 'ASC']],
      }),
      StaffAttendance.findAll({
        where: {
          hotelId,
          attendanceDate: { [Op.between]: [monthStart, monthEnd] },
        },
      }),
      StaffAdvance.findAll({
        where: {
          hotelId,
          advanceDate: { [Op.between]: [monthStart, monthEnd] },
        },
        order: [['advanceDate', 'DESC'], ['createdAt', 'DESC']],
      }),
    ]);

    const attByStaff = new Map();
    for (const a of attendances) {
      const key = `${a.staffType}:${a.staffId}`;
      if (!attByStaff.has(key)) attByStaff.set(key, []);
      attByStaff.get(key).push(a);
    }

    const advByStaff = new Map();
    for (const adv of advances) {
      const key = `${adv.staffType}:${adv.staffId}`;
      advByStaff.set(key, (advByStaff.get(key) || 0) + Number(adv.amount || 0));
    }

    const allMembers = [
      ...waiters.map((w) => ({
        staffType: 'WAITER',
        staffId: w.id,
        name: w.name,
        phone: w.phone,
        roleLabel: 'Waiter',
        monthlySalary: Number(w.monthlySalary || 0),
      })),
      ...kitchenStaff.map((k) => ({
        staffType: 'KITCHEN',
        staffId: k.id,
        name: k.name,
        phone: k.phone,
        roleLabel: k.roleLabel || 'Kitchen Cook',
        monthlySalary: Number(k.monthlySalary || 0),
      })),
    ];

    let totalPayrollNet = 0;
    let totalAdvancesMonth = 0;
    let totalBaseSalary = 0;
    let totalEarnedSalary = 0;

    const staff = allMembers.map((m) => {
      const key = `${m.staffType}:${m.staffId}`;
      const rows = attByStaff.get(key) || [];
      let presentDays = 0;
      let halfDays = 0;
      let absentDays = 0;
      let todayStatus = null;
      const dailyRecords = {};

      for (const r of rows) {
        dailyRecords[r.attendanceDate] = r.status;
        if (r.attendanceDate === dateStr) todayStatus = r.status;
        if (r.status === 'PRESENT') presentDays++;
        else if (r.status === 'HALF_DAY') halfDays++;
        else if (r.status === 'ABSENT') absentDays++;
      }

      const effectiveDays = presentDays + halfDays * 0.5;
      const perDay = m.monthlySalary > 0 ? m.monthlySalary / daysInMonth : 0;
      const earnedSalary = effectiveDays * perDay;
      const leaveDeduction = (absentDays + halfDays * 0.5) * perDay;
      const advancesTaken = advByStaff.get(key) || 0;
      const netPayable = earnedSalary - advancesTaken;

      totalBaseSalary += m.monthlySalary;
      totalEarnedSalary += earnedSalary;
      totalPayrollNet += netPayable;
      totalAdvancesMonth += advancesTaken;

      return {
        ...m,
        monthlySalary: m.monthlySalary.toFixed(2),
        perDaySalary: perDay.toFixed(2),
        daysInMonth,
        todayStatus,
        dailyRecords,
        presentDays,
        halfDays,
        absentDays,
        leaveDays: absentDays,
        effectiveDays,
        leaveDeduction: leaveDeduction.toFixed(2),
        earnedSalary: earnedSalary.toFixed(2),
        totalAdvances: advancesTaken.toFixed(2),
        netPayable: netPayable.toFixed(2),
      };
    });

    return {
      month: monthStr,
      date: dateStr,
      daysInMonth,
      summary: {
        staffCount: staff.length,
        daysInMonth,
        presentToday: staff.filter((s) => s.todayStatus === 'PRESENT').length,
        halfDayToday: staff.filter((s) => s.todayStatus === 'HALF_DAY').length,
        absentToday: staff.filter((s) => s.todayStatus === 'ABSENT').length,
        totalBaseSalary: totalBaseSalary.toFixed(2),
        totalEarnedSalary: totalEarnedSalary.toFixed(2),
        totalAdvancesMonth: totalAdvancesMonth.toFixed(2),
        totalNetPayable: totalPayrollNet.toFixed(2),
      },
      staff,
      recentAdvances: advances.slice(0, 30),
    };
  }

  async _resolveStaff(hotelId, staffType, staffId) {
    const type = String(staffType || '').toUpperCase();
    const model = type === 'KITCHEN' ? KitchenStaff : Waiter;
    const member = await model.findOne({ where: { id: staffId, hotelId } });
    if (!member) {
      throw new NotFoundError('Staff member not found for this hotel');
    }
    return { type: type === 'KITCHEN' ? 'KITCHEN' : 'WAITER', member };
  }

  async markAttendance(hotelId, input) {
    const { type, member } = await this._resolveStaff(
      hotelId,
      input.staffType,
      input.staffId,
    );
    const dateStr = this._normalizeDate(input.date);
    const currentMonth = this._todayIstDate().slice(0, 7);
    if (dateStr.slice(0, 7) !== currentMonth) {
      throw new BadRequestError(
        'Old or future months cannot be modified. Only the current month can be updated.',
      );
    }
    const status = String(input.status || 'PRESENT').toUpperCase();
    if (!['PRESENT', 'HALF_DAY', 'ABSENT'].includes(status)) {
      throw new BadRequestError('Invalid attendance status');
    }

    const existing = await StaffAttendance.findOne({
      where: {
        hotelId,
        staffType: type,
        staffId: member.id,
        attendanceDate: dateStr,
      },
    });
    if (existing) {
      await existing.update({ status, staffName: member.name });
    } else {
      await StaffAttendance.create({
        hotelId,
        staffType: type,
        staffId: member.id,
        staffName: member.name,
        attendanceDate: dateStr,
        status,
      });
    }

    return this.getPayrollSummary(hotelId, {
      month: dateStr.slice(0, 7),
      date: dateStr,
    });
  }

  async addAdvance(hotelId, actorUserId, input) {
    const { type, member } = await this._resolveStaff(
      hotelId,
      input.staffType,
      input.staffId,
    );
    const amt = Number(input.amount || 0);
    if (!Number.isFinite(amt) || amt <= 0) {
      throw new BadRequestError('Advance amount must be greater than 0');
    }
    const dateStr = this._normalizeDate(input.date);
    const currentMonth = this._todayIstDate().slice(0, 7);
    if (dateStr.slice(0, 7) !== currentMonth) {
      throw new BadRequestError(
        'Old or future months cannot be modified. Advances can only be added in the current month.',
      );
    }

    await StaffAdvance.create({
      hotelId,
      staffType: type,
      staffId: member.id,
      staffName: member.name,
      amount: amt.toFixed(2),
      advanceDate: dateStr,
      note: input.note ? String(input.note).trim() : null,
      recordedByUserId: actorUserId,
    });

    return this.getPayrollSummary(hotelId, {
      month: dateStr.slice(0, 7),
      date: dateStr,
    });
  }

  async updateMonthlySalary(hotelId, input) {
    const { member } = await this._resolveStaff(
      hotelId,
      input.staffType,
      input.staffId,
    );
    const salary = Number(input.monthlySalary || 0);
    if (!Number.isFinite(salary) || salary < 0) {
      throw new BadRequestError('Monthly salary must be 0 or greater');
    }
    await member.update({ monthlySalary: salary.toFixed(2) });
    return { id: member.id, monthlySalary: salary.toFixed(2) };
  }
}

const staffPayrollService = new StaffPayrollService();

module.exports = { StaffPayrollService, staffPayrollService };
