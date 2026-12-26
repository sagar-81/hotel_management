const { DataTypes, Model } = require('sequelize');
const { sequelize } = require('../../config/database');
const { HotelStatus } = require('../../core/constants/roles');

class Hotel extends Model {}

Hotel.init(
  {
    id: {
      type: DataTypes.UUID,
      defaultValue: DataTypes.UUIDV4,
      primaryKey: true,
    },
    hotelCode: {
      type: DataTypes.STRING(32),
      allowNull: false,
      unique: true,
      field: 'hotel_code',
    },
    name: {
      type: DataTypes.STRING(150),
      allowNull: false,
    },
    slug: {
      type: DataTypes.STRING(160),
      allowNull: false,
      unique: true,
    },
    ownerName: {
      type: DataTypes.STRING(150),
      allowNull: true,
      field: 'owner_name',
    },
    ownerEmail: {
      type: DataTypes.STRING(255),
      allowNull: true,
      field: 'owner_email',
    },
    ownerMobile: {
      type: DataTypes.STRING(30),
      allowNull: true,
      field: 'owner_mobile',
    },
    email: {
      type: DataTypes.STRING(255),
      allowNull: true,
    },
    phone: {
      type: DataTypes.STRING(30),
      allowNull: true,
    },
    address: {
      type: DataTypes.TEXT,
      allowNull: true,
    },
    city: {
      type: DataTypes.STRING(100),
      allowNull: true,
    },
    state: {
      type: DataTypes.STRING(100),
      allowNull: true,
    },
    country: {
      type: DataTypes.STRING(100),
      allowNull: true,
    },
    postalCode: {
      type: DataTypes.STRING(20),
      allowNull: true,
      field: 'postal_code',
    },
    logoUrl: {
      type: DataTypes.STRING(512),
      allowNull: true,
      field: 'logo_url',
    },
    coverImageUrl: {
      type: DataTypes.STRING(512),
      allowNull: true,
      field: 'cover_image_url',
    },
    images: {
      type: DataTypes.JSON,
      allowNull: true,
      defaultValue: [],
    },
    category: {
      type: DataTypes.STRING(80),
      allowNull: true,
    },
    currency: {
      type: DataTypes.STRING(3),
      allowNull: false,
      defaultValue: 'INR',
    },
    taxRate: {
      type: DataTypes.DECIMAL(5, 2),
      allowNull: false,
      defaultValue: '0.00',
      field: 'tax_rate',
    },
    gstEnabled: {
      type: DataTypes.BOOLEAN,
      allowNull: false,
      defaultValue: false,
      field: 'gst_enabled',
    },
    gstPercentage: {
      type: DataTypes.DECIMAL(5, 2),
      allowNull: false,
      defaultValue: '5.00',
      field: 'gst_percentage',
    },
    platformFeeEnabled: {
      type: DataTypes.BOOLEAN,
      allowNull: false,
      defaultValue: false,
      field: 'platform_fee_enabled',
    },
    platformFeeAmount: {
      type: DataTypes.DECIMAL(10, 2),
      allowNull: false,
      defaultValue: '0.00',
      field: 'platform_fee_amount',
    },
    termsAndConditions: {
      type: DataTypes.TEXT,
      allowNull: true,
      field: 'terms_and_conditions',
    },
    privacyPolicy: {
      type: DataTypes.TEXT,
      allowNull: true,
      field: 'privacy_policy',
    },
    kitchenPrinterIp: {
      type: DataTypes.STRING(64),
      allowNull: true,
      field: 'kitchen_printer_ip',
    },
    kitchenPrinterPort: {
      type: DataTypes.INTEGER,
      allowNull: false,
      defaultValue: 9100,
      field: 'kitchen_printer_port',
    },
    autoPrintKot: {
      type: DataTypes.BOOLEAN,
      allowNull: false,
      defaultValue: false,
      field: 'auto_print_kot',
    },
    upiId: {
      type: DataTypes.STRING(120),
      allowNull: true,
      field: 'upi_id',
    },
    upiPayeeName: {
      type: DataTypes.STRING(150),
      allowNull: true,
      field: 'upi_payee_name',
    },
    googleReviewUrl: {
      type: DataTypes.STRING(512),
      allowNull: true,
      field: 'google_review_url',
    },
    paymentMode: {
      type: DataTypes.ENUM('DIRECT_UPI', 'RAZORPAY'),
      allowNull: false,
      defaultValue: 'DIRECT_UPI',
      field: 'payment_mode',
    },
    openTime: {
      type: DataTypes.STRING(5),
      allowNull: true,
      field: 'open_time',
    },
    closeTime: {
      type: DataTypes.STRING(5),
      allowNull: true,
      field: 'close_time',
    },
    closingAlertMinutes: {
      type: DataTypes.INTEGER,
      allowNull: false,
      defaultValue: 30,
      field: 'closing_alert_minutes',
    },
    lastOrderCutoffMinutes: {
      type: DataTypes.INTEGER,
      allowNull: false,
      defaultValue: 0,
      field: 'last_order_cutoff_minutes',
    },
    latitude: {
      type: DataTypes.DECIMAL(10, 7),
      allowNull: true,
    },
    longitude: {
      type: DataTypes.DECIMAL(10, 7),
      allowNull: true,
    },
    orderRadiusMeters: {
      type: DataTypes.INTEGER,
      allowNull: false,
      defaultValue: 200,
      field: 'order_radius_meters',
    },
    requireCustomerLocation: {
      type: DataTypes.BOOLEAN,
      allowNull: false,
      defaultValue: false,
      field: 'require_customer_location',
    },
    status: {
      type: DataTypes.ENUM(...Object.values(HotelStatus)),
      allowNull: false,
      defaultValue: HotelStatus.ACTIVE,
    },
    lastActivityAt: {
      type: DataTypes.DATE,
      allowNull: true,
      field: 'last_activity_at',
    },
    archivedAt: {
      type: DataTypes.DATE,
      allowNull: true,
      field: 'archived_at',
    },
    createdAt: {
      type: DataTypes.DATE,
      allowNull: false,
      field: 'created_at',
    },
    updatedAt: {
      type: DataTypes.DATE,
      allowNull: false,
      field: 'updated_at',
    },
  },
  {
    sequelize,
    tableName: 'hotels',
    modelName: 'Hotel',
    indexes: [
      { unique: true, fields: ['hotel_code'] },
      { unique: true, fields: ['slug'] },
      { fields: ['status'] },
      { fields: ['last_activity_at'] },
      { fields: ['archived_at'] },
    ],
  },
);

module.exports = { Hotel };
