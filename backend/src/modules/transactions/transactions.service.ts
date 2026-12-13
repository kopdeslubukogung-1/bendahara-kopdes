import { randomUUID } from 'node:crypto';
import { writeAuditLog } from '../../core/audit/audit-writer.js';
import {
  GENESIS_HASH,
  canonicalJson,
  computeTransactionHash,
  sha256Hex,
} from '../../core/crypto/hash-chain.js';
import { badRequest, conflict, notFound } from '../../core/errors/app-error.js';
import { ErrorCodes } from '../../core/errors/error-codes.js';
import type { AuthContextUser, ClientMetadata } from '../../core/types.js';
import { parseAccountingDate } from '../../core/utils/date.js';
import { parsePagination } from '../../core/utils/response.js';
import { getDb } from '../../db/client.js';
import type { TxType } from '../../db/schema/enums.js';
import type { TransactionRow } from '../../db/schema/ledger.js';
import { findCategoryById } from '../categories/categories.repository.js';
import { ensurePeriodRow } from '../periods/periods.repository.js';
import { assertPeriodWritable } from '../periods/periods.service.js';
import * as repo from './transactions.repository.js';
import type {
  CreateTransactionInput,
  ListTransactionsQuery,
  VoidTransactionInput,
} from './transactions.schema.js';

function toTransactionSummaryDto(row: TransactionRow) {
  return {
    id: row.id,
    seqNo: row.seqNo,
    cashAccountId: row.cashAccountId,
    categoryId: row.categoryId,
    type: row.type,
    amount: row.amount,
    balanceAfter: row.balanceAfter,
    transactionDate: row.transactionDate,
    periodYear: row.periodYear,
    periodMonth: row.periodMonth,
    description: row.description,
    referenceNo: row.referenceNo,
    status: row.status,
    isReversal: row.isReversal,
    reversalOfId: row.reversalOfId,
    voidReason: row.voidReason,
    voidedAt: row.voidedAt ? row.voidedAt.toISOString() : null,
    createdBy: row.createdBy,
    createdAt: row.createdAt.toISOString(),
  };
}

export async function listTransactions(query: ListTransactionsQuery) {
  const { page, limit, offset } = parsePagination(query.page, query.limit);
  const { rows, total } = await repo.listTransactionsDetailed(getDb(), {
    year: query.year,
    month: query.month,
    type: query.type,
    categoryId: query.categoryId,
    status: query.status,
    includeReversals: query.includeReversals,
    search: query.search,
    limit,
    offset,
  });

  return {
    items: rows.map((r) => ({
      ...r,
      voidedAt: r.voidedAt ? r.voidedAt.toISOString() : null,
      createdAt: r.createdAt.toISOString(),
    })),
    meta: { page, limit, total },
  };
}

export async function getTransactionDetail(id: string) {
  const result = await repo.findTransactionDetailedById(getDb(), id);
  if (!result) {
    throw notFound('Transaksi tidak ditemukan.');
  }

  return {
    ...result.row,
    voidedAt: result.row.voidedAt ? result.row.voidedAt.toISOString() : null,
    createdAt: result.row.createdAt.toISOString(),
    auditNotes: result.notes.map((n) => ({
      ...n,
      createdAt: n.createdAt.toISOString(),
      resolvedAt: n.resolvedAt ? n.resolvedAt.toISOString() : null,
    })),
  };
}

export async function createTransaction(
  actor: AuthContextUser,
  idempotencyKey: string,
  input: CreateTransactionInput,
  meta: ClientMetadata,
): Promise<{ transaction: ReturnType<typeof toTransactionSummaryDto>; replayed: boolean }> {
  const db = getDb();
  const { year: periodYear, month: periodMonth } = parseAccountingDate(input.transactionDate);
  const fingerprint = sha256Hex(
    canonicalJson({
      op: 'CREATE',
      type: input.type,
      cashAccountId: input.cashAccountId ?? 'KAS_TUNAI',
      categoryId: input.categoryId,
      amount: input.amount,
      transactionDate: input.transactionDate,
      description: input.description,
      referenceNo: input.referenceNo ?? null,
    }),
  );

  // Fast idempotency check before locking
  const existingFast = await repo.findTransactionByIdempotencyKey(db, idempotencyKey);
  if (existingFast) {
    if (existingFast.requestFingerprint !== fingerprint) {
      throw conflict(
        ErrorCodes.IDEMPOTENCY_CONFLICT,
        'X-Idempotency-Key sudah pernah digunakan dengan data transaksi berbeda.',
      );
    }
    return { transaction: toTransactionSummaryDto(existingFast), replayed: true };
  }

  const now = new Date(Date.now());

  return db.transaction(async (tx) => {
    const existing = await repo.findTransactionByIdempotencyKey(tx, idempotencyKey);
    if (existing) {
      if (existing.requestFingerprint !== fingerprint) {
        throw conflict(
          ErrorCodes.IDEMPOTENCY_CONFLICT,
          'X-Idempotency-Key sudah pernah digunakan dengan data transaksi berbeda.',
        );
      }
      return { transaction: toTransactionSummaryDto(existing), replayed: true };
    }

    await assertPeriodWritable(tx, periodYear, periodMonth, now);

    const category = await findCategoryById(tx, input.categoryId);
    if (!category || !category.isActive) {
      throw badRequest('Kategori tidak ditemukan atau sudah dinonaktifkan.');
    }
    if (category.type !== input.type) {
      throw badRequest(
        `Kategori '${category.name}' hanya berlaku untuk transaksi ${category.type}.`,
      );
    }

    const account = await repo.lockCashAccountForUpdate(tx, input.cashAccountId);
    if (!account) {
      throw notFound('Akun kas tidak ditemukan atau tidak aktif.');
    }

    const balanceAfter =
      input.type === 'IN'
        ? account.currentBalance + input.amount
        : account.currentBalance - input.amount;

    if (balanceAfter < 0) {
      throw conflict(
        ErrorCodes.INSUFFICIENT_BALANCE,
        `Saldo ${account.name} tidak mencukupi (saldo saat ini Rp ${account.currentBalance.toLocaleString('id-ID')}).`,
        { currentBalance: account.currentBalance, requestedAmount: input.amount },
      );
    }

    await ensurePeriodRow(tx, periodYear, periodMonth, account.currentBalance);

    const prevHash = (await repo.getLatestTransactionHash(tx)) ?? GENESIS_HASH;
    const txId = randomUUID();
    const referenceNo = input.referenceNo?.trim() || null;

    const recordHash = computeTransactionHash({
      id: txId,
      idempotencyKey,
      cashAccountId: account.id,
      categoryId: category.id,
      type: input.type,
      amount: input.amount,
      balanceAfter,
      transactionDate: input.transactionDate,
      periodYear,
      periodMonth,
      description: input.description,
      referenceNo,
      isReversal: false,
      reversalOfId: null,
      createdBy: actor.userId,
      createdAt: now,
      prevHash,
    });

    const created = await repo.insertTransaction(tx, {
      id: txId,
      idempotencyKey,
      requestFingerprint: fingerprint,
      cashAccountId: account.id,
      categoryId: category.id,
      type: input.type,
      amount: input.amount,
      balanceAfter,
      transactionDate: input.transactionDate,
      periodYear,
      periodMonth,
      description: input.description,
      referenceNo,
      status: 'POSTED',
      isReversal: false,
      reversalOfId: null,
      createdBy: actor.userId,
      createdAt: now,
      prevHash,
      recordHash,
    });

    await repo.updateCashAccountBalance(tx, account.id, balanceAfter, now);

    await writeAuditLog(tx, {
      actorId: actor.userId,
      actorRole: actor.role,
      action: 'TX_CREATE',
      entityType: 'transaction',
      entityId: created.id,
      ipAddress: meta.ipAddress,
      deviceInfo: meta.deviceName ?? meta.platform,
      afterData: {
        type: created.type,
        amount: created.amount,
        categoryId: created.categoryId,
        transactionDate: created.transactionDate,
        balanceAfter: created.balanceAfter,
        referenceNo: created.referenceNo,
      },
    });

    return { transaction: toTransactionSummaryDto(created), replayed: false };
  });
}

export async function voidTransaction(
  actor: AuthContextUser,
  transactionId: string,
  idempotencyKey: string,
  input: VoidTransactionInput,
  meta: ClientMetadata,
): Promise<{
  voidedTransactionId: string;
  reversalTransaction: ReturnType<typeof toTransactionSummaryDto>;
  replayed: boolean;
}> {
  const db = getDb();
  const fingerprint = sha256Hex(
    canonicalJson({
      op: 'VOID',
      transactionId,
      reason: input.reason,
    }),
  );

  const now = new Date(Date.now());

  return db.transaction(async (tx) => {
    const existingReversal = await repo.findTransactionByIdempotencyKey(tx, idempotencyKey);
    if (existingReversal) {
      if (existingReversal.requestFingerprint !== fingerprint) {
        throw conflict(
          ErrorCodes.IDEMPOTENCY_CONFLICT,
          'X-Idempotency-Key sudah pernah digunakan untuk aksi berbeda.',
        );
      }
      return {
        voidedTransactionId: transactionId,
        reversalTransaction: toTransactionSummaryDto(existingReversal),
        replayed: true,
      };
    }

    const original = await repo.lockTransactionForUpdate(tx, transactionId);
    if (!original) {
      throw notFound('Transaksi tidak ditemukan.');
    }
    if (original.isReversal) {
      throw badRequest('Transaksi jurnal koreksi (reversal) tidak dapat dibatalkan lagi.');
    }
    if (original.status === 'VOIDED') {
      throw conflict(ErrorCodes.ALREADY_VOIDED, 'Transaksi ini sudah pernah dibatalkan.');
    }

    await assertPeriodWritable(tx, original.periodYear, original.periodMonth, now);

    const account = await repo.lockCashAccountForUpdate(tx, original.cashAccountId);
    if (!account) {
      throw notFound('Akun kas terkait tidak ditemukan.');
    }

    const reversalType: TxType = original.type === 'IN' ? 'OUT' : 'IN';
    const balanceAfter =
      reversalType === 'IN'
        ? account.currentBalance + original.amount
        : account.currentBalance - original.amount;

    if (balanceAfter < 0) {
      throw conflict(
        ErrorCodes.INSUFFICIENT_BALANCE,
        `Pembatalan transaksi kas masuk ini gagal karena saldo ${account.name} tidak mencukupi.`,
        { currentBalance: account.currentBalance, reversalAmount: original.amount },
      );
    }

    await repo.markTransactionVoided(tx, original.id, input.reason, actor.userId, now);

    const prevHash = (await repo.getLatestTransactionHash(tx)) ?? GENESIS_HASH;
    const reversalId = randomUUID();
    const reversalDescription = `[KOREKSI/BATAL #${original.seqNo}] ${input.reason}`.slice(
      0,
      500,
    );

    const recordHash = computeTransactionHash({
      id: reversalId,
      idempotencyKey,
      cashAccountId: original.cashAccountId,
      categoryId: original.categoryId,
      type: reversalType,
      amount: original.amount,
      balanceAfter,
      transactionDate: original.transactionDate,
      periodYear: original.periodYear,
      periodMonth: original.periodMonth,
      description: reversalDescription,
      referenceNo: original.referenceNo,
      isReversal: true,
      reversalOfId: original.id,
      createdBy: actor.userId,
      createdAt: now,
      prevHash,
    });

    const reversal = await repo.insertTransaction(tx, {
      id: reversalId,
      idempotencyKey,
      requestFingerprint: fingerprint,
      cashAccountId: original.cashAccountId,
      categoryId: original.categoryId,
      type: reversalType,
      amount: original.amount,
      balanceAfter,
      transactionDate: original.transactionDate,
      periodYear: original.periodYear,
      periodMonth: original.periodMonth,
      description: reversalDescription,
      referenceNo: original.referenceNo,
      status: 'POSTED',
      isReversal: true,
      reversalOfId: original.id,
      createdBy: actor.userId,
      createdAt: now,
      prevHash,
      recordHash,
    });

    await repo.updateCashAccountBalance(tx, account.id, balanceAfter, now);

    await writeAuditLog(tx, {
      actorId: actor.userId,
      actorRole: actor.role,
      action: 'TX_VOID',
      entityType: 'transaction',
      entityId: original.id,
      ipAddress: meta.ipAddress,
      deviceInfo: meta.deviceName ?? meta.platform,
      beforeData: {
        status: 'POSTED',
        amount: original.amount,
        type: original.type,
      },
      afterData: {
        status: 'VOIDED',
        voidReason: input.reason,
        reversalTransactionId: reversal.id,
        balanceAfter,
      },
    });

    return {
      voidedTransactionId: original.id,
      reversalTransaction: toTransactionSummaryDto(reversal),
      replayed: false,
    };
  });
}
