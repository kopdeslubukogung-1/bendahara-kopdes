import { and, asc, count, eq, lt, sql } from 'drizzle-orm';
import type { DbExecutor } from '../../db/client.js';
import { auditNotes } from '../../db/schema/audit.js';
import { categories, transactions } from '../../db/schema/ledger.js';
import { periodUnlockRequests } from '../../db/schema/periods.js';
import { users } from '../../db/schema/users.js';

export async function getMonthAggregate(db: DbExecutor, year: number, month: number) {
  const rows = await db
    .select({
      totalIn: sql<string>`COALESCE(SUM(CASE WHEN ${transactions.type} = 'IN' AND ${transactions.status} = 'POSTED' AND ${transactions.isReversal} = false THEN ${transactions.amount} ELSE 0 END), 0)`,
      totalOut: sql<string>`COALESCE(SUM(CASE WHEN ${transactions.type} = 'OUT' AND ${transactions.status} = 'POSTED' AND ${transactions.isReversal} = false THEN ${transactions.amount} ELSE 0 END), 0)`,
      postedCount: sql<string>`COALESCE(SUM(CASE WHEN ${transactions.status} = 'POSTED' AND ${transactions.isReversal} = false THEN 1 ELSE 0 END), 0)`,
      voidedCount: sql<string>`COALESCE(SUM(CASE WHEN ${transactions.status} = 'VOIDED' AND ${transactions.isReversal} = false THEN 1 ELSE 0 END), 0)`,
    })
    .from(transactions)
    .where(and(eq(transactions.periodYear, year), eq(transactions.periodMonth, month)));

  const row = rows[0];
  return {
    totalIn: Number(row?.totalIn ?? 0),
    totalOut: Number(row?.totalOut ?? 0),
    postedCount: Number(row?.postedCount ?? 0),
    voidedCount: Number(row?.voidedCount ?? 0),
  };
}

export async function getOpeningBalanceBeforePeriod(
  db: DbExecutor,
  year: number,
  month: number,
): Promise<number> {
  const cutoff = year * 100 + month;
  const rows = await db
    .select({
      net: sql<string>`COALESCE(SUM(CASE WHEN ${transactions.type} = 'IN' THEN ${transactions.amount} ELSE -${transactions.amount} END), 0)`,
    })
    .from(transactions)
    .where(
      and(
        lt(sql`(${transactions.periodYear} * 100 + ${transactions.periodMonth})`, cutoff),
        eq(transactions.status, 'POSTED'),
        eq(transactions.isReversal, false),
      ),
    );

  return Number(rows[0]?.net ?? 0);
}

export async function getLedgerEntriesForPeriod(
  db: DbExecutor,
  year: number,
  month: number,
) {
  return db
    .select({
      id: transactions.id,
      seqNo: transactions.seqNo,
      transactionDate: transactions.transactionDate,
      type: transactions.type,
      amount: transactions.amount,
      categoryId: transactions.categoryId,
      categoryName: categories.name,
      description: transactions.description,
      referenceNo: transactions.referenceNo,
      status: transactions.status,
      isReversal: transactions.isReversal,
      reversalOfId: transactions.reversalOfId,
      voidReason: transactions.voidReason,
      createdByName: users.fullName,
      createdAt: transactions.createdAt,
    })
    .from(transactions)
    .innerJoin(categories, eq(transactions.categoryId, categories.id))
    .innerJoin(users, eq(transactions.createdBy, users.id))
    .where(and(eq(transactions.periodYear, year), eq(transactions.periodMonth, month)))
    .orderBy(asc(transactions.transactionDate), asc(transactions.seqNo));
}

export async function getCategoryBreakdownForPeriod(
  db: DbExecutor,
  year: number,
  month: number,
) {
  const rows = await db
    .select({
      categoryId: categories.id,
      categoryName: categories.name,
      type: transactions.type,
      totalAmount: sql<string>`COALESCE(SUM(${transactions.amount}), 0)`,
      txCount: count(),
    })
    .from(transactions)
    .innerJoin(categories, eq(transactions.categoryId, categories.id))
    .where(
      and(
        eq(transactions.periodYear, year),
        eq(transactions.periodMonth, month),
        eq(transactions.status, 'POSTED'),
        eq(transactions.isReversal, false),
      ),
    )
    .groupBy(categories.id, categories.name, transactions.type)
    .orderBy(asc(transactions.type), asc(categories.name));

  return rows.map((r) => ({
    categoryId: r.categoryId,
    categoryName: r.categoryName,
    type: r.type,
    totalAmount: Number(r.totalAmount),
    txCount: Number(r.txCount),
  }));
}

export async function countPendingBadges(db: DbExecutor) {
  const [unlockRows, noteRows] = await Promise.all([
    db
      .select({ total: count() })
      .from(periodUnlockRequests)
      .where(eq(periodUnlockRequests.status, 'PENDING')),
    db
      .select({ total: count() })
      .from(auditNotes)
      .where(eq(auditNotes.isResolved, false)),
  ]);

  return {
    pendingUnlockRequests: Number(unlockRows[0]?.total ?? 0),
    unresolvedAuditNotes: Number(noteRows[0]?.total ?? 0),
  };
}
