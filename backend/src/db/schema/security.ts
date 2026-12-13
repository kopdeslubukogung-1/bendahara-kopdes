import { integer, pgTable, timestamp, varchar } from 'drizzle-orm/pg-core';

export const rateLimits = pgTable('rate_limits', {
  key: varchar('key', { length: 160 }).primaryKey(),
  hits: integer('hits').notNull().default(1),
  windowResetAt: timestamp('window_reset_at', { withTimezone: true }).notNull(),
});

export type RateLimitRow = typeof rateLimits.$inferSelect;
