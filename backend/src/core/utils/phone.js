function normalizePhone(rawPhone) {
  if (!rawPhone || typeof rawPhone !== 'string') {
    return null;
  }
  const trimmed = rawPhone.trim();
  if (!trimmed) return null;

  const hasPlus = trimmed.startsWith('+');
  const digits = trimmed.replace(/\D/g, '');
  if (!digits) return null;

  return hasPlus ? `+${digits}` : digits;
}

module.exports = { normalizePhone };
