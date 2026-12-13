import { sql } from 'drizzle-orm';
import {
  bigint,
  check,
  index,
  pgTable,
  smallint,
  timestamp,
  uniqueIndex,
  uuid,
  varchar,
} from 'drizzle-orm/pg-core';
import { periodStatusEnum, unlockReqStatusEnum } from './enums.js';
import { users } from './users.js';

export const accountingPeriods = pgTable(
  'accounting_periods',
  {
    id: uuid('id').defaultRandom().primaryKey(),
    year: smallint('year').notNull(),
    month: smallint('month').notNull(),
    status: periodStatusEnum('status').notNull().default('OPEN'),
    openingBalance: bigint('opening_balance', { mode: 'number' }).notNull().default(0),
    closingBalance: bigint('closing_balance', { mode: 'number' }),
    lockedBy: uuid('locked_by').references(() => users.id, { onDelete: 'restrict' }),
    lockedAt: timestamp('locked_at', { withTimezone: true }),
    unlockExpiresAt: timestamp('unlock_expires_at', { withTimezone: true }),
    createdAt: timestamp('created_at', { withTimezone: true }).notNull().defaultNow(),
    updatedAt: timestamp('updated_at', { withTimezone: true }).notNull().defaultNow(),
  },
  (table) => [
    check('accounting_periods_month_valid', sql`${table.month} BETWEEN 1 AND 12`),
    uniqueIndex('accounting_periods_year_month_uidx').on(table.year, table.month),
  ],
);

export const periodUnlockRequests = pgTable(
  'period_unlock_requests',
  {
    id: uuid('id').defaultRandom().primaryKey(),
    periodId: uuid('period_id')
      .notNull()
      .references(() => accountingPeriods.id, { onDelete: 'restrict' }),
    requestedBy: uuid('requested_by')
      .notNull()
      .references(() => users.id, { onDelete: 'restrict' }),
    reason: varchar('reason', { length: 500 }).notNull(),
    status: unlockReqStatusEnum('status').notNull().default('PENDING'),
    reviewedBy: uuid('reviewed_by').references(() => users.id, { onDelete: 'restrict' }),
    reviewNote: varchar('review_note', { length: 300 }),
    durationHours: smallint('duration_hours').notNull().default(24),
    createdAt: timestamp('created_at', { withTimezone: true }).notNull().defaultNow(),
    reviewedAt: timestamp('reviewed_at', { withTimezone: true }),
  },
  (table) => [
    check('period_unlock_duration_valid', sql`${table.durationHours} BETWEEN 1 AND 168`),
    index('period_unlock_requests_period_idx').on(table.periodId, table.status),
    index('period_unlock_requests_status_idx').on(table.status),
  ],
);

export type AccountingPeriodRow = typeof accountingPeriods.$inferSelect;
export type PeriodUnlockRequestRow = typeof periodUnlockRequests.$inferSelect;
