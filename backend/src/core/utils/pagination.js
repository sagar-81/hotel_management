function normalizePagination(options = {}, defaults = {}) {
  const defaultLimit = defaults.defaultLimit ?? 20;
  const maxLimit = defaults.maxLimit ?? 100;
  const rawPage = Number.parseInt(options.page, 10);
  const rawLimit = Number.parseInt(options.limit, 10);
  const page = Number.isFinite(rawPage) && rawPage > 0 ? rawPage : 1;
  const limit =
    Number.isFinite(rawLimit) && rawLimit > 0
      ? Math.min(maxLimit, rawLimit)
      : defaultLimit;

  return {
    page,
    limit,
    offset: (page - 1) * limit,
  };
}

module.exports = { normalizePagination };
