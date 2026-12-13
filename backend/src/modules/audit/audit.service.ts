import { writeAuditLog } from '../../core/audit/audit-writer.js';
import {
  computeAuditLogHash,
  computeTransactionHash,
  verifyHashChain,
} from '../../core/crypto/hash-chain.js';
import { conflict, notFound } from '../../core/errors/app-error.js';
import { ErrorCodes } from '../../core/errors/error-codes.js';
import type { AuthContextUser, ClientMetadata } from '../../core/types.js';
import { parsePagination } from '../../core/utils/response.js';
import { getDb } from '../../db/client.js';
import * as repo from './audit.repository.js';
import type {
  CreateAuditNoteInput,
  ListAuditLogsQuery,
  ListAuditNotesQuery,
} from './audit.schema.js';

export async function listAuditLogs(query: ListAuditLogsQuery) {
  const { page, limit, offset } = parsePagination(query.page, query.limit);
  // Convert WIB date strings to UTC boundaries
  const dateFrom = query.dateFrom
    ? new Date(`${query.dateFrom}T00:00:00.000+07:00`)
    : undefined;
  const dateTo = query.dateTo
    ? new Date(`${query.dateTo}T23:59:59.999+07:00`)
    : undefined;

  const { rows, total } = await repo.listAuditLogs(getDb(), {
    action: query.action,
    actorId: query.actorId,
    dateFrom,
    dateTo,
    limit,
    offset,
  });

  return {
    items: rows.map((r) => ({
      ...r,
      createdAt: r.createdAt.toISOString(),
    })),
    meta: { page, limit, total },
  };
}

export async function verifyIntegrity(actor: AuthContextUser, meta: ClientMetadata) {
  const db = getDb();
  const [txRows, logRows] = await Promise.all([
    repo.loadAllTransactionsForIntegrity(db),
    repo.loadAllAuditLogsForIntegrity(db),
  ]);

  const txResult = verifyHashChain(txRows, computeTransactionHash);
  const logResult = verifyHashChain(logRows, computeAuditLogHash);
  const checkedAt = new Date().toISOString();

  await db.transaction(async (tx) => {
    await writeAuditLog(tx, {
      actorId: actor.userId,
      actorRole: actor.role,
      action: 'AUDIT_VERIFY_INTEGRITY',
      entityType: 'system',
      ipAddress: meta.ipAddress,
      deviceInfo: meta.deviceName ?? meta.platform,
      afterData: {
        transactionsValid: txResult.valid,
        transactionsChecked: txResult.checkedCount,
        auditLogsValid: logResult.valid,
        auditLogsChecked: logResult.checkedCount,
      },
    });
  });

  return {
    checkedAt,
    transactions: txResult,
    auditLogs: logResult,
  };
}

export async function listAuditNotes(query: ListAuditNotesQuery) {
  const rows = await repo.listAuditNotesDetailed(getDb(), {
    transactionId: query.transactionId,
    isResolved: query.isResolved,
  });

  return rows.map((r) => ({
    ...r,
    createdAt: r.createdAt.toISOString(),
    resolvedAt: r.resolvedAt ? r.resolvedAt.toISOString() : null,
  }));
}

export async function createAuditNote(
  actor: AuthContextUser,
  input: CreateAuditNoteInput,
  meta: ClientMetadata,
) {
  const db = getDb();
  const exists = await repo.transactionExists(db, input.transactionId);
  if (!exists) {
    throw notFound('Transaksi tidak ditemukan.');
  }

  const created = await db.transaction(async (tx) => {
    const row = await repo.insertAuditNote(tx, {
      transactionId: input.transactionId,
      authorId: actor.userId,
      severity: input.severity,
      note: input.note,
    });

    await writeAuditLog(tx, {
      actorId: actor.userId,
      actorRole: actor.role,
      action: 'AUDIT_NOTE_CREATE',
      entityType: 'audit_note',
      entityId: row.id,
      ipAddress: meta.ipAddress,
      deviceInfo: meta.deviceName ?? meta.platform,
      afterData: {
        transactionId: row.transactionId,
        severity: row.severity,
        note: row.note,
      },
    });

    return row;
  });

  return {
    id: created.id,
    transactionId: created.transactionId,
    severity: created.severity,
    note: created.note,
    isResolved: created.isResolved,
    createdAt: created.createdAt.toISOString(),
  };
}

export async function resolveAuditNote(
  actor: AuthContextUser,
  noteId: string,
  meta: ClientMetadata,
) {
  const db = getDb();
  const existing = await repo.findAuditNoteById(db, noteId);
  if (!existing) {
    throw notFound('Catatan pemeriksaan tidak ditemukan.');
  }
  if (existing.isResolved) {
    throw conflict(
      ErrorCodes.DUPLICATE_RESOURCE,
      'Catatan pemeriksaan ini sudah ditandai selesai.',
    );
  }

  const now = new Date();
  const updated = await db.transaction(async (tx) => {
    const row = await repo.resolveAuditNoteRow(tx, noteId, actor.userId, now);
    await writeAuditLog(tx, {
      actorId: actor.userId,
      actorRole: actor.role,
      action: 'AUDIT_NOTE_RESOLVE',
      entityType: 'audit_note',
      entityId: row.id,
      ipAddress: meta.ipAddress,
      deviceInfo: meta.deviceName ?? meta.platform,
      afterData: { transactionId: row.transactionId, isResolved: true },
    });
    return row;
  });

  return {
    id: updated.id,
    isResolved: updated.isResolved,
    resolvedAt: updated.resolvedAt ? updated.resolvedAt.toISOString() : null,
  };
}
