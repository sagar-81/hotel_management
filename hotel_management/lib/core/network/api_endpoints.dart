/// Centralized REST API endpoints for the HotelFlow Node.js + Sequelize + MySQL backend.
abstract final class ApiEndpoints {
  // Auth
  static const String adminLogin = '/auth/admin/login';
  static const String vendorLogin = '/auth/vendor/login';
  static const String login = '/auth/customer/login';
  static const String registerCustomer = '/auth/customer/register';
  static const String forgotPassword = '/auth/forgot-password';
  static const String refreshToken = '/auth/refresh';
  static const String logout = '/auth/logout';
  static const String me = '/auth/me';

  // Super Admin
  static const String adminDashboard = '/admin/dashboard';
  static const String adminHotels = '/admin/hotels';
  static const String adminOrders = '/admin/orders';
  static const String adminSubscriptions = '/admin/subscriptions';
  static const String adminSubscriptionPlans = '/admin/subscriptions/plans';
  static const String adminTransactions = '/admin/transactions';
  static const String adminRevenueReport = '/admin/reports/revenue';
  static const String adminAuditLogs = '/admin/audit-logs';
  static const String adminPlatformFeatures = '/admin/features/platform';
  static const String adminSettingsContact = '/admin/settings/contact';
  static const String adminChats = '/admin/chats';

  // Hotel Vendor
  static const String vendorDashboard = '/vendor/dashboard';
  static const String vendorProfile = '/vendor/profile';
  static const String vendorCategories = '/vendor/categories';
  static const String vendorMenuProducts = '/vendor/products';
  static const String vendorTablesQr = '/vendor/tables';
  static const String vendorOrders = '/vendor/orders';
  static const String vendorPayments = '/vendor/payments';
  static const String vendorNotifications = '/vendor/notifications';
  static const String vendorSalesReport = '/vendor/reports/sales';
  static const String vendorPlatformContact = '/vendor/platform-contact';
  static const String vendorPolicies = '/vendor/policies';
  static const String vendorFaqs = '/vendor/faqs';
  static const String vendorFeedback = '/vendor/feedback';
  static const String vendorKitchenStaff = '/vendor/kitchen-staff';
  static const String vendorWaiters = '/vendor/waiters';
  static const String vendorKhata = '/vendor/khata';
  static const String vendorKhataSettle = '/vendor/khata/settle';
  static const String vendorGalla = '/vendor/galla';
  static const String vendorGallaOpening = '/vendor/galla/opening';
  static const String vendorGallaExpenses = '/vendor/galla/expenses';
  static const String vendorGallaClose = '/vendor/galla/close';
  static const String vendorStaffPayroll = '/vendor/staff-payroll';
  static const String vendorStaffAttendance = '/vendor/staff-payroll/attendance';
  static const String vendorStaffAdvances = '/vendor/staff-payroll/advances';
  static const String vendorStaffSalary = '/vendor/staff-payroll/salary';
  static const String vendorGuestRecall = '/vendor/guests/recall';
  static const String vendorSubVendors = '/vendor/sub-vendors';
  static const String vendorTranslateDish = '/vendor/products/translate-local';
  static const String vendorSupportTickets = '/vendor/support/tickets';
  static const String vendorAdminChatMessages = '/vendor/admin-chat/messages';
  static const String vendorAdminChatRead = '/vendor/admin-chat/read';

  // Public & Customer
  static const String publicQr = '/public/qr';
  static const String publicHotels = '/public/hotels';
  static const String publicProducts = '/public/products';
  static const String customerOrders = '/customer/orders';
  static const String customerPayments = '/customer/payments';
  static const String customerPaymentVerify = '/customer/payments/verify';
  static const String customerFeedback = '/customer/feedback';
  static const String customerSupportTickets = '/customer/support/tickets';
}
