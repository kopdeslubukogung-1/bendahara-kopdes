import { Hono } from 'hono';
import { z } from 'zod';
import { requireAuth, requirePasswordChanged } from '../../core/middleware/auth.js';
import { requireTransactionPin } from '../../core/middleware/pin-guard.js';
import { requireRoles } from '../../core/middleware/rbac.js';
import type { AppVariables } from '../../core/types.js';
import { ok } from '../../core/utils/response.js';
import {
  createUserSchema,
  listUsersQuerySchema,
  resetPasswordSchema,
  updateUserSchema,
} from './users.schema.js';
import * as usersService from './users.service.js';

export const usersRoutes = new Hono<{ Variables: AppVariables }>();

usersRoutes.use('*', requireAuth, requirePasswordChanged, requireRoles('MASTER'));

usersRoutes.get('/', async (c) => {
  const query = listUsersQuerySchema.parse(c.req.query());
  const { items, meta } = await usersService.listUsers(query);
  return ok(c, items, 200, meta);
});

usersRoutes.post('/', requireTransactionPin, async (c) => {
  const body = createUserSchema.parse(await c.req.json());
  const data = await usersService.createUser(c.get('auth'), body, c.get('clientMeta'));
  return ok(c, data, 201);
});

usersRoutes.patch('/:id', requireTransactionPin, async (c) => {
  const id = z.uuid('ID user tidak valid.').parse(c.req.param('id'));
  const body = updateUserSchema.parse(await c.req.json());
  const data = await usersService.updateUser(c.get('auth'), id, body, c.get('clientMeta'));
  return ok(c, data);
});

usersRoutes.post('/:id/reset-password', requireTransactionPin, async (c) => {
  const id = z.uuid('ID user tidak valid.').parse(c.req.param('id'));
  const body = resetPasswordSchema.parse(await c.req.json());
  await usersService.resetUserPassword(c.get('auth'), id, body, c.get('clientMeta'));
  return ok(c, { passwordReset: true });
});

usersRoutes.post('/:id/reset-pin', requireTransactionPin, async (c) => {
  const id = z.uuid('ID user tidak valid.').parse(c.req.param('id'));
  await usersService.resetUserPin(c.get('auth'), id, c.get('clientMeta'));
  return ok(c, { pinReset: true });
});

usersRoutes.post('/:id/revoke-sessions', requireTransactionPin, async (c) => {
  const id = z.uuid('ID user tidak valid.').parse(c.req.param('id'));
  const data = await usersService.revokeUserSessions(c.get('auth'), id, c.get('clientMeta'));
  return ok(c, data);
});
