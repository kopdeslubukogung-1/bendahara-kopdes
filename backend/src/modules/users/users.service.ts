import { writeAuditLog } from '../../core/audit/audit-writer.js';
import { hashSecret } from '../../core/crypto/argon2.js';
import { badRequest, conflict, notFound } from '../../core/errors/app-error.js';
import { ErrorCodes } from '../../core/errors/error-codes.js';
import type { AuthContextUser, ClientMetadata } from '../../core/types.js';
import { parsePagination } from '../../core/utils/response.js';
import { getDb } from '../../db/client.js';
import type { UserRow } from '../../db/schema/users.js';
import * as repo from './users.repository.js';
import type {
  CreateUserInput,
  ListUsersQuery,
  ResetPasswordInput,
  UpdateUserInput,
} from './users.schema.js';

function toUserDto(row: UserRow) {
  return {
    id: row.id,
    username: row.username,
    fullName: row.fullName,
    role: row.role,
    isActive: row.isActive,
    mustChangePassword: row.mustChangePassword,
    hasPin: row.pinHash !== null,
    lockedUntil: row.lockedUntil ? row.lockedUntil.toISOString() : null,
    createdAt: row.createdAt.toISOString(),
    updatedAt: row.updatedAt.toISOString(),
  };
}

export async function listUsers(query: ListUsersQuery) {
  const db = getDb();
  const { page, limit, offset } = parsePagination(query.page, query.limit);
  const { rows, total } = await repo.listUsers(db, {
    role: query.role,
    isActive: query.isActive,
    search: query.search,
    limit,
    offset,
  });

  return {
    items: rows.map(toUserDto),
    meta: { page, limit, total },
  };
}

export async function createUser(
  actor: AuthContextUser,
  input: CreateUserInput,
  meta: ClientMetadata,
) {
  const db = getDb();
  const existing = await repo.findUserByUsername(db, input.username);
  if (existing) {
    throw conflict(
      ErrorCodes.DUPLICATE_RESOURCE,
      `Username '${input.username}' sudah digunakan.`,
    );
  }

  const passwordHash = await hashSecret(input.temporaryPassword);

  const created = await db.transaction(async (tx) => {
    const user = await repo.insertUser(tx, {
      username: input.username,
      fullName: input.fullName,
      role: input.role,
      passwordHash,
      mustChangePassword: true,
      isActive: true,
    });

    await writeAuditLog(tx, {
      actorId: actor.userId,
      actorRole: actor.role,
      action: 'USER_CREATE',
      entityType: 'user',
      entityId: user.id,
      ipAddress: meta.ipAddress,
      deviceInfo: meta.deviceName ?? meta.platform,
      afterData: {
        username: user.username,
        fullName: user.fullName,
        role: user.role,
      },
    });

    return user;
  });

  return toUserDto(created);
}

export async function updateUser(
  actor: AuthContextUser,
  targetUserId: string,
  input: UpdateUserInput,
  meta: ClientMetadata,
) {
  const db = getDb();
  const target = await repo.findUserById(db, targetUserId);
  if (!target) {
    throw notFound('User tidak ditemukan.');
  }

  if (target.id === actor.userId) {
    if (input.isActive === false) {
      throw badRequest('Master tidak dapat menonaktifkan akun dirinya sendiri.');
    }
    if (input.role !== undefined && input.role !== 'MASTER') {
      throw badRequest('Master tidak dapat menurunkan role dirinya sendiri.');
    }
  }

  const now = new Date();
  const updated = await db.transaction(async (tx) => {
    const row = await repo.updateUser(tx, target.id, input, now);
    if (!row) {
      throw notFound('User tidak ditemukan.');
    }

    if (input.isActive === false || (input.role !== undefined && input.role !== target.role)) {
      await repo.revokeAllSessionsForUser(tx, target.id, now);
    }

    await writeAuditLog(tx, {
      actorId: actor.userId,
      actorRole: actor.role,
      action: 'USER_UPDATE',
      entityType: 'user',
      entityId: target.id,
      ipAddress: meta.ipAddress,
      deviceInfo: meta.deviceName ?? meta.platform,
      beforeData: {
        fullName: target.fullName,
        role: target.role,
        isActive: target.isActive,
      },
      afterData: {
        fullName: row.fullName,
        role: row.role,
        isActive: row.isActive,
      },
    });

    return row;
  });

  return toUserDto(updated);
}

export async function resetUserPassword(
  actor: AuthContextUser,
  targetUserId: string,
  input: ResetPasswordInput,
  meta: ClientMetadata,
): Promise<void> {
  const db = getDb();
  const target = await repo.findUserById(db, targetUserId);
  if (!target) {
    throw notFound('User tidak ditemukan.');
  }

  const passwordHash = await hashSecret(input.temporaryPassword);
  const now = new Date();

  await db.transaction(async (tx) => {
    await repo.resetUserPassword(tx, target.id, passwordHash, now);
    const revokedCount = await repo.revokeAllSessionsForUser(tx, target.id, now);
    await writeAuditLog(tx, {
      actorId: actor.userId,
      actorRole: actor.role,
      action: 'USER_RESET_PASSWORD',
      entityType: 'user',
      entityId: target.id,
      ipAddress: meta.ipAddress,
      deviceInfo: meta.deviceName ?? meta.platform,
      afterData: { username: target.username, revokedSessions: revokedCount },
    });
  });
}

export async function resetUserPin(
  actor: AuthContextUser,
  targetUserId: string,
  meta: ClientMetadata,
): Promise<void> {
  const db = getDb();
  const target = await repo.findUserById(db, targetUserId);
  if (!target) {
    throw notFound('User tidak ditemukan.');
  }

  const now = new Date();
  await db.transaction(async (tx) => {
    await repo.resetUserPin(tx, target.id, now);
    await writeAuditLog(tx, {
      actorId: actor.userId,
      actorRole: actor.role,
      action: 'USER_RESET_PIN',
      entityType: 'user',
      entityId: target.id,
      ipAddress: meta.ipAddress,
      deviceInfo: meta.deviceName ?? meta.platform,
      afterData: { username: target.username },
    });
  });
}

export async function revokeUserSessions(
  actor: AuthContextUser,
  targetUserId: string,
  meta: ClientMetadata,
): Promise<{ revokedCount: number }> {
  const db = getDb();
  const target = await repo.findUserById(db, targetUserId);
  if (!target) {
    throw notFound('User tidak ditemukan.');
  }

  const now = new Date();
  const revokedCount = await db.transaction(async (tx) => {
    const countRevoked = await repo.revokeAllSessionsForUser(tx, target.id, now);
    await writeAuditLog(tx, {
      actorId: actor.userId,
      actorRole: actor.role,
      action: 'USER_REVOKE_SESSIONS',
      entityType: 'user',
      entityId: target.id,
      ipAddress: meta.ipAddress,
      deviceInfo: meta.deviceName ?? meta.platform,
      afterData: { username: target.username, revokedSessions: countRevoked },
    });
    return countRevoked;
  });

  return { revokedCount };
}
