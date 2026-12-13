import { writeAuditLog } from '../../core/audit/audit-writer.js';
import { conflict, notFound } from '../../core/errors/app-error.js';
import { ErrorCodes } from '../../core/errors/error-codes.js';
import type { AuthContextUser, ClientMetadata } from '../../core/types.js';
import { getDb } from '../../db/client.js';
import type { CategoryRow } from '../../db/schema/ledger.js';
import * as repo from './categories.repository.js';
import type {
  CreateCategoryInput,
  ListCategoriesQuery,
  UpdateCategoryInput,
} from './categories.schema.js';

function toDto(row: CategoryRow) {
  return {
    id: row.id,
    name: row.name,
    type: row.type,
    isActive: row.isActive,
    createdAt: row.createdAt.toISOString(),
    updatedAt: row.updatedAt.toISOString(),
  };
}

export async function listCategories(query: ListCategoriesQuery) {
  const rows = await repo.listCategories(getDb(), {
    type: query.type,
    includeInactive: query.includeInactive,
  });
  return rows.map(toDto);
}

export async function createCategory(
  actor: AuthContextUser,
  input: CreateCategoryInput,
  meta: ClientMetadata,
) {
  const db = getDb();
  const dup = await repo.findCategoryByNameAndType(db, input.name, input.type);
  if (dup) {
    throw conflict(
      ErrorCodes.DUPLICATE_RESOURCE,
      `Kategori '${input.name}' untuk tipe ${input.type} sudah ada.`,
    );
  }

  const created = await db.transaction(async (tx) => {
    const row = await repo.insertCategory(tx, {
      name: input.name,
      type: input.type,
      createdBy: actor.userId,
    });
    await writeAuditLog(tx, {
      actorId: actor.userId,
      actorRole: actor.role,
      action: 'CATEGORY_CREATE',
      entityType: 'category',
      entityId: row.id,
      ipAddress: meta.ipAddress,
      deviceInfo: meta.deviceName ?? meta.platform,
      afterData: { name: row.name, type: row.type },
    });
    return row;
  });

  return toDto(created);
}

export async function updateCategory(
  actor: AuthContextUser,
  id: string,
  input: UpdateCategoryInput,
  meta: ClientMetadata,
) {
  const db = getDb();
  const existing = await repo.findCategoryById(db, id);
  if (!existing) {
    throw notFound('Kategori tidak ditemukan.');
  }

  if (input.name && input.name.toLowerCase() !== existing.name.toLowerCase()) {
    const dup = await repo.findCategoryByNameAndType(db, input.name, existing.type);
    if (dup && dup.id !== existing.id) {
      throw conflict(
        ErrorCodes.DUPLICATE_RESOURCE,
        `Kategori '${input.name}' untuk tipe ${existing.type} sudah ada.`,
      );
    }
  }

  const now = new Date();
  const updated = await db.transaction(async (tx) => {
    const row = await repo.updateCategory(tx, id, input, now);
    if (!row) {
      throw notFound('Kategori tidak ditemukan.');
    }
    await writeAuditLog(tx, {
      actorId: actor.userId,
      actorRole: actor.role,
      action: 'CATEGORY_UPDATE',
      entityType: 'category',
      entityId: row.id,
      ipAddress: meta.ipAddress,
      deviceInfo: meta.deviceName ?? meta.platform,
      beforeData: { name: existing.name, isActive: existing.isActive },
      afterData: { name: row.name, isActive: row.isActive },
    });
    return row;
  });

  return toDto(updated);
}
