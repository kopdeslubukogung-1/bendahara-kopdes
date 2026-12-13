import { sql } from 'drizzle-orm';
import {
  type AnyPgColumn,
  bigint,
  bigserial,
  boolean,
  check,
  date,
  index,
  pgTable,
  smallint,
  timestamp,
  uniqueIndex,
  uuid,
  varchar,
} from 'drizzle-orm/pg-core';
import { txStatusEnum, txTypeEnum } from './enums.js';
import { users } from './users.js';

export const cashAccounts = pgTable(
  'cash_accounts',
  {
    id: uuid('id').defaultRandom().primaryKey(),
    code: varchar('code', { length: 30 }).notNull().unique(),
    name: varchar('name', { length: 100 }).notNull(),
    currentBalance: bigint('current_balance', { mode: 'number' }).notNull().default(0),
    isActive: boolean('is_active').notNull().default(true),
    createdAt: timestamp('created_at', { withTimezone: true }).notNull().defaultNow(),
    updatedAt: timestamp('updated_at', { withTimezone: true }).notNull().defaultNow(),
  },
  (table) => [check('cash_accounts_balance_non_negative', sql`${table.currentBalance} >= 0`)],
);

export const categories = pgTable(
  'categories',
  {
    id: uuid('id').defaultRandom().primaryKey(),
    name: varchar('name', { length: 80 }).notNull(),
    type: txTypeEnum('type').notNull(),
    isActive: boolean('is_active').notNull().default(true),
    createdBy: uuid('created_by').references(() => users.id, { onDelete: 'restrict' }),
    createdAt: timestamp('created_at', { withTimezone: true }).notNull().defaultNow(),
    updatedAt: timestamp('updated_at', { withTimezone: true }).notNull().defaultNow(),
  },
  (table) => [
    uniqueIndex('categories_name_lower_type_uidx').on(sql`lower(${table.name})`, table.type),
    index('categories_type_active_idx').on(table.type, table.isActive),
  ],
);

export const transactions = pgTable(
  'transactions',
  {
    id: uuid('id').defaultRandom().primaryKey(),
    seqNo: bigserial('seq_no', { mode: 'number' }).notNull().unique(),
    idempotencyKey: uuid('idempotency_key').notNull().unique(),
    requestFingerprint: varchar('request_fingerprint', { length: 64 }).notNull(),
    cashAccountId: uuid('cash_account_id')
      .notNull()
      .references(() => cashAccounts.id, { onDelete: 'restrict' }),
    categoryId: uuid('category_id')
      .notNull()
      .references(() => categories.id, { onDelete: 'restrict' }),
    type: txTypeEnum('type').notNull(),
    amount: bigint('amount', { mode: 'number' }).notNull(),
    balanceAfter: bigint('balance_after', { mode: 'number' }).notNull(),
    transactionDate: date('transaction_date', { mode: 'string' }).notNull(),
    periodYear: smallint('period_year').notNull(),
    periodMonth: smallint('period_month').notNull(),
    description: varchar('description', { length: 500 }).notNull(),
    referenceNo: varchar('reference_no', { length: 60 }),
    status: txStatusEnum('status').notNull().default('POSTED'),
    isReversal: boolean('is_reversal').notNull().default(false),
    reversalOfId: uuid('reversal_of_id').references((): AnyPgColumn => transactions.id, {
      onDelete: 'restrict',
    }),
    voidReason: varchar('void_reason', { length: 300 }),
    voidedAt: timestamp('voided_at', { withTimezone: true }),
    voidedBy: uuid('voided_by').references(() => users.id, { onDelete: 'restrict' }),
    createdBy: uuid('created_by')
      .notNull()
      .references(() => users.id, { onDelete: 'restrict' }),
    createdAt: timestamp('created_at', { withTimezone: true }).notNull().defaultNow(),
    prevHash: varchar('prev_hash', { length: 64 }).notNull(),
    recordHash: varchar('record_hash', { length: 64 }).notNull(),
  },
  (table) => [
    check('transactions_amount_positive', sql`${table.amount} > 0`),
    check('transactions_balance_after_non_negative', sql`${table.balanceAfter} >= 0`),
    check('transactions_period_month_valid', sql`${table.periodMonth} BETWEEN 1 AND 12`),
    index('transactions_period_idx').on(table.periodYear, table.periodMonth, table.transactionDate),
    index('transactions_category_idx').on(table.categoryId),
    index('transactions_status_idx').on(table.status),
    index('transactions_reversal_of_idx').on(table.reversalOfId),
  ],
);

export type CashAccountRow = typeof cashAccounts.$inferSelect;
export type CategoryRow = typeof categories.$inferSelect;
export type TransactionRow = typeof transactions.$inferSelect;
export type NewTransactionRow = typeof transactions.$inferInsert;
