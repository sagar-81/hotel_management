const crypto = require('crypto');

function requestIdMiddleware(req, res, next) {
  const incomingId = req.header('X-Request-Id');
  const requestId =
    incomingId && incomingId.trim().length > 0
      ? incomingId.trim()
      : crypto.randomUUID();

  req.requestId = requestId;
  res.setHeader('X-Request-Id', requestId);
  next();
}

module.exports = { requestIdMiddleware };
