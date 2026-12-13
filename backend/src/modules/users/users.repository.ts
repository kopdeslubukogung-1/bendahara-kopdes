import { and, count, desc, eq, ilike, isNull, or } from 'drizzle-orm';
import type { DbExecutor } from '../../db/client.js';
import type { UserRole } from '../../db/schema/enums.js';
import { sessions, users, type NewUserRow, type UserRow } from '../../db/schema/users.js';

export interface ListUsersFilter {
  role?: UserRole;
  isActive?: boolean;
  search?: string;
  limit: number;
  offset: number;
}

export async function listUsers(
  db: DbExecutor,
  filter: ListUsersFilter,
): Promise<{ rows: UserRow[]; total: number }> {
  const conditions = [];
  if (filter.role !== undefined) {
    conditions.push(eq(users.role, filter.role));
  }
  if (filter.isActive !== undefined) {
    conditions.push(eq(users.isActive, filter.isActive));
  }
  if (filter.search) {
    const pattern = `%${filter.search}%`;
    conditions.push(or(ilike(users.username, pattern), ilike(users.fullName, pattern)));
  }

  const whereClause = conditions.length > 0 ? and(...conditions) : undefined;

  const [rows, totalRows] = await Promise.all([
    db
      .select()
      .from(users)
      .where(whereClause)
      .orderBy(desc(users.createdAt))
      .limit(filter.limit)
      .offset(filter.offset),
    db.select({ total: count() }).from(users).where(whereClause),
  ]);

  return { rows, total: Number(totalRows[0]?.total ?? 0) };
}

export async function findUserById(db: DbExecutor, id: string): Promise<UserRow | null> {
  const rows = await db.select().from(users).where(eq(users.id, id)).limit(1);
  return rows[0] ?? null;
}

export async function findUserByUsername(
  db: DbExecutor,
  username: string,
): Promise<UserRow | null> {
  const rows = await db.select().from(users).where(eq(users.username, username)).limit(1);
  return rows[0] ?? null;
}

export async function insertUser(db: DbExecutor, values: NewUserRow): Promise<UserRow> {
  const rows = await db.insert(users).values(values).returning();
  const created = rows[0];
  if (!created) {
    throw new Error('Gagal menyimpan user baru.');
  }
  return created;
}

export async function updateUser(
  db: DbExecutor,
  id: string,
  patch: Partial<Pick<UserRow, 'fullName' | 'role' | 'isActive'>>,
  now: Date,
): Promise<UserRow | null> {
  const rows = await db
    .update(users)
    .set({ ...patch, updatedAt: now })
    .where(eq(users.id, id))
    .returning();
  return rows[0] ?? null;
}

export async function resetUserPassword(
  db: DbExecutor,
  id: string,
  passwordHash: string,
  now: Date,
): Promise<void> {
  await db
    .update(users)
    .set({
      passwordHash,
      mustChangePassword: true,
      failedLoginCount: 0,
      lockedUntil: null,
      updatedAt: now,
    })
    .where(eq(users.id, id));
}

export async function resetUserPin(db: DbExecutor, id: string, now: Date): Promise<void> {
  await db
    .update(users)
    .set({
      pinHash: null,
      failedPinCount: 0,
      pinLockedUntil: null,
      updatedAt: now,
    })
    .where(eq(users.id, id));
}

export async function revokeAllSessionsForUser(
  db: DbExecutor,
  userId: string,
  now: Date,
): Promise<number> {
  const rows = await db
    .update(sessions)
    .set({ revokedAt: now })
    .where(and(eq(sessions.userId, userId), isNull(sessions.revokedAt)))
    .returning({ id: sessions.id });
  return rows.length;
}
