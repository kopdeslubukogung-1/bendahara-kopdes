import { createHash } from 'node:crypto';

export const GENESIS_HASH = '0'.repeat(64);

export function sha256Hex(input: string): string {
  return createHash('sha256').update(input, 'utf8').digest('hex');
}

export function canonicalJson(value: unknown): string {
  if (value === null || value === undefined) {
    return 'null';
  }
  if (typeof value !== 'object') {
    return JSON.stringify(value);
  }
  if (Array.isArray(value)) {
    return `[${value.map((item) => canonicalJson(item)).join(',')}]`;
  }

  const record = value as Record<string, unknown>;
  const keys = Object.keys(record).sort();
  const pairs = keys
    .filter((key) => record[key] !== undefined)
    .map((key) => `${JSON.stringify(key)}:${canonicalJson(record[key])}`);
  return `{${pairs.join(',')}}`;
}

export interface TransactionHashInput {
  id: string;
  idempotencyKey: string;
  cashAccountId: string;
  categoryId: string;
  type: string;
  amount: number;
  balanceAfter: number;
  transactionDate: string;
  periodYear: number;
  periodMonth: number;
  description: string;
  referenceNo: string | null;
  isReversal: boolean;
  reversalOfId: string | null;
  createdBy: string;
  createdAt: Date;
  prevHash: string;
}

export function computeTransactionHash(input: TransactionHashInput): string {
  const payload = [
    input.id,
    input.idempotencyKey,
    input.cashAccountId,
    input.categoryId,
    input.type,
    String(input.amount),
    String(input.balanceAfter),
    input.transactionDate,
    String(input.periodYear),
    String(input.periodMonth),
    input.description,
    input.referenceNo ?? '',
    input.isReversal ? '1' : '0',
    input.reversalOfId ?? '',
    input.createdBy,
    input.createdAt.toISOString(),
    input.prevHash,
  ].join('|');

  return sha256Hex(payload);
}

export interface AuditLogHashInput {
  id: string;
  actorId: string | null;
  actorRole: string | null;
  action: string;
  entityType: string;
  entityId: string | null;
  ipAddress: string | null;
  deviceInfo: string | null;
  beforeData: Record<string, unknown> | null;
  afterData: Record<string, unknown> | null;
  createdAt: Date;
  prevHash: string;
}

export function computeAuditLogHash(input: AuditLogHashInput): string {
  const payload = [
    input.id,
    input.actorId ?? '',
    input.actorRole ?? '',
    input.action,
    input.entityType,
    input.entityId ?? '',
    input.ipAddress ?? '',
    input.deviceInfo ?? '',
    canonicalJson(input.beforeData),
    canonicalJson(input.afterData),
    input.createdAt.toISOString(),
    input.prevHash,
  ].join('|');

  return sha256Hex(payload);
}

export interface ChainRow {
  seqNo: number;
  prevHash: string;
  recordHash: string;
}

export interface ChainVerificationResult {
  valid: boolean;
  checkedCount: number;
  firstBrokenSeqNo: number | null;
}

export function verifyHashChain<T extends ChainRow>(
  rows: readonly T[],
  computeRecordHash: (row: T) => string,
): ChainVerificationResult {
  let expectedPrevHash = GENESIS_HASH;

  for (const row of rows) {
    if (row.prevHash !== expectedPrevHash) {
      return {
        valid: false,
        checkedCount: rows.length,
        firstBrokenSeqNo: row.seqNo,
      };
    }

    const expectedRecordHash = computeRecordHash(row);
    if (row.recordHash !== expectedRecordHash) {
      return {
        valid: false,
        checkedCount: rows.length,
        firstBrokenSeqNo: row.seqNo,
      };
    }

    expectedPrevHash = row.recordHash;
  }

  return {
    valid: true,
    checkedCount: rows.length,
    firstBrokenSeqNo: null,
  };
}
