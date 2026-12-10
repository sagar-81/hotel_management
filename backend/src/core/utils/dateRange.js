function startOfDay(date) {
  const d = new Date(date);
  d.setHours(0, 0, 0, 0);
  return d;
}

function endOfDay(date) {
  const d = new Date(date);
  d.setHours(23, 59, 59, 999);
  return d;
}

function resolveDateRange(range = 'last_30_days', startDate, endDate) {
  const now = new Date();
  const todayStart = startOfDay(now);
  const todayEnd = endOfDay(now);

  switch (range) {
    case 'today':
      return { from: todayStart, to: todayEnd };
    case 'yesterday': {
      const y = new Date(todayStart.getTime() - 24 * 60 * 60 * 1000);
      return { from: y, to: endOfDay(y) };
    }
    case 'tomorrow': {
      const t = new Date(todayStart.getTime() + 24 * 60 * 60 * 1000);
      return { from: t, to: endOfDay(t) };
    }
    case 'last_7_days':
      return {
        from: startOfDay(new Date(now.getTime() - 6 * 24 * 60 * 60 * 1000)),
        to: todayEnd,
      };
    case 'this_month':
      return {
        from: new Date(now.getFullYear(), now.getMonth(), 1, 0, 0, 0, 0),
        to: todayEnd,
      };
    case 'previous_month': {
      const firstPrev = new Date(now.getFullYear(), now.getMonth() - 1, 1, 0, 0, 0, 0);
      const lastPrev = new Date(now.getFullYear(), now.getMonth(), 0, 23, 59, 59, 999);
      return { from: firstPrev, to: lastPrev };
    }
    case 'custom':
      if (startDate && endDate) {
        return { from: startOfDay(startDate), to: endOfDay(endDate) };
      }
      return {
        from: startOfDay(new Date(now.getTime() - 29 * 24 * 60 * 60 * 1000)),
        to: todayEnd,
      };
    case 'last_30_days':
    default:
      return {
        from: startOfDay(new Date(now.getTime() - 29 * 24 * 60 * 60 * 1000)),
        to: todayEnd,
      };
  }
}

module.exports = {
  startOfDay,
  endOfDay,
  resolveDateRange,
};
