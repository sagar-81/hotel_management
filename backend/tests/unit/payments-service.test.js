const crypto = require('crypto');
const {
  OrderStatus,
  PaymentMethod,
  PaymentStatus,
} = require('../../src/core/constants/roles');
const { BadRequestError } = require('../../src/core/errors/AppError');
const { encryptSecret } = require('../../src/core/utils/encryption');
const { sequelize } = require('../../src/database/models');
const { notificationService } = require('../../src/modules/notifications/services/notification.service');
const {
  PaymentService,
} = require('../../src/modules/payments/services/payment.service');

const HOTEL_ID = 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa';
const ORDER_ID = 'bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb';
const TX_ID = 'cccccccc-cccc-4ccc-8ccc-cccccccccccc';

describe('PaymentService Unit Tests', () => {
  it('returns existing transaction on idempotent replay without creating duplicate', async () => {
    const existingTx = {
      id: TX_ID,
      orderId: ORDER_ID,
      status: PaymentStatus.PENDING,
      idempotencyKey: 'idem-key-123456',
    };

    const mockRepo = {
      findByIdempotencyKey: vi.fn().mockResolvedValue(existingTx),
      createTransaction: vi.fn(),
    };

    const service = new PaymentService(mockRepo);
    const result = await service.initiateOrderPayment(
      {
        orderId: ORDER_ID,
        paymentMethod: PaymentMethod.ONLINE_RAZORPAY,
        idempotencyKey: 'idem-key-123456',
      },
      null,
    );

    expect(result.idempotentReplay).toBe(true);
    expect(result.transaction.id).toBe(TX_ID);
    expect(mockRepo.createTransaction).not.toHaveBeenCalled();
  });

  it('rejects invalid Razorpay signature and marks transaction FAILED', async () => {
    const encryptedSecret = encryptSecret('rzp_secret_test_123');
    const mockTx = {
      id: TX_ID,
      hotelId: HOTEL_ID,
      orderId: ORDER_ID,
      paymentMethod: PaymentMethod.ONLINE_RAZORPAY,
      status: PaymentStatus.PENDING,
    };

    const mockRepo = {
      findById: vi.fn().mockResolvedValue(mockTx),
      findGatewayConfig: vi.fn().mockResolvedValue({
        keySecretEncrypted: encryptedSecret,
      }),
      updateTransaction: vi.fn().mockResolvedValue({}),
    };

    const service = new PaymentService(mockRepo);

    await expect(
      service.verifyRazorpayPayment({
        transactionId: TX_ID,
        gatewayOrderId: 'order_123',
        gatewayPaymentId: 'pay_123',
        signature: 'invalid_signature_value',
      }),
    ).rejects.toThrow(BadRequestError);

    expect(mockRepo.updateTransaction).toHaveBeenCalledWith(
      mockTx,
      expect.objectContaining({ status: PaymentStatus.FAILED }),
    );
  });

  it('verifies valid Razorpay signature, marks order PAID, and issues receipt', async () => {
    vi.spyOn(sequelize, 'transaction').mockImplementation(async (fn) => fn({}));
    const notifSpy = vi
      .spyOn(notificationService, 'notifyPaymentReceived')
      .mockResolvedValue({});

    const keySecret = 'rzp_secret_test_123';
    const encryptedSecret = encryptSecret(keySecret);
    const gatewayOrderId = 'order_123';
    const gatewayPaymentId = 'pay_456';
    const validSignature = crypto
      .createHmac('sha256', keySecret)
      .update(`${gatewayOrderId}|${gatewayPaymentId}`)
      .digest('hex');

    const mockTx = {
      id: TX_ID,
      hotelId: HOTEL_ID,
      orderId: ORDER_ID,
      paymentMethod: PaymentMethod.ONLINE_RAZORPAY,
      currency: 'INR',
      status: PaymentStatus.PENDING,
    };

    const mockOrder = {
      id: ORDER_ID,
      hotelId: HOTEL_ID,
      subtotalAmount: '100.00',
      taxAmount: '10.00',
      totalAmount: '110.00',
      status: OrderStatus.PAYMENT_PENDING,
      update: vi.fn().mockResolvedValue({}),
    };

    const mockRepo = {
      findById: vi.fn().mockResolvedValue(mockTx),
      findGatewayConfig: vi.fn().mockResolvedValue({
        keySecretEncrypted: encryptedSecret,
      }),
      updateTransaction: vi.fn().mockResolvedValue({
        ...mockTx,
        status: PaymentStatus.SUCCESS,
        gatewaySignatureVerified: true,
      }),
      findOrderWithHotel: vi.fn().mockResolvedValue(mockOrder),
      findReceiptByOrderId: vi.fn().mockResolvedValue(null),
      createReceipt: vi.fn().mockImplementation(async (data) => ({
        id: 'rcpt-1',
        ...data,
      })),
    };

    const service = new PaymentService(mockRepo);
    const result = await service.verifyRazorpayPayment({
      transactionId: TX_ID,
      gatewayOrderId,
      gatewayPaymentId,
      signature: validSignature,
    });

    expect(result.transaction.status).toBe(PaymentStatus.SUCCESS);
    expect(mockOrder.update).toHaveBeenCalledWith(
      { status: OrderStatus.PAID },
      expect.anything(),
    );
    expect(result.receipt.receiptNumber).toMatch(/^RCPT-/);
    expect(result.receipt.totalAmount).toBe('110.00');
    expect(notifSpy).toHaveBeenCalledTimes(1);
  });

  it('records vendor cash payment with user attribution and issues receipt', async () => {
    vi.spyOn(sequelize, 'transaction').mockImplementation(async (fn) => fn({}));
    const notifSpy = vi
      .spyOn(notificationService, 'notifyPaymentReceived')
      .mockResolvedValue({});

    const mockOrder = {
      id: ORDER_ID,
      hotelId: HOTEL_ID,
      subtotalAmount: '50.00',
      taxAmount: '5.00',
      totalAmount: '55.00',
      status: OrderStatus.SERVED,
      hotel: { currency: 'USD' },
      update: vi.fn().mockResolvedValue({}),
    };

    const mockRepo = {
      findByIdempotencyKey: vi.fn().mockResolvedValue(null),
      findOrderWithHotel: vi.fn().mockResolvedValue(mockOrder),
      createTransaction: vi.fn().mockImplementation(async (data) => ({
        id: TX_ID,
        ...data,
      })),
      findReceiptByOrderId: vi.fn().mockResolvedValue(null),
      createReceipt: vi.fn().mockImplementation(async (data) => ({
        id: 'rcpt-cash-1',
        ...data,
      })),
    };

    const service = new PaymentService(mockRepo);
    const result = await service.recordVendorCashPayment(HOTEL_ID, 'vendor-1', {
      orderId: ORDER_ID,
      idempotencyKey: 'cash-idem-123456',
    });

    expect(result.transaction.status).toBe(PaymentStatus.SUCCESS);
    expect(result.transaction.recordedBy).toBe('vendor-1');
    expect(result.receipt.paymentMethod).toBe(PaymentMethod.CASH);
    expect(notifSpy).toHaveBeenCalledTimes(1);
  });
});
