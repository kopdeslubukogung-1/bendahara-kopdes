import { Hono } from 'hono';
import { z } from 'zod';
import { badRequest } from '../../core/errors/app-error.js';
import { requireAuth, requirePasswordChanged } from '../../core/middleware/auth.js';
import { requireTransactionPin } from '../../core/middleware/pin-guard.js';
import { requireRoles } from '../../core/middleware/rbac.js';
import type { AppVariables } from '../../core/types.js';
import { ok } from '../../core/utils/response.js';
import {
  createTransactionSchema,
  listTransactionsQuerySchema,
  voidTransactionSchema,
} from './transactions.schema.js';
import * as txService from './transactions.service.js';

const uuidSchema = z.uuid('Nilai UUID tidak valid.');

function readRequiredIdempotencyKey(raw: string | undefined): string {
  const parsed = uuidSchema.safeParse(raw?.trim());
  if (!parsed.success) {
    throw badRequest('Header X-Idempotency-Key wajib diisi dengan UUID v4 yang valid.');
  }
  return parsed.data;
}

export const transactionsRoutes = new Hono<{ Variables: AppVariables }>();

transactionsRoutes.use('*', requireAuth, requirePasswordChanged);

transactionsRoutes.get('/', async (c) => {
  const query = listTransactionsQuerySchema.parse(c.req.query());
  const { items, meta } = await txService.listTransactions(query);
  return ok(c, items, 200, meta);
});

transactionsRoutes.get('/:id', async (c) => {
  const id = uuidSchema.parse(c.req.param('id'));
  const data = await txService.getTransactionDetail(id);
  return ok(c, data);
});

transactionsRoutes.post(
  '/',
  requireRoles('BENDAHARA'),
  requireTransactionPin,
  async (c) => {
    const idempotencyKey = readRequiredIdempotencyKey(c.req.header('x-idempotency-key'));
    const body = createTransactionSchema.parse(await c.req.json());
    const result = await txService.createTransaction(
      c.get('auth'),
      idempotencyKey,
      body,
      c.get('clientMeta'),
    );
    return ok(c, result.transaction, result.replayed ? 200 : 201);
  },
);

transactionsRoutes.post(
  '/:id/void',
  requireRoles('BENDAHARA'),
  requireTransactionPin,
  async (c) => {
    const id = uuidSchema.parse(c.req.param('id'));
    const idempotencyKey = readRequiredIdempotencyKey(c.req.header('x-idempotency-key'));
    const body = voidTransactionSchema.parse(await c.req.json());
    const result = await txService.voidTransaction(
      c.get('auth'),
      id,
      idempotencyKey,
      body,
      c.get('clientMeta'),
    );
    return ok(c, result, result.replayed ? 200 : 201);
  },
);
