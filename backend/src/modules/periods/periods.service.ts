import { writeAuditLog } from '../../core/audit/audit-writer.js';
import { badRequest, conflict, notFound } from '../../core/errors/app-error.js';
import { ErrorCodes } from '../../core/errors/error-codes.js';
import type { AuthContextUser, ClientMetadata } from '../../core/types.js';
import { getDb, type DbExecutor } from '../../db/client.js';
import type { PeriodStatus, UnlockReqStatus } from '../../db/schema/enums.js';
import type { AccountingPeriodRow } from '../../db/schema/periods.js';
import * as repo from './periods.repository.js';
import type {
  ApproveUnlockRequestInput,
  CreateUnlockRequestInput,
  RejectUnlockRequestInput,
} from './periods.schema.js';

const MONTH_NAMES_ID = [
  'Januari',
  'Februari',
  'Maret',
  'April',
  'Mei',
  'Juni',
  'Juli',
  'Agustus',
  'September',
  'Oktober',
  'November',
  'Desember',
];

export function formatPeriodLabel(year: number, month: number): string {
  const name = MONTH_NAMES_ID[month - 1] ?? `Bulan ${month}`;
  return `${name} ${year}`;
}

export function computeEffectivePeriodStatus(
  period: Pick<AccountingPeriodRow, 'status' | 'unlockExpiresAt'>,
  now: Date = new Date(),
): PeriodStatus {
  if (period.status === 'TEMP_UNLOCKED') {
    if (!period.unlockExpiresAt || period.unlockExpiresAt <= now) {
      return 'LOCKED';
    }
    return 'TEMP_UNLOCKED';
  }
  return period.status;
}

export async function assertPeriodWritable(
  executor: DbExecutor,
  year: number,
  month: number,
  now: Date = new Date(),
): Promise<void> {
  const period = await repo.findPeriodByYearMonth(executor, year, month);
  if (!period) {
    return; // Period not created yet -> implicitly OPEN
  }

  const effective = computeEffectivePeriodStatus(period, now);
  if (effective === 'LOCKED') {
    throw conflict(
      ErrorCodes.PERIOD_LOCKED,
      `Periode ${formatPeriodLabel(year, month)} sudah dikunci. Ajukan permintaan buka kunci ke Master.`,
      { year, month },
    );
  }
}

function toPeriodDto(row: AccountingPeriodRow, now: Date) {
  const effectiveStatus = computeEffectivePeriodStatus(row, now);
  return {
    id: row.id,
    year: row.year,
    month: row.month,
    label: formatPeriodLabel(row.year, row.month),
    status: effectiveStatus,
    openingBalance: row.openingBalance,
    closingBalance: row.closingBalance,
    lockedBy: row.lockedBy,
    lockedAt: row.lockedAt ? row.lockedAt.toISOString() : null,
    unlockExpiresAt:
      effectiveStatus === 'TEMP_UNLOCKED' && row.unlockExpiresAt
        ? row.unlockExpiresAt.toISOString()
        : null,
  };
}

export async function listPeriods(year?: number) {
  const now = new Date();
  const rows = await repo.listPeriods(getDb(), year);
  return rows.map((row) => toPeriodDto(row, now));
}

export async function lockPeriod(
  actor: AuthContextUser,
  year: number,
  month: number,
  meta: ClientMetadata,
) {
  const db = getDb();
  const now = new Date();

  const locked = await db.transaction(async (tx) => {
    const period = await repo.ensurePeriodRow(tx, year, month);
    const effective = computeEffectivePeriodStatus(period, now);
    if (effective === 'LOCKED') {
      throw conflict(
        ErrorCodes.PERIOD_LOCKED,
        `Periode ${formatPeriodLabel(year, month)} sudah dalam status terkunci.`,
      );
    }

    const closingBalance = await repo.computeBalanceThroughPeriod(tx, year, month);
    const updated = await repo.lockPeriodRow(tx, period.id, closingBalance, actor.userId, now);

    await writeAuditLog(tx, {
      actorId: actor.userId,
      actorRole: actor.role,
      action: 'PERIOD_LOCK',
      entityType: 'accounting_period',
      entityId: updated.id,
      ipAddress: meta.ipAddress,
      deviceInfo: meta.deviceName ?? meta.platform,
      beforeData: { status: effective },
      afterData: { year, month, status: 'LOCKED', closingBalance },
    });

    return updated;
  });

  return toPeriodDto(locked, now);
}

export async function requestUnlock(
  actor: AuthContextUser,
  year: number,
  month: number,
  input: CreateUnlockRequestInput,
  meta: ClientMetadata,
) {
  const db = getDb();
  const now = new Date();

  const created = await db.transaction(async (tx) => {
    const period = await repo.findPeriodByYearMonth(tx, year, month);
    if (!period) {
      throw notFound(`Periode ${formatPeriodLabel(year, month)} belum tercatat.`);
    }

    const effective = computeEffectivePeriodStatus(period, now);
    if (effective !== 'LOCKED') {
      throw badRequest(
        `Periode ${formatPeriodLabel(year, month)} saat ini sedang terbuka dan tidak perlu permintaan buka kunci.`,
      );
    }

    const pending = await repo.findPendingUnlockRequestForPeriod(tx, period.id);
    if (pending) {
      throw conflict(
        ErrorCodes.DUPLICATE_RESOURCE,
        `Sudah ada permintaan buka kunci yang menunggu persetujuan Master untuk ${formatPeriodLabel(year, month)}.`,
      );
    }

    const reqRow = await repo.insertUnlockRequest(tx, {
      periodId: period.id,
      requestedBy: actor.userId,
      reason: input.reason,
    });

    await writeAuditLog(tx, {
      actorId: actor.userId,
      actorRole: actor.role,
      action: 'PERIOD_UNLOCK_REQUEST',
      entityType: 'period_unlock_request',
      entityId: reqRow.id,
      ipAddress: meta.ipAddress,
      deviceInfo: meta.deviceName ?? meta.platform,
      afterData: { year, month, reason: input.reason },
    });

    return reqRow;
  });

  return {
    id: created.id,
    periodId: created.periodId,
    year,
    month,
    reason: created.reason,
    status: created.status,
    createdAt: created.createdAt.toISOString(),
  };
}

export async function listUnlockRequests(status?: UnlockReqStatus) {
  const rows = await repo.listUnlockRequestsDetailed(getDb(), status);
  return rows.map((r) => ({
    id: r.id,
    periodId: r.periodId,
    year: r.year,
    month: r.month,
    label: formatPeriodLabel(r.year, r.month),
    requestedBy: r.requestedBy,
    requestedByName: r.requestedByName,
    reason: r.reason,
    status: r.status,
    reviewedBy: r.reviewedBy,
    reviewNote: r.reviewNote,
    durationHours: r.durationHours,
    createdAt: r.createdAt.toISOString(),
    reviewedAt: r.reviewedAt ? r.reviewedAt.toISOString() : null,
  }));
}

export async function approveUnlockRequest(
  actor: AuthContextUser,
  requestId: string,
  input: ApproveUnlockRequestInput,
  meta: ClientMetadata,
) {
  const db = getDb();
  const now = new Date();

  return db.transaction(async (tx) => {
    const reqRow = await repo.findUnlockRequestById(tx, requestId);
    if (!reqRow) {
      throw notFound('Permintaan buka kunci tidak ditemukan.');
    }
    if (reqRow.status !== 'PENDING') {
      throw conflict(
        ErrorCodes.DUPLICATE_RESOURCE,
        `Permintaan ini sudah diproses dengan status ${reqRow.status}.`,
      );
    }

    const period = await repo.findPeriodById(tx, reqRow.periodId);
    if (!period) {
      throw notFound('Periode pembukuan terkait tidak ditemukan.');
    }

    const durationHours = input.durationHours ?? 24;
    const unlockExpiresAt = new Date(now.getTime() + durationHours * 60 * 60 * 1000);

    const updatedReq = await repo.reviewUnlockRequest(tx, reqRow.id, {
      status: 'APPROVED',
      reviewedBy: actor.userId,
      reviewNote: input.reviewNote ?? null,
      durationHours,
      reviewedAt: now,
    });

    const updatedPeriod = await repo.tempUnlockPeriodRow(tx, period.id, unlockExpiresAt, now);

    await writeAuditLog(tx, {
      actorId: actor.userId,
      actorRole: actor.role,
      action: 'PERIOD_UNLOCK_APPROVE',
      entityType: 'period_unlock_request',
      entityId: updatedReq.id,
      ipAddress: meta.ipAddress,
      deviceInfo: meta.deviceName ?? meta.platform,
      afterData: {
        year: period.year,
        month: period.month,
        durationHours,
        unlockExpiresAt: unlockExpiresAt.toISOString(),
        reviewNote: input.reviewNote ?? null,
      },
    });

    return {
      requestId: updatedReq.id,
      status: updatedReq.status,
      period: toPeriodDto(updatedPeriod, now),
    };
  });
}

export async function rejectUnlockRequest(
  actor: AuthContextUser,
  requestId: string,
  input: RejectUnlockRequestInput,
  meta: ClientMetadata,
) {
  const db = getDb();
  const now = new Date();

  return db.transaction(async (tx) => {
    const reqRow = await repo.findUnlockRequestById(tx, requestId);
    if (!reqRow) {
      throw notFound('Permintaan buka kunci tidak ditemukan.');
    }
    if (reqRow.status !== 'PENDING') {
      throw conflict(
        ErrorCodes.DUPLICATE_RESOURCE,
        `Permintaan ini sudah diproses dengan status ${reqRow.status}.`,
      );
    }

    const updatedReq = await repo.reviewUnlockRequest(tx, reqRow.id, {
      status: 'REJECTED',
      reviewedBy: actor.userId,
      reviewNote: input.reviewNote,
      reviewedAt: now,
    });

    await writeAuditLog(tx, {
      actorId: actor.userId,
      actorRole: actor.role,
      action: 'PERIOD_UNLOCK_REJECT',
      entityType: 'period_unlock_request',
      entityId: updatedReq.id,
      ipAddress: meta.ipAddress,
      deviceInfo: meta.deviceName ?? meta.platform,
      afterData: { reviewNote: input.reviewNote },
    });

    return {
      requestId: updatedReq.id,
      status: updatedReq.status,
      reviewNote: updatedReq.reviewNote,
    };
  });
}
