const { z } = require('zod');

const createTableSchema = z.object({
  tableNumber: z.string().trim().min(1).max(30),
  capacity: z.coerce.number().int().min(1).max(50).default(4),
  isActive: z.boolean().default(true),
  defaultWaiterId: z.string().uuid().optional().nullable(),
});

const updateTableSchema = createTableSchema.partial();

const bulkCreateTablesSchema = z.object({
  prefix: z.string().trim().max(10).default('T-'),
  startNumber: z.coerce.number().int().min(1).default(1),
  count: z.coerce.number().int().min(1).max(100),
  capacity: z.coerce.number().int().min(1).max(50).default(4),
});

const tableAnalyticsQuerySchema = z.object({
  range: z
    .enum([
      'today',
      'yesterday',
      'tomorrow',
      'last_7_days',
      'last_30_days',
      'this_month',
      'all_time',
      'custom',
    ])
    .default('today'),
  startDate: z.coerce.date().optional(),
  endDate: z.coerce.date().optional(),
});

module.exports = {
  createTableSchema,
  updateTableSchema,
  bulkCreateTablesSchema,
  tableAnalyticsQuerySchema,
};
