import { asc, eq } from 'drizzle-orm';
import type { DbExecutor } from '../../db/client.js';
import { cashAccounts, type CashAccountRow } from '../../db/schema/ledger.js';

export async function listActiveCashAccounts(db: DbExecutor): Promise<CashAccountRow[]> {
  return db
    .select()
    .from(cashAccounts)
    .where(eq(cashAccounts.isActive, true))
    .orderBy(asc(cashAccounts.code));
}

export async function findDefaultCashAccount(db: DbExecutor): Promise<CashAccountRow | null> {
  const rows = await db
    .select()
    .from(cashAccounts)
    .where(eq(cashAccounts.code, 'KAS_TUNAI'))
    .limit(1);
  return rows[0] ?? null;
}
