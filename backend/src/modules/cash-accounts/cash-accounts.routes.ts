import { Hono } from 'hono';
import { requireAuth, requirePasswordChanged } from '../../core/middleware/auth.js';
import type { AppVariables } from '../../core/types.js';
import { ok } from '../../core/utils/response.js';
import { getDb } from '../../db/client.js';
import { listActiveCashAccounts } from './cash-accounts.repository.js';

export const cashAccountsRoutes = new Hono<{ Variables: AppVariables }>();

cashAccountsRoutes.use('*', requireAuth, requirePasswordChanged);

cashAccountsRoutes.get('/', async (c) => {
  const rows = await listActiveCashAccounts(getDb());
  return ok(
    c,
    rows.map((row) => ({
      id: row.id,
      code: row.code,
      name: row.name,
      currentBalance: row.currentBalance,
      isActive: row.isActive,
      updatedAt: row.updatedAt.toISOString(),
    })),
  );
});
