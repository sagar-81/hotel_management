const { z } = require('zod');

const uuidParamSchema = z.object({
  id: z.string().uuid('Invalid UUID format'),
});

const paginationQuerySchema = z.object({
  page: z.coerce.number().int().min(1).default(1),
  limit: z.coerce.number().int().min(1).max(100).default(20),
  search: z.string().trim().max(100).optional(),
  sortBy: z.string().trim().max(50).optional(),
  sortOrder: z.enum(['ASC', 'DESC', 'asc', 'desc']).default('DESC'),
});

module.exports = {
  uuidParamSchema,
  paginationQuerySchema,
};
