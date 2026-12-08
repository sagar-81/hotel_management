function sendSuccess(
  res,
  data,
  message = 'Request completed successfully',
  statusCode = 200,
  meta = null,
) {
  return res.status(statusCode).json({
    success: true,
    message,
    data,
    meta,
  });
}

function sendCreated(res, data, message = 'Resource created successfully') {
  return sendSuccess(res, data, message, 201);
}

function buildPaginationMeta(page, limit, totalItems) {
  const totalPages = Math.max(1, Math.ceil(totalItems / limit));
  return {
    page,
    limit,
    totalItems,
    totalPages,
    hasNextPage: page < totalPages,
    hasPreviousPage: page > 1,
  };
}

module.exports = {
  sendSuccess,
  sendCreated,
  buildPaginationMeta,
};
