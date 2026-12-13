import { and, asc, eq, sql } from 'drizzle-orm';
import type { DbExecutor } from '../../db/client.js';
import type { TxType } from '../../db/schema/enums.js';
import { categories, type CategoryRow } from '../../db/schema/ledger.js';

export async function listCategories(
  db: DbExecutor,
  filter: { type?: TxType; includeInactive: boolean },
): Promise<CategoryRow[]> {
  const conditions = [];
  if (filter.type) {
    conditions.push(eq(categories.type, filter.type));
  }
  if (!filter.includeInactive) {
    conditions.push(eq(categories.isActive, true));
  }

  return db
    .select()
    .from(categories)
    .where(conditions.length > 0 ? and(...conditions) : undefined)
    .orderBy(asc(categories.type), asc(categories.name));
}

export async function findCategoryById(
  db: DbExecutor,
  id: string,
): Promise<CategoryRow | null> {
  const rows = await db.select().from(categories).where(eq(categories.id, id)).limit(1);
  return rows[0] ?? null;
}

export async function findCategoryByNameAndType(
  db: DbExecutor,
  name: string,
  type: TxType,
): Promise<CategoryRow | null> {
  const rows = await db
    .select()
    .from(categories)
    .where(and(eq(sql`lower(${categories.name})`, name.toLowerCase()), eq(categories.type, type)))
    .limit(1);
  return rows[0] ?? null;
}

export async function insertCategory(
  db: DbExecutor,
  input: { name: string; type: TxType; createdBy: string },
): Promise<CategoryRow> {
  const rows = await db
    .insert(categories)
    .values({
      name: input.name,
      type: input.type,
      isActive: true,
      createdBy: input.createdBy,
    })
    .returning();
  const created = rows[0];
  if (!created) {
    throw new Error('Gagal membuat kategori.');
  }
  return created;
}

export async function updateCategory(
  db: DbExecutor,
  id: string,
  patch: Partial<Pick<CategoryRow, 'name' | 'isActive'>>,
  now: Date,
): Promise<CategoryRow | null> {
  const rows = await db
    .update(categories)
    .set({ ...patch, updatedAt: now })
    .where(eq(categories.id, id))
    .returning();
  return rows[0] ?? null;
}
