import { and, desc, eq, gt, isNull, ne } from 'drizzle-orm';
import type { DbExecutor } from '../../db/client.js';
import {
  sessions,
  users,
  type NewSessionRow,
  type SessionRow,
  type UserRow,
} from '../../db/schema/users.js';

export async function findUserByUsername(
  db: DbExecutor,
  username: string,
): Promise<UserRow | null> {
  const rows = await db
    .select()
    .from(users)
    .where(eq(users.username, username))
    .limit(1);
  return rows[0] ?? null;
}

export async function findUserById(db: DbExecutor, userId: string): Promise<UserRow | null> {
  const rows = await db.select().from(users).where(eq(users.id, userId)).limit(1);
  return rows[0] ?? null;
}

export async function updateLoginFailure(
  db: DbExecutor,
  userId: string,
  failedLoginCount: number,
  lockedUntil: Date | null,
  now: Date,
): Promise<void> {
  await db
    .update(users)
    .set({ failedLoginCount, lockedUntil, updatedAt: now })
    .where(eq(users.id, userId));
}

export async function resetLoginFailure(
  db: DbExecutor,
  userId: string,
  now: Date,
): Promise<void> {
  await db
    .update(users)
    .set({ failedLoginCount: 0, lockedUntil: null, updatedAt: now })
    .where(eq(users.id, userId));
}

export async function createSession(
  db: DbExecutor,
  values: NewSessionRow,
): Promise<SessionRow> {
  const rows = await db.insert(sessions).values(values).returning();
  const created = rows[0];
  if (!created) {
    throw new Error('Gagal membuat sesi baru.');
  }
  return created;
}

export async function findSessionByRefreshHash(
  db: DbExecutor,
  refreshTokenHash: string,
): Promise<SessionRow | null> {
  const rows = await db
    .select()
    .from(sessions)
    .where(eq(sessions.refreshTokenHash, refreshTokenHash))
    .limit(1);
  return rows[0] ?? null;
}

export async function revokeSessionById(
  db: DbExecutor,
  sessionId: string,
  userId: string,
  now: Date,
): Promise<boolean> {
  const rows = await db
    .update(sessions)
    .set({ revokedAt: now })
    .where(
      and(
        eq(sessions.id, sessionId),
        eq(sessions.userId, userId),
        isNull(sessions.revokedAt),
      ),
    )
    .returning({ id: sessions.id });
  return rows.length > 0;
}

export async function revokeSessionFamily(
  db: DbExecutor,
  tokenFamilyId: string,
  now: Date,
): Promise<void> {
  await db
    .update(sessions)
    .set({ revokedAt: now })
    .where(and(eq(sessions.tokenFamilyId, tokenFamilyId), isNull(sessions.revokedAt)));
}

export async function revokeAllUserSessions(
  db: DbExecutor,
  userId: string,
  now: Date,
  exceptSessionId?: string,
): Promise<void> {
  const conditions = [eq(sessions.userId, userId), isNull(sessions.revokedAt)];
  if (exceptSessionId) {
    conditions.push(ne(sessions.id, exceptSessionId));
  }
  await db
    .update(sessions)
    .set({ revokedAt: now })
    .where(and(...conditions));
}

export async function listActiveUserSessions(
  db: DbExecutor,
  userId: string,
  now: Date,
): Promise<SessionRow[]> {
  return db
    .select()
    .from(sessions)
    .where(
      and(
        eq(sessions.userId, userId),
        isNull(sessions.revokedAt),
        gt(sessions.expiresAt, now),
      ),
    )
    .orderBy(desc(sessions.lastUsedAt));
}

export async function updateUserPassword(
  db: DbExecutor,
  userId: string,
  passwordHash: string,
  now: Date,
): Promise<void> {
  await db
    .update(users)
    .set({
      passwordHash,
      mustChangePassword: false,
      updatedAt: now,
    })
    .where(eq(users.id, userId));
}

export async function updateUserPin(
  db: DbExecutor,
  userId: string,
  pinHash: string,
  now: Date,
): Promise<void> {
  await db
    .update(users)
    .set({
      pinHash,
      failedPinCount: 0,
      pinLockedUntil: null,
      updatedAt: now,
    })
    .where(eq(users.id, userId));
}
