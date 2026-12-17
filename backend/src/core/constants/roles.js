const UserRole = Object.freeze({
  ADMIN: 'ADMIN',
  HOTEL_VENDOR: 'HOTEL_VENDOR',
  WAITER: 'WAITER',
  KITCHEN_STAFF: 'KITCHEN_STAFF',
  CUSTOMER: 'CUSTOMER',
});

const HotelStatus = Object.freeze({
  PENDING: 'PENDING',
  ACTIVE: 'ACTIVE',
  INACTIVE: 'INACTIVE',
  SUSPENDED: 'SUSPENDED',
});

const PlanType = Object.freeze({
  FREE: 'FREE',
  PAID: 'PAID',
});

const SubscriptionType = Object.freeze({
  FREE: 'FREE',
  PAID: 'PAID',
  TRIAL: 'TRIAL',
});

const BillingCycle = Object.freeze({
  MONTHLY: 'MONTHLY',
  YEARLY: 'YEARLY',
  CUSTOM: 'CUSTOM',
  LIFETIME: 'LIFETIME',
});

const SubscriptionStatus = Object.freeze({
  ACTIVE: 'ACTIVE',
  EXPIRED: 'EXPIRED',
  CANCELLED: 'CANCELLED',
  SUSPENDED: 'SUSPENDED',
});

const SubscriptionHistoryAction = Object.freeze({
  CREATED: 'CREATED',
  ASSIGNED: 'ASSIGNED',
  UPGRADED: 'UPGRADED',
  DOWNGRADED: 'DOWNGRADED',
  EXTENDED: 'EXTENDED',
  RENEWED: 'RENEWED',
  SUSPENDED: 'SUSPENDED',
  REACTIVATED: 'REACTIVATED',
  CANCELLED: 'CANCELLED',
  EXPIRED: 'EXPIRED',
  FREE_GRANTED: 'FREE_GRANTED',
});

const PaymentProvider = Object.freeze({
  RAZORPAY: 'RAZORPAY',
});

const GatewayConfigStatus = Object.freeze({
  UNCONFIGURED: 'UNCONFIGURED',
  CONFIGURED: 'CONFIGURED',
  DISABLED: 'DISABLED',
});

const PaymentStatus = Object.freeze({
  INITIATED: 'INITIATED',
  PENDING: 'PENDING',
  SUCCESS: 'SUCCESS',
  FAILED: 'FAILED',
  REFUNDED: 'REFUNDED',
  PARTIALLY_REFUNDED: 'PARTIALLY_REFUNDED',
});

const PaymentMethod = Object.freeze({
  ONLINE_RAZORPAY: 'ONLINE_RAZORPAY',
  CASH: 'CASH',
});

const TransactionType = Object.freeze({
  ORDER_PAYMENT: 'ORDER_PAYMENT',
  SUBSCRIPTION_PAYMENT: 'SUBSCRIPTION_PAYMENT',
});

const DietaryType = Object.freeze({
  VEG: 'VEG',
  NON_VEG: 'NON_VEG',
  EGG: 'EGG',
  VEGAN: 'VEGAN',
});

const MealCourse = Object.freeze({
  STARTER: 'STARTER',
  MAIN_COURSE: 'MAIN_COURSE',
});

const SpiceLevel = Object.freeze({
  MILD: 'MILD',
  MEDIUM: 'MEDIUM',
  SPICY: 'SPICY',
});

const FeedbackCategory = Object.freeze({
  FOOD: 'FOOD',
  SERVICE: 'SERVICE',
  AMBIENCE: 'AMBIENCE',
  APP: 'APP',
  OTHER: 'OTHER',
});

const SupportTicketStatus = Object.freeze({
  OPEN: 'OPEN',
  IN_PROGRESS: 'IN_PROGRESS',
  RESOLVED: 'RESOLVED',
  CLOSED: 'CLOSED',
});

const ChatChannelType = Object.freeze({
  CUSTOMER_HOTEL: 'CUSTOMER_HOTEL',
  ADMIN_VENDOR: 'ADMIN_VENDOR',
});

const ChatMessageType = Object.freeze({
  TEXT: 'TEXT',
  IMAGE: 'IMAGE',
  STICKER: 'STICKER',
});

const MessageDeliveryStatus = Object.freeze({
  SENT: 'SENT',
  DELIVERED: 'DELIVERED',
  READ: 'READ',
});

const NotificationType = Object.freeze({
  NEW_ORDER: 'NEW_ORDER',
  ORDER_STATUS_UPDATED: 'ORDER_STATUS_UPDATED',
  PAYMENT_RECEIVED: 'PAYMENT_RECEIVED',
  PAYMENT_FAILED: 'PAYMENT_FAILED',
  SUPPORT_MESSAGE: 'SUPPORT_MESSAGE',
  SUBSCRIPTION_EXPIRING: 'SUBSCRIPTION_EXPIRING',
});

const FEATURE_KEYS = Object.freeze([
  'qrMenu',
  'onlineOrdering',
  'tableManagement',
  'kitchenDashboard',
  'waiterDashboard',
  'paymentGateway',
  'onlinePayment',
  'cashPayment',
  'customerManagement',
  'staffManagement',
  'reports',
  'analytics',
  'invoiceGeneration',
  'receiptGeneration',
  'discounts',
  'coupons',
  'notifications',
  'multipleBranches',
]);

const OrderStatus = Object.freeze({
  PENDING: 'PENDING',
  ACCEPTED: 'ACCEPTED',
  PREPARING: 'PREPARING',
  READY: 'READY',
  SERVED: 'SERVED',
  PAYMENT_PENDING: 'PAYMENT_PENDING',
  PAID: 'PAID',
  CANCELLED: 'CANCELLED',
  REJECTED: 'REJECTED',
  REFUND_PENDING: 'REFUND_PENDING',
  REFUNDED: 'REFUNDED',
});

const ALLOWED_ORDER_TRANSITIONS = Object.freeze({
  [OrderStatus.PENDING]: [OrderStatus.ACCEPTED, OrderStatus.REJECTED, OrderStatus.CANCELLED],
  [OrderStatus.ACCEPTED]: [OrderStatus.PREPARING, OrderStatus.PAID, OrderStatus.CANCELLED],
  [OrderStatus.PREPARING]: [OrderStatus.READY, OrderStatus.PAID, OrderStatus.CANCELLED],
  [OrderStatus.READY]: [OrderStatus.SERVED, OrderStatus.PAID],
  [OrderStatus.SERVED]: [OrderStatus.PAYMENT_PENDING, OrderStatus.PAID],
  [OrderStatus.PAYMENT_PENDING]: [OrderStatus.PAID, OrderStatus.CANCELLED],
  [OrderStatus.PAID]: [OrderStatus.REFUND_PENDING],
  [OrderStatus.CANCELLED]: [],
  [OrderStatus.REJECTED]: [],
  [OrderStatus.REFUND_PENDING]: [OrderStatus.REFUNDED],
  [OrderStatus.REFUNDED]: [],
});

function isValidOrderTransition(currentStatus, nextStatus) {
  const allowed = ALLOWED_ORDER_TRANSITIONS[currentStatus] || [];
  return allowed.includes(nextStatus);
}

module.exports = {
  UserRole,
  HotelStatus,
  PlanType,
  SubscriptionType,
  BillingCycle,
  SubscriptionStatus,
  SubscriptionHistoryAction,
  PaymentProvider,
  GatewayConfigStatus,
  PaymentStatus,
  PaymentMethod,
  TransactionType,
  DietaryType,
  MealCourse,
  SpiceLevel,
  FeedbackCategory,
  SupportTicketStatus,
  ChatChannelType,
  ChatMessageType,
  MessageDeliveryStatus,
  NotificationType,
  FEATURE_KEYS,
  OrderStatus,
  ALLOWED_ORDER_TRANSITIONS,
  isValidOrderTransition,
};
