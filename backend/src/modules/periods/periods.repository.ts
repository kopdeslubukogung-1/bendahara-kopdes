import { and, asc, desc, eq, lte, sql } from 'drizzle-orm';
import type { DbExecutor } from '../../db/client.js';
import type { UnlockReqStatus } from '../../db/schema/enums.js';
import { transactions } from '../../db/schema/ledger.js';
import {
  accountingPeriods,
  periodUnlockRequests,
  type AccountingPeriodRow,
  type PeriodUnlockRequestRow,
} from '../../db/schema/periods.js';
import { users } from '../../db/schema/users.js';

export async function listPeriods(
  db: DbExecutor,
  year?: number,
): Promise<AccountingPeriodRow[]> {
  return db
    .select()
    .from(accountingPeriods)
    .where(year !== undefined ? eq(accountingPeriods.year, year) : undefined)
    .orderBy(desc(accountingPeriods.year), desc(accountingPeriods.month));
}

export async function findPeriodByYearMonth(
  db: DbExecutor,
  year: number,
  month: number,
): Promise<AccountingPeriodRow | null> {
  const rows = await db
    .select()
    .from(accountingPeriods)
    .where(and(eq(accountingPeriods.year, year), eq(accountingPeriods.month, month)))
    .limit(1);
  return rows[0] ?? null;
}

export async function findPeriodById(
  db: DbExecutor,
  id: string,
): Promise<AccountingPeriodRow | null> {
  const rows = await db
    .select()
    .from(accountingPeriods)
    .where(eq(accountingPeriods.id, id))
    .limit(1);
  return rows[0] ?? null;
}

export async function ensurePeriodRow(
  db: DbExecutor,
  year: number,
  month: number,
  openingBalance = 0,
): Promise<AccountingPeriodRow> {
  await db
    .insert(accountingPeriods)
    .values({
      year,
      month,
      status: 'OPEN',
      openingBalance,
    })
    .onConflictDoNothing();

  const row = await findPeriodByYearMonth(db, year, month);
  if (!row) {
    throw new Error(`Gagal memastikan periode ${year}-${month}.`);
  }
  return row;
}

export async function computeBalanceThroughPeriod(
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
    .where(lte(sql`(${transactions.periodYear} * 100 + ${transactions.periodMonth})`, cutoff));

  return Number(rows[0]?.net ?? 0);
}

export async function lockPeriodRow(
  db: DbExecutor,
  id: string,
  closingBalance: number,
  lockedBy: string,
  now: Date,
): Promise<AccountingPeriodRow> {
  const rows = await db
    .update(accountingPeriods)
    .set({
      status: 'LOCKED',
      closingBalance,
      lockedBy,
      lockedAt: now,
      unlockExpiresAt: null,
      updatedAt: now,
    })
    .where(eq(accountingPeriods.id, id))
    .returning();
  const updated = rows[0];
  if (!updated) {
    throw new Error('Gagal mengunci periode.');
  }
  return updated;
}

export async function tempUnlockPeriodRow(
  db: DbExecutor,
  id: string,
  unlockExpiresAt: Date,
  now: Date,
): Promise<AccountingPeriodRow> {
  const rows = await db
    .update(accountingPeriods)
    .set({
      status: 'TEMP_UNLOCKED',
      unlockExpiresAt,
      updatedAt: now,
    })
    .where(eq(accountingPeriods.id, id))
    .returning();
  const updated = rows[0];
  if (!updated) {
    throw new Error('Gagal membuka kunci periode sementara.');
  }
  return updated;
}

export async function findPendingUnlockRequestForPeriod(
  db: DbExecutor,
  periodId: string,
): Promise<PeriodUnlockRequestRow | null> {
  const rows = await db
    .select()
    .from(periodUnlockRequests)
    .where(
      and(
        eq(periodUnlockRequests.periodId, periodId),
        eq(periodUnlockRequests.status, 'PENDING'),
      ),
    )
    .limit(1);
  return rows[0] ?? null;
}

export async function findUnlockRequestById(
  db: DbExecutor,
  id: string,
): Promise<PeriodUnlockRequestRow | null> {
  const rows = await db
    .select()
    .from(periodUnlockRequests)
    .where(eq(periodUnlockRequests.id, id))
    .limit(1);
  return rows[0] ?? null;
}

export async function insertUnlockRequest(
  db: DbExecutor,
  input: { periodId: string; requestedBy: string; reason: string },
): Promise<PeriodUnlockRequestRow> {
  const rows = await db
    .insert(periodUnlockRequests)
    .values({
      periodId: input.periodId,
      requestedBy: input.requestedBy,
      reason: input.reason,
      status: 'PENDING',
    })
    .returning();
  const created = rows[0];
  if (!created) {
    throw new Error('Gagal membuat permintaan buka kunci periode.');
  }
  return created;
}

export async function reviewUnlockRequest(
  db: DbExecutor,
  id: string,
  patch: {
    status: 'APPROVED' | 'REJECTED';
    reviewedBy: string;
    reviewNote: string | null;
    durationHours?: number;
    reviewedAt: Date;
  },
): Promise<PeriodUnlockRequestRow> {
  const rows = await db
    .update(periodUnlockRequests)
    .set({
      status: patch.status,
      reviewedBy: patch.reviewedBy,
      reviewNote: patch.reviewNote,
      ...(patch.durationHours !== undefined ? { durationHours: patch.durationHours } : {}),
      reviewedAt: patch.reviewedAt,
    })
    .where(eq(periodUnlockRequests.id, id))
    .returning();
  const updated = rows[0];
  if (!updated) {
    throw new Error('Gagal memperbarui status permintaan buka kunci.');
  }
  return updated;
}

export async function listUnlockRequestsDetailed(
  db: DbExecutor,
  status?: UnlockReqStatus,
) {
  return db
    .select({
      id: periodUnlockRequests.id,
      periodId: periodUnlockRequests.periodId,
      year: accountingPeriods.year,
      month: accountingPeriods.month,
      requestedBy: periodUnlockRequests.requestedBy,
      requestedByName: users.fullName,
      reason: periodUnlockRequests.reason,
      status: periodUnlockRequests.status,
      reviewedBy: periodUnlockRequests.reviewedBy,
      reviewNote: periodUnlockRequests.reviewNote,
      durationHours: periodUnlockRequests.durationHours,
      createdAt: periodUnlockRequests.createdAt,
      reviewedAt: periodUnlockRequests.reviewedAt,
    })
    .from(periodUnlockRequests)
    .innerJoin(accountingPeriods, eq(periodUnlockRequests.periodId, accountingPeriods.id))
    .innerJoin(users, eq(periodUnlockRequests.requestedBy, users.id))
    .where(status ? eq(periodUnlockRequests.status, status) : undefined)
    .orderBy(desc(periodUnlockRequests.createdAt), asc(accountingPeriods.year));
}
