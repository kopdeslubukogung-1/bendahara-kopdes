import { Hono } from 'hono';
import { requireAuth, requirePasswordChanged } from '../../core/middleware/auth.js';
import type { AppVariables } from '../../core/types.js';
import { ok } from '../../core/utils/response.js';
import { ledgerReportQuerySchema } from './reports.schema.js';
import * as reportsService from './reports.service.js';

export const reportsRoutes = new Hono<{ Variables: AppVariables }>();

reportsRoutes.use('*', requireAuth, requirePasswordChanged);

reportsRoutes.get('/summary', async (c) => {
  const data = await reportsService.getDashboardSummary();
  return ok(c, data);
});

reportsRoutes.get('/ledger', async (c) => {
  const query = ledgerReportQuerySchema.parse(c.req.query());
  const data = await reportsService.getMonthlyLedgerReport(query.year, query.month);
  return ok(c, data);
});
