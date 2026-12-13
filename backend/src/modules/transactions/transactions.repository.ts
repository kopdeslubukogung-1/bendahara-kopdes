import { and, count, desc, eq, ilike, or, sql } from 'drizzle-orm';
import type { DbExecutor } from '../../db/client.js';
import { auditNotes } from '../../db/schema/audit.js';
import type { TxStatus, TxType } from '../../db/schema/enums.js';
import {
  cashAccounts,
  categories,
  transactions,
  type CashAccountRow,
  type NewTransactionRow,
  type TransactionRow,
} from '../../db/schema/ledger.js';
import { users } from '../../db/schema/users.js';

export const TX_CHAIN_ADVISORY_LOCK_KEY = 900101;

export interface ListTransactionsFilter {
  year?: number;
  month?: number;
  type?: TxType;
  categoryId?: string;
  status?: TxStatus;
  includeReversals: boolean;
  search?: string;
  limit: number;
  offset: number;
}

export async function findTransactionByIdempotencyKey(
  db: DbExecutor,
  key: string,
): Promise<TransactionRow | null> {
  const rows = await db
    .select()
    .from(transactions)
    .where(eq(transactions.idempotencyKey, key))
    .limit(1);
  return rows[0] ?? null;
}

export async function lockTransactionForUpdate(
  db: DbExecutor,
  id: string,
): Promise<TransactionRow | null> {
  const rows = await db
    .select()
    .from(transactions)
    .where(eq(transactions.id, id))
    .for('update')
    .limit(1);
  return rows[0] ?? null;
}

export async function lockCashAccountForUpdate(
  db: DbExecutor,
  cashAccountId?: string,
): Promise<CashAccountRow | null> {
  const condition = cashAccountId
    ? eq(cashAccounts.id, cashAccountId)
    : eq(cashAccounts.code, 'KAS_TUNAI');

  const rows = await db
    .select()
    .from(cashAccounts)
    .where(and(condition, eq(cashAccounts.isActive, true)))
    .for('update')
    .limit(1);
  return rows[0] ?? null;
}

export async function getLatestTransactionHash(db: DbExecutor): Promise<string | null> {
  await db.execute(sql`SELECT pg_advisory_xact_lock(${TX_CHAIN_ADVISORY_LOCK_KEY})`);
  const rows = await db
    .select({ recordHash: transactions.recordHash })
    .from(transactions)
    .orderBy(desc(transactions.seqNo))
    .limit(1);
  return rows[0]?.recordHash ?? null;
}

export async function insertTransaction(
  db: DbExecutor,
  values: NewTransactionRow,
): Promise<TransactionRow> {
  const rows = await db.insert(transactions).values(values).returning();
  const created = rows[0];
  if (!created) {
    throw new Error('Gagal menyimpan transaksi.');
  }
  return created;
}

export async function updateCashAccountBalance(
  db: DbExecutor,
  id: string,
  newBalance: number,
  now: Date,
): Promise<void> {
  await db
    .update(cashAccounts)
    .set({ currentBalance: newBalance, updatedAt: now })
    .where(eq(cashAccounts.id, id));
}

export async function markTransactionVoided(
  db: DbExecutor,
  id: string,
  reason: string,
  voidedBy: string,
  voidedAt: Date,
): Promise<void> {
  await db
    .update(transactions)
    .set({
      status: 'VOIDED',
      voidReason: reason,
      voidedBy,
      voidedAt,
    })
    .where(eq(transactions.id, id));
}

export async function listTransactionsDetailed(
  db: DbExecutor,
  filter: ListTransactionsFilter,
) {
  const conditions = [];
  if (filter.year !== undefined) {
    conditions.push(eq(transactions.periodYear, filter.year));
  }
  if (filter.month !== undefined) {
    conditions.push(eq(transactions.periodMonth, filter.month));
  }
  if (filter.type !== undefined) {
    conditions.push(eq(transactions.type, filter.type));
  }
  if (filter.categoryId !== undefined) {
    conditions.push(eq(transactions.categoryId, filter.categoryId));
  }
  if (filter.status !== undefined) {
    conditions.push(eq(transactions.status, filter.status));
  }
  if (!filter.includeReversals) {
    conditions.push(eq(transactions.isReversal, false));
  }
  if (filter.search) {
    const pattern = `%${filter.search}%`;
    conditions.push(
      or(ilike(transactions.description, pattern), ilike(transactions.referenceNo, pattern)),
    );
  }

  const whereClause = conditions.length > 0 ? and(...conditions) : undefined;

  const [rows, totalRows] = await Promise.all([
    db
      .select({
        id: transactions.id,
        seqNo: transactions.seqNo,
        cashAccountId: transactions.cashAccountId,
        cashAccountName: cashAccounts.name,
        categoryId: transactions.categoryId,
        categoryName: categories.name,
        type: transactions.type,
        amount: transactions.amount,
        balanceAfter: transactions.balanceAfter,
        transactionDate: transactions.transactionDate,
        periodYear: transactions.periodYear,
        periodMonth: transactions.periodMonth,
        description: transactions.description,
        referenceNo: transactions.referenceNo,
        status: transactions.status,
        isReversal: transactions.isReversal,
        reversalOfId: transactions.reversalOfId,
        voidReason: transactions.voidReason,
        voidedAt: transactions.voidedAt,
        createdBy: transactions.createdBy,
        createdByName: users.fullName,
        createdAt: transactions.createdAt,
      })
      .from(transactions)
      .innerJoin(cashAccounts, eq(transactions.cashAccountId, cashAccounts.id))
      .innerJoin(categories, eq(transactions.categoryId, categories.id))
      .innerJoin(users, eq(transactions.createdBy, users.id))
      .where(whereClause)
      .orderBy(desc(transactions.transactionDate), desc(transactions.seqNo))
      .limit(filter.limit)
      .offset(filter.offset),
    db.select({ total: count() }).from(transactions).where(whereClause),
  ]);

  return { rows, total: Number(totalRows[0]?.total ?? 0) };
}

export async function findTransactionDetailedById(db: DbExecutor, id: string) {
  const rows = await db
    .select({
      id: transactions.id,
      seqNo: transactions.seqNo,
      cashAccountId: transactions.cashAccountId,
      cashAccountName: cashAccounts.name,
      categoryId: transactions.categoryId,
      categoryName: categories.name,
      type: transactions.type,
      amount: transactions.amount,
      balanceAfter: transactions.balanceAfter,
      transactionDate: transactions.transactionDate,
      periodYear: transactions.periodYear,
      periodMonth: transactions.periodMonth,
      description: transactions.description,
      referenceNo: transactions.referenceNo,
      status: transactions.status,
      isReversal: transactions.isReversal,
      reversalOfId: transactions.reversalOfId,
      voidReason: transactions.voidReason,
      voidedAt: transactions.voidedAt,
      voidedBy: transactions.voidedBy,
      createdBy: transactions.createdBy,
      createdByName: users.fullName,
      createdAt: transactions.createdAt,
      recordHash: transactions.recordHash,
    })
    .from(transactions)
    .innerJoin(cashAccounts, eq(transactions.cashAccountId, cashAccounts.id))
    .innerJoin(categories, eq(transactions.categoryId, categories.id))
    .innerJoin(users, eq(transactions.createdBy, users.id))
    .where(eq(transactions.id, id))
    .limit(1);

  const row = rows[0];
  if (!row) {
    return null;
  }

  const notes = await db
    .select({
      id: auditNotes.id,
      severity: auditNotes.severity,
      note: auditNotes.note,
      isResolved: auditNotes.isResolved,
      authorId: auditNotes.authorId,
      authorName: users.fullName,
      createdAt: auditNotes.createdAt,
      resolvedAt: auditNotes.resolvedAt,
    })
    .from(auditNotes)
    .innerJoin(users, eq(auditNotes.authorId, users.id))
    .where(eq(auditNotes.transactionId, id))
    .orderBy(desc(auditNotes.createdAt));

  return { row, notes };
}
