const { GallaService } = require('../../src/modules/galla/galla.service');
const { StaffPayrollService } = require('../../src/modules/staff-payroll/staff-payroll.service');
const { translateDishToLocal } = require('../../src/modules/menu/services/dish-translator.service');
const {
  DailyGallaClosing,
  HotelExpense,
  KitchenStaff,
  Order,
  StaffAdvance,
  StaffAttendance,
  Waiter,
} = require('../../src/database/models');

const HOTEL_ID = 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa';

describe('Boom Differentiator Features (Galla, Staff Payroll, Dish Translator)', () => {
  afterEach(() => {
    vi.restoreAllMocks();
  });

  it('computes Daily Galla expected drawer cash and net profit accurately', async () => {
    vi.spyOn(Order, 'findAll').mockResolvedValue([
      { totalAmount: '1000.00', isCredit: false, paymentMethod: 'CASH', paymentSplit: null },
      { totalAmount: '500.00', isCredit: false, paymentMethod: 'UPI', paymentSplit: null },
      { totalAmount: '300.00', isCredit: true, paymentMethod: 'KHATA', paymentSplit: null },
    ]);
    vi.spyOn(HotelExpense, 'findAll').mockResolvedValue([
      { amount: '250.00', paymentMode: 'CASH' },
      { amount: '100.00', paymentMode: 'UPI' },
    ]);
    vi.spyOn(DailyGallaClosing, 'findOne').mockResolvedValue({
      openingCash: '500.00',
      isClosed: false,
      actualDrawerCash: null,
    });
    vi.spyOn(DailyGallaClosing, 'findAll').mockResolvedValue([]);

    const svc = new GallaService();
    const res = await svc.getDailyGalla(HOTEL_ID, '2026-12-19');

    expect(res.summary.cashSales).toBe('1000.00');
    expect(res.summary.upiSales).toBe('500.00');
    expect(res.summary.khataGiven).toBe('300.00');
    expect(res.summary.cashExpenses).toBe('250.00');
    expect(res.summary.expectedDrawerCash).toBe('1250.00'); // 500 + 1000 - 250
    expect(res.summary.netProfit).toBe('1150.00'); // (1000 + 500) - (250 + 100)
  });

  it('calculates monthly staff salary minus mid-month Uchal advances', async () => {
    vi.spyOn(Waiter, 'findAll').mockResolvedValue([
      { id: 'w-1', name: 'Ramesh', phone: '9876543210', monthlySalary: '15000.00' },
    ]);
    vi.spyOn(KitchenStaff, 'findAll').mockResolvedValue([]);
    vi.spyOn(StaffAttendance, 'findAll').mockResolvedValue([
      { staffType: 'WAITER', staffId: 'w-1', attendanceDate: '2026-12-01', status: 'PRESENT' },
      { staffType: 'WAITER', staffId: 'w-1', attendanceDate: '2026-12-02', status: 'PRESENT' },
      { staffType: 'WAITER', staffId: 'w-1', attendanceDate: '2026-12-03', status: 'HALF_DAY' },
    ]);
    vi.spyOn(StaffAdvance, 'findAll').mockResolvedValue([
      { staffType: 'WAITER', staffId: 'w-1', amount: '500.00' },
    ]);

    const svc = new StaffPayrollService();
    const res = await svc.getPayrollSummary(HOTEL_ID, {
      month: '2026-12',
      date: '2026-12-03',
    });

    expect(res.staff[0].effectiveDays).toBe(2.5);
    expect(res.staff[0].earnedSalary).toBe('1250.00'); // (15000/30) * 2.5
    expect(res.staff[0].netPayable).toBe('750.00'); // 1250 - 500
  });

  it('translates Indian dish names into Marathi/Hindi Devanagari script', () => {
    const out = translateDishToLocal('Paneer Tikka Masala');
    expect(out.nameLocal).toBe('पनीर टिक्का मसाला');
    expect(out.translatedWords).toBe(3);

    const out2 = translateDishToLocal('Veg Kolhapuri');
    expect(out2.nameLocal).toBe('व्हेज कोल्हापुरी');
  });
});
