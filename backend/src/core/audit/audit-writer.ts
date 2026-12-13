import { randomUUID } from 'node:crypto';
import { desc, sql } from 'drizzle-orm';
import type { DbExecutor } from '../../db/client.js';
import { auditLogs } from '../../db/schema/audit.js';
import type { UserRole } from '../../db/schema/enums.js';
import { GENESIS_HASH, computeAuditLogHash } from '../crypto/hash-chain.js';

const AUDIT_CHAIN_ADVISORY_LOCK_KEY = 900102;

export interface AuditLogWriteInput {
  actorId: string | null;
  actorRole: UserRole | null;
  action: string;
  entityType: string;
  entityId?: string | null;
  ipAddress?: string | null;
  deviceInfo?: string | null;
  beforeData?: Record<string, unknown> | null;
  afterData?: Record<string, unknown> | null;
}

export async function writeAuditLog(
  executor: DbExecutor,
  input: AuditLogWriteInput,
): Promise<void> {
  // Serialize hash-chain writes within PostgreSQL transaction
  await executor.execute(sql`SELECT pg_advisory_xact_lock(${AUDIT_CHAIN_ADVISORY_LOCK_KEY})`);

  const latest = await executor
    .select({ recordHash: auditLogs.recordHash })
    .from(auditLogs)
    .orderBy(desc(auditLogs.seqNo))
    .limit(1);

  const prevHash = latest[0]?.recordHash ?? GENESIS_HASH;
  const id = randomUUID();
  const createdAt = new Date(Date.now());

  const recordHash = computeAuditLogHash({
    id,
    actorId: input.actorId,
    actorRole: input.actorRole,
    action: input.action,
    entityType: input.entityType,
    entityId: input.entityId ?? null,
    ipAddress: input.ipAddress ?? null,
    deviceInfo: input.deviceInfo ?? null,
    beforeData: input.beforeData ?? null,
    afterData: input.afterData ?? null,
    createdAt,
    prevHash,
  });

  await executor.insert(auditLogs).values({
    id,
    actorId: input.actorId,
    actorRole: input.actorRole,
    action: input.action,
    entityType: input.entityType,
    entityId: input.entityId ?? null,
    ipAddress: input.ipAddress ?? null,
    deviceInfo: input.deviceInfo ?? null,
    beforeData: input.beforeData ?? null,
    afterData: input.afterData ?? null,
    createdAt,
    prevHash,
    recordHash,
  });
}
