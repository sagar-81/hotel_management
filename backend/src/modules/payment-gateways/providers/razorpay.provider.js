const crypto = require('crypto');

class RazorpayProvider {
  verifyPaymentSignature({ orderId, paymentId, signature, keySecret }) {
    if (!orderId || !paymentId || !signature || !keySecret) {
      return false;
    }

    const expected = crypto
      .createHmac('sha256', keySecret)
      .update(`${orderId}|${paymentId}`)
      .digest('hex');

    const expectedBuf = Buffer.from(expected, 'utf8');
    const actualBuf = Buffer.from(signature, 'utf8');
    if (expectedBuf.length !== actualBuf.length) {
      return false;
    }
    return crypto.timingSafeEqual(expectedBuf, actualBuf);
  }

  verifyWebhookSignature({ rawBody, signature, webhookSecret }) {
    if (!rawBody || !signature || !webhookSecret) {
      return false;
    }

    const expected = crypto
      .createHmac('sha256', webhookSecret)
      .update(rawBody)
      .digest('hex');

    const expectedBuf = Buffer.from(expected, 'utf8');
    const actualBuf = Buffer.from(signature, 'utf8');
    if (expectedBuf.length !== actualBuf.length) {
      return false;
    }
    return crypto.timingSafeEqual(expectedBuf, actualBuf);
  }
}

const razorpayProvider = new RazorpayProvider();

module.exports = {
  RazorpayProvider,
  razorpayProvider,
};
