import { and, asc, count, desc, eq, gte, lte } from 'drizzle-orm';
import type { DbExecutor } from '../../db/client.js';
import { auditLogs, auditNotes, type AuditNoteRow } from '../../db/schema/audit.js';
import type { NoteSeverity } from '../../db/schema/enums.js';
import { transactions } from '../../db/schema/ledger.js';
import { users } from '../../db/schema/users.js';

export interface ListAuditLogsFilter {
  action?: string;
  actorId?: string;
  dateFrom?: Date;
  dateTo?: Date;
  limit: number;
  offset: number;
}

export async function listAuditLogs(db: DbExecutor, filter: ListAuditLogsFilter) {
  const conditions = [];
  if (filter.action) {
    conditions.push(eq(auditLogs.action, filter.action));
  }
  if (filter.actorId) {
    conditions.push(eq(auditLogs.actorId, filter.actorId));
  }
  if (filter.dateFrom) {
    conditions.push(gte(auditLogs.createdAt, filter.dateFrom));
  }
  if (filter.dateTo) {
    conditions.push(lte(auditLogs.createdAt, filter.dateTo));
  }

  const whereClause = conditions.length > 0 ? and(...conditions) : undefined;

  const [rows, totalRows] = await Promise.all([
    db
      .select({
        id: auditLogs.id,
        seqNo: auditLogs.seqNo,
        actorId: auditLogs.actorId,
        actorRole: auditLogs.actorRole,
        actorUsername: users.username,
        actorFullName: users.fullName,
        action: auditLogs.action,
        entityType: auditLogs.entityType,
        entityId: auditLogs.entityId,
        ipAddress: auditLogs.ipAddress,
        deviceInfo: auditLogs.deviceInfo,
        beforeData: auditLogs.beforeData,
        afterData: auditLogs.afterData,
        createdAt: auditLogs.createdAt,
        recordHash: auditLogs.recordHash,
      })
      .from(auditLogs)
      .leftJoin(users, eq(auditLogs.actorId, users.id))
      .where(whereClause)
      .orderBy(desc(auditLogs.seqNo))
      .limit(filter.limit)
      .offset(filter.offset),
    db.select({ total: count() }).from(auditLogs).where(whereClause),
  ]);

  return { rows, total: Number(totalRows[0]?.total ?? 0) };
}

export async function loadAllTransactionsForIntegrity(db: DbExecutor) {
  return db
    .select({
      seqNo: transactions.seqNo,
      id: transactions.id,
      idempotencyKey: transactions.idempotencyKey,
      cashAccountId: transactions.cashAccountId,
      categoryId: transactions.categoryId,
      type: transactions.type,
      amount: transactions.amount,
      balanceAfter: transactions.balanceAfter,
      transactionDate: transactions.transactionDate,
      periodYear: transactions.periodYear,
      periodMonth: transactions.periodMonth,
      description: transactions.description,
      referenceNo: transactions.referenceNo,
      isReversal: transactions.isReversal,
      reversalOfId: transactions.reversalOfId,
      createdBy: transactions.createdBy,
      createdAt: transactions.createdAt,
      prevHash: transactions.prevHash,
      recordHash: transactions.recordHash,
    })
    .from(transactions)
    .orderBy(asc(transactions.seqNo));
}

export async function loadAllAuditLogsForIntegrity(db: DbExecutor) {
  return db
    .select({
      seqNo: auditLogs.seqNo,
      id: auditLogs.id,
      actorId: auditLogs.actorId,
      actorRole: auditLogs.actorRole,
      action: auditLogs.action,
      entityType: auditLogs.entityType,
      entityId: auditLogs.entityId,
      ipAddress: auditLogs.ipAddress,
      deviceInfo: auditLogs.deviceInfo,
      beforeData: auditLogs.beforeData,
      afterData: auditLogs.afterData,
      createdAt: auditLogs.createdAt,
      prevHash: auditLogs.prevHash,
      recordHash: auditLogs.recordHash,
    })
    .from(auditLogs)
    .orderBy(asc(auditLogs.seqNo));
}

export async function listAuditNotesDetailed(
  db: DbExecutor,
  filter: { transactionId?: string; isResolved?: boolean },
) {
  const conditions = [];
  if (filter.transactionId) {
    conditions.push(eq(auditNotes.transactionId, filter.transactionId));
  }
  if (filter.isResolved !== undefined) {
    conditions.push(eq(auditNotes.isResolved, filter.isResolved));
  }

  return db
    .select({
      id: auditNotes.id,
      transactionId: auditNotes.transactionId,
      transactionSeqNo: transactions.seqNo,
      transactionDate: transactions.transactionDate,
      transactionDescription: transactions.description,
      transactionAmount: transactions.amount,
      transactionType: transactions.type,
      authorId: auditNotes.authorId,
      authorName: users.fullName,
      severity: auditNotes.severity,
      note: auditNotes.note,
      isResolved: auditNotes.isResolved,
      resolvedAt: auditNotes.resolvedAt,
      resolvedBy: auditNotes.resolvedBy,
      createdAt: auditNotes.createdAt,
    })
    .from(auditNotes)
    .innerJoin(transactions, eq(auditNotes.transactionId, transactions.id))
    .innerJoin(users, eq(auditNotes.authorId, users.id))
    .where(conditions.length > 0 ? and(...conditions) : undefined)
    .orderBy(desc(auditNotes.createdAt));
}

export async function transactionExists(db: DbExecutor, id: string): Promise<boolean> {
  const rows = await db
    .select({ id: transactions.id })
    .from(transactions)
    .where(eq(transactions.id, id))
    .limit(1);
  return rows.length > 0;
}

export async function insertAuditNote(
  db: DbExecutor,
  input: { transactionId: string; authorId: string; severity: NoteSeverity; note: string },
): Promise<AuditNoteRow> {
  const rows = await db.insert(auditNotes).values(input).returning();
  const created = rows[0];
  if (!created) {
    throw new Error('Gagal menyimpan catatan pemeriksaan.');
  }
  return created;
}

export async function findAuditNoteById(
  db: DbExecutor,
  id: string,
): Promise<AuditNoteRow | null> {
  const rows = await db.select().from(auditNotes).where(eq(auditNotes.id, id)).limit(1);
  return rows[0] ?? null;
}

export async function resolveAuditNoteRow(
  db: DbExecutor,
  id: string,
  resolvedBy: string,
  now: Date,
): Promise<AuditNoteRow> {
  const rows = await db
    .update(auditNotes)
    .set({ isResolved: true, resolvedBy, resolvedAt: now })
    .where(eq(auditNotes.id, id))
    .returning();
  const updated = rows[0];
  if (!updated) {
    throw new Error('Gagal menyelesaikan catatan pemeriksaan.');
  }
  return updated;
}
