const { sequelize } = require('../../config/database');
const { AuditLog } = require('./AuditLog');
const { Category } = require('./Category');
const { Coupon } = require('./Coupon');
const { CustomerFeedback } = require('./CustomerFeedback');
const { DailyGallaClosing } = require('./DailyGallaClosing');
const { DiningTable } = require('./DiningTable');
const { Hotel } = require('./Hotel');
const { HotelExpense } = require('./HotelExpense');
const { HotelFaq } = require('./HotelFaq');
const { HotelFeatureOverride } = require('./HotelFeatureOverride');
const { HotelPaymentGatewayConfig } = require('./HotelPaymentGatewayConfig');
const { HotelUser } = require('./HotelUser');
const { KhataEntry } = require('./KhataEntry');
const { KitchenStaff } = require('./KitchenStaff');
const { Waiter } = require('./Waiter');
const { Notification } = require('./Notification');
const { Order } = require('./Order');
const { OrderItem } = require('./OrderItem');
const { PaymentTransaction } = require('./PaymentTransaction');
const { PaymentWebhookEvent } = require('./PaymentWebhookEvent');
const { PlatformSetting } = require('./PlatformSetting');
const { Product } = require('./Product');
const { ProductRating } = require('./ProductRating');
const { QrCode } = require('./QrCode');
const { Receipt } = require('./Receipt');
const { RefreshToken } = require('./RefreshToken');
const { StaffAdvance } = require('./StaffAdvance');
const { StaffAttendance } = require('./StaffAttendance');
const { Subscription } = require('./Subscription');
const { SubscriptionHistory } = require('./SubscriptionHistory');
const { SubscriptionPlan } = require('./SubscriptionPlan');
const { SupportMessage } = require('./SupportMessage');
const { SupportTicket } = require('./SupportTicket');
const { User } = require('./User');

let associationsInitialized = false;

function initializeAssociations() {
  if (associationsInitialized) {
    return;
  }

  // Hotel <-> User through HotelUser
  Hotel.belongsToMany(User, {
    through: HotelUser,
    foreignKey: 'hotelId',
    otherKey: 'userId',
    as: 'users',
  });

  User.belongsToMany(Hotel, {
    through: HotelUser,
    foreignKey: 'userId',
    otherKey: 'hotelId',
    as: 'hotels',
  });

  HotelUser.belongsTo(Hotel, { foreignKey: 'hotelId', as: 'hotel' });
  HotelUser.belongsTo(User, { foreignKey: 'userId', as: 'user' });
  Hotel.hasMany(HotelUser, { foreignKey: 'hotelId', as: 'hotelUsers' });
  User.hasMany(HotelUser, { foreignKey: 'userId', as: 'hotelMemberships' });

  // User <-> RefreshToken
  User.hasMany(RefreshToken, { foreignKey: 'userId', as: 'refreshTokens' });
  RefreshToken.belongsTo(User, { foreignKey: 'userId', as: 'user' });

  // Hotel <-> Subscription <-> SubscriptionPlan
  Hotel.hasMany(Subscription, { foreignKey: 'hotelId', as: 'subscriptions' });
  Subscription.belongsTo(Hotel, { foreignKey: 'hotelId', as: 'hotel' });

  SubscriptionPlan.hasMany(Subscription, {
    foreignKey: 'planId',
    as: 'subscriptions',
  });
  Subscription.belongsTo(SubscriptionPlan, {
    foreignKey: 'planId',
    as: 'plan',
  });

  // Subscription <-> SubscriptionHistory
  Hotel.hasMany(SubscriptionHistory, {
    foreignKey: 'hotelId',
    as: 'subscriptionHistory',
  });
  SubscriptionHistory.belongsTo(Hotel, { foreignKey: 'hotelId', as: 'hotel' });

  Subscription.hasMany(SubscriptionHistory, {
    foreignKey: 'subscriptionId',
    as: 'history',
  });
  SubscriptionHistory.belongsTo(Subscription, {
    foreignKey: 'subscriptionId',
    as: 'subscription',
  });

  SubscriptionHistory.belongsTo(SubscriptionPlan, {
    foreignKey: 'fromPlanId',
    as: 'fromPlan',
  });
  SubscriptionHistory.belongsTo(SubscriptionPlan, {
    foreignKey: 'toPlanId',
    as: 'toPlan',
  });

  // Hotel <-> Feature Overrides & Payment Gateway Configs
  Hotel.hasMany(HotelFeatureOverride, {
    foreignKey: 'hotelId',
    as: 'featureOverrides',
  });
  HotelFeatureOverride.belongsTo(Hotel, { foreignKey: 'hotelId', as: 'hotel' });

  Hotel.hasMany(HotelPaymentGatewayConfig, {
    foreignKey: 'hotelId',
    as: 'paymentGatewayConfigs',
  });
  HotelPaymentGatewayConfig.belongsTo(Hotel, {
    foreignKey: 'hotelId',
    as: 'hotel',
  });

  // User <-> AuditLog
  User.hasMany(AuditLog, { foreignKey: 'adminUserId', as: 'auditLogs' });
  AuditLog.belongsTo(User, { foreignKey: 'adminUserId', as: 'adminUser' });

  // Hotel <-> Categories & Products
  Hotel.hasMany(Category, { foreignKey: 'hotelId', as: 'categories' });
  Category.belongsTo(Hotel, { foreignKey: 'hotelId', as: 'hotel' });

  Category.hasMany(Product, { foreignKey: 'categoryId', as: 'products' });
  Product.belongsTo(Category, { foreignKey: 'categoryId', as: 'category' });
  Hotel.hasMany(Product, { foreignKey: 'hotelId', as: 'products' });
  Product.belongsTo(Hotel, { foreignKey: 'hotelId', as: 'hotel' });

  // Hotel <-> DiningTable <-> QrCode
  Hotel.hasMany(DiningTable, { foreignKey: 'hotelId', as: 'tables' });
  DiningTable.belongsTo(Hotel, { foreignKey: 'hotelId', as: 'hotel' });

  DiningTable.hasMany(QrCode, { foreignKey: 'tableId', as: 'qrCodes' });
  QrCode.belongsTo(DiningTable, { foreignKey: 'tableId', as: 'table' });
  Hotel.hasMany(QrCode, { foreignKey: 'hotelId', as: 'qrCodes' });
  QrCode.belongsTo(Hotel, { foreignKey: 'hotelId', as: 'hotel' });

  // Hotel <-> Order <-> OrderItem
  Hotel.hasMany(Order, { foreignKey: 'hotelId', as: 'orders' });
  Order.belongsTo(Hotel, { foreignKey: 'hotelId', as: 'hotel' });
  DiningTable.hasMany(Order, { foreignKey: 'tableId', as: 'orders' });
  Order.belongsTo(DiningTable, { foreignKey: 'tableId', as: 'table' });
  User.hasMany(Order, { foreignKey: 'customerId', as: 'orders' });
  Order.belongsTo(User, { foreignKey: 'customerId', as: 'customer' });

  Order.hasMany(OrderItem, { foreignKey: 'orderId', as: 'items' });
  OrderItem.belongsTo(Order, { foreignKey: 'orderId', as: 'order' });
  Product.hasMany(OrderItem, { foreignKey: 'productId', as: 'orderItems' });
  OrderItem.belongsTo(Product, { foreignKey: 'productId', as: 'product' });

  // Payments & Receipts
  Hotel.hasMany(PaymentTransaction, { foreignKey: 'hotelId', as: 'transactions' });
  PaymentTransaction.belongsTo(Hotel, { foreignKey: 'hotelId', as: 'hotel' });
  Order.hasMany(PaymentTransaction, { foreignKey: 'orderId', as: 'transactions' });
  PaymentTransaction.belongsTo(Order, { foreignKey: 'orderId', as: 'order' });

  Order.hasOne(Receipt, { foreignKey: 'orderId', as: 'receipt' });
  Receipt.belongsTo(Order, { foreignKey: 'orderId', as: 'order' });
  PaymentTransaction.hasOne(Receipt, { foreignKey: 'paymentTransactionId', as: 'receipt' });
  Receipt.belongsTo(PaymentTransaction, { foreignKey: 'paymentTransactionId', as: 'transaction' });

  // Product <-> ProductRating
  Product.hasMany(ProductRating, { foreignKey: 'productId', as: 'ratings' });
  ProductRating.belongsTo(Product, { foreignKey: 'productId', as: 'product' });
  Order.hasMany(ProductRating, { foreignKey: 'orderId', as: 'productRatings' });
  ProductRating.belongsTo(Order, { foreignKey: 'orderId', as: 'order' });

  // FAQs, Feedback & Support Chat
  Hotel.hasMany(HotelFaq, { foreignKey: 'hotelId', as: 'faqs' });
  HotelFaq.belongsTo(Hotel, { foreignKey: 'hotelId', as: 'hotel' });

  Hotel.hasMany(CustomerFeedback, { foreignKey: 'hotelId', as: 'feedback' });
  CustomerFeedback.belongsTo(Hotel, { foreignKey: 'hotelId', as: 'hotel' });

  Hotel.hasMany(SupportTicket, { foreignKey: 'hotelId', as: 'supportTickets' });
  SupportTicket.belongsTo(Hotel, { foreignKey: 'hotelId', as: 'hotel' });
  SupportTicket.hasMany(SupportMessage, { foreignKey: 'ticketId', as: 'messages' });
  SupportMessage.belongsTo(SupportTicket, { foreignKey: 'ticketId', as: 'ticket' });

  // Hotel <-> Notification
  Hotel.hasMany(Notification, { foreignKey: 'hotelId', as: 'notifications' });
  Notification.belongsTo(Hotel, { foreignKey: 'hotelId', as: 'hotel' });

  // Hotel <-> Coupon
  Hotel.hasMany(Coupon, { foreignKey: 'hotelId', as: 'coupons' });
  Coupon.belongsTo(Hotel, { foreignKey: 'hotelId', as: 'hotel' });

  // Hotel <-> KitchenStaff <-> User
  Hotel.hasMany(KitchenStaff, { foreignKey: 'hotelId', as: 'kitchenStaff' });
  KitchenStaff.belongsTo(Hotel, { foreignKey: 'hotelId', as: 'hotel' });
  User.hasOne(KitchenStaff, { foreignKey: 'userId', as: 'kitchenProfile' });
  KitchenStaff.belongsTo(User, { foreignKey: 'userId', as: 'user' });

  // Hotel <-> Waiter <-> Order / DiningTable / User
  Hotel.hasMany(Waiter, { foreignKey: 'hotelId', as: 'waiters' });
  Waiter.belongsTo(Hotel, { foreignKey: 'hotelId', as: 'hotel' });
  User.hasOne(Waiter, { foreignKey: 'userId', as: 'waiterProfile' });
  Waiter.belongsTo(User, { foreignKey: 'userId', as: 'user' });
  Waiter.hasMany(Order, { foreignKey: 'waiterId', as: 'orders' });
  Order.belongsTo(Waiter, { foreignKey: 'waiterId', as: 'waiter' });
  Waiter.hasMany(DiningTable, { foreignKey: 'defaultWaiterId', as: 'assignedTables' });
  DiningTable.belongsTo(Waiter, { foreignKey: 'defaultWaiterId', as: 'defaultWaiter' });

  // Hotel <-> KhataEntry <-> Order
  Hotel.hasMany(KhataEntry, { foreignKey: 'hotelId', as: 'khataEntries' });
  KhataEntry.belongsTo(Hotel, { foreignKey: 'hotelId', as: 'hotel' });
  Order.hasMany(KhataEntry, { foreignKey: 'orderId', as: 'khataEntries' });
  KhataEntry.belongsTo(Order, { foreignKey: 'orderId', as: 'order' });

  // Hotel <-> Galla & Staff Payroll
  Hotel.hasMany(HotelExpense, { foreignKey: 'hotelId', as: 'expenses' });
  HotelExpense.belongsTo(Hotel, { foreignKey: 'hotelId', as: 'hotel' });
  Hotel.hasMany(DailyGallaClosing, { foreignKey: 'hotelId', as: 'gallaClosings' });
  DailyGallaClosing.belongsTo(Hotel, { foreignKey: 'hotelId', as: 'hotel' });
  Hotel.hasMany(StaffAttendance, { foreignKey: 'hotelId', as: 'staffAttendances' });
  StaffAttendance.belongsTo(Hotel, { foreignKey: 'hotelId', as: 'hotel' });
  Hotel.hasMany(StaffAdvance, { foreignKey: 'hotelId', as: 'staffAdvances' });
  StaffAdvance.belongsTo(Hotel, { foreignKey: 'hotelId', as: 'hotel' });

  associationsInitialized = true;
}

initializeAssociations();

module.exports = {
  sequelize,
  User,
  Hotel,
  HotelUser,
  RefreshToken,
  SubscriptionPlan,
  Subscription,
  SubscriptionHistory,
  AuditLog,
  PlatformSetting,
  HotelFeatureOverride,
  HotelPaymentGatewayConfig,
  Category,
  Coupon,
  Product,
  ProductRating,
  HotelFaq,
  HotelExpense,
  DailyGallaClosing,
  KhataEntry,
  KitchenStaff,
  StaffAdvance,
  StaffAttendance,
  Waiter,
  CustomerFeedback,
  SupportTicket,
  SupportMessage,
  Notification,
  DiningTable,
  QrCode,
  Order,
  OrderItem,
  PaymentTransaction,
  PaymentWebhookEvent,
  Receipt,
  initializeAssociations,
};
