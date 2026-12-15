const fs = require('fs');
const path = require('path');

const SENSITIVE_KEYS = new Set([
  'password',
  'currentPassword',
  'newPassword',
  'passwordHash',
  'password_hash',
  'refreshToken',
  'refresh_token',
  'accessToken',
  'access_token',
  'secret',
  'tokenHash',
]);

const LOG_DIR = path.resolve(__dirname, '../../../logs');
const ERROR_CURL_LOG_FILE = path.join(LOG_DIR, 'error-curl.log');

function redactValue(value) {
  if (Array.isArray(value)) {
    return value.map(redactValue);
  }
  if (value && typeof value === 'object') {
    const out = {};
    for (const [key, val] of Object.entries(value)) {
      out[key] = SENSITIVE_KEYS.has(key) ? '[REDACTED]' : redactValue(val);
    }
    return out;
  }
  return value;
}

function escapeSingleQuotes(str) {
  return String(str).replace(/'/g, "'\\''");
}

function buildCurlCommand(req) {
  const host = req.get('host') || 'localhost:3000';
  const url = `${req.protocol}://${host}${req.originalUrl}`;
  const parts = [`curl -X ${req.method} '${escapeSingleQuotes(url)}'`];

  const headerWhitelist = [
    'accept',
    'content-type',
    'origin',
    'authorization',
    'x-hotel-id',
  ];
  for (const name of headerWhitelist) {
    const val = req.get(name);
    if (val) {
      const displayVal = name === 'authorization' ? 'Bearer [REDACTED]' : val;
      parts.push(`  -H '${name}: ${escapeSingleQuotes(displayVal)}'`);
    }
  }

  if (req.body && typeof req.body === 'object' && Object.keys(req.body).length > 0) {
    const safeBody = redactValue(req.body);
    parts.push(`  -d '${escapeSingleQuotes(JSON.stringify(safeBody))}'`);
  }

  return parts.join(' \\\n');
}

async function saveErrorCurlLog({ requestId, statusCode, message, errors, req }) {
  const curl = buildCurlCommand(req);
  const entry = [
    `=== [${new Date().toISOString()}] HTTP ${statusCode} | requestId=${requestId || '-'} ===`,
    `Message: ${message}`,
    ...(errors && errors.length > 0 ? [`Errors: ${JSON.stringify(errors)}`] : []),
    curl,
    '',
  ].join('\n');

  try {
    await fs.promises.mkdir(LOG_DIR, { recursive: true });
    await fs.promises.appendFile(ERROR_CURL_LOG_FILE, `${entry}\n`, 'utf8');
  } catch {
    // Non-fatal: never block HTTP error response if log disk write fails
  }
}

module.exports = {
  buildCurlCommand,
  redactValue,
  saveErrorCurlLog,
  ERROR_CURL_LOG_FILE,
};
