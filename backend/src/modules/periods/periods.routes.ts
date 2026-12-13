import { Hono } from 'hono';
import { z } from 'zod';
import { requireAuth, requirePasswordChanged } from '../../core/middleware/auth.js';
import { requireTransactionPin } from '../../core/middleware/pin-guard.js';
import { requireRoles } from '../../core/middleware/rbac.js';
import type { AppVariables } from '../../core/types.js';
import { ok } from '../../core/utils/response.js';
import {
  approveUnlockRequestSchema,
  createUnlockRequestSchema,
  listPeriodsQuerySchema,
  listUnlockRequestsQuerySchema,
  rejectUnlockRequestSchema,
  yearMonthParamsSchema,
} from './periods.schema.js';
import * as periodsService from './periods.service.js';

export const periodsRoutes = new Hono<{ Variables: AppVariables }>();

periodsRoutes.use('*', requireAuth, requirePasswordChanged);

periodsRoutes.get('/', async (c) => {
  const query = listPeriodsQuerySchema.parse(c.req.query());
  const data = await periodsService.listPeriods(query.year);
  return ok(c, data);
});

periodsRoutes.get(
  '/unlock-requests',
  requireRoles('MASTER', 'BENDAHARA', 'PENGAWAS'),
  async (c) => {
    const query = listUnlockRequestsQuerySchema.parse(c.req.query());
    const data = await periodsService.listUnlockRequests(query.status);
    return ok(c, data);
  },
);

periodsRoutes.post(
  '/unlock-requests/:id/approve',
  requireRoles('MASTER'),
  requireTransactionPin,
  async (c) => {
    const id = z.uuid('ID permintaan tidak valid.').parse(c.req.param('id'));
    const body = approveUnlockRequestSchema.parse(await c.req.json().catch(() => ({})));
    const data = await periodsService.approveUnlockRequest(
      c.get('auth'),
      id,
      body,
      c.get('clientMeta'),
    );
    return ok(c, data);
  },
);

periodsRoutes.post(
  '/unlock-requests/:id/reject',
  requireRoles('MASTER'),
  requireTransactionPin,
  async (c) => {
    const id = z.uuid('ID permintaan tidak valid.').parse(c.req.param('id'));
    const body = rejectUnlockRequestSchema.parse(await c.req.json());
    const data = await periodsService.rejectUnlockRequest(
      c.get('auth'),
      id,
      body,
      c.get('clientMeta'),
    );
    return ok(c, data);
  },
);

periodsRoutes.post(
  '/:year/:month/lock',
  requireRoles('BENDAHARA'),
  requireTransactionPin,
  async (c) => {
    const params = yearMonthParamsSchema.parse({
      year: c.req.param('year'),
      month: c.req.param('month'),
    });
    const data = await periodsService.lockPeriod(
      c.get('auth'),
      params.year,
      params.month,
      c.get('clientMeta'),
    );
    return ok(c, data);
  },
);

periodsRoutes.post(
  '/:year/:month/unlock-requests',
  requireRoles('BENDAHARA'),
  requireTransactionPin,
  async (c) => {
    const params = yearMonthParamsSchema.parse({
      year: c.req.param('year'),
      month: c.req.param('month'),
    });
    const body = createUnlockRequestSchema.parse(await c.req.json());
    const data = await periodsService.requestUnlock(
      c.get('auth'),
      params.year,
      params.month,
      body,
      c.get('clientMeta'),
    );
    return ok(c, data, 201);
  },
);
