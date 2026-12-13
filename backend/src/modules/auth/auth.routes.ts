import { Hono } from 'hono';
import { z } from 'zod';
import { requireAuth, requirePasswordChanged } from '../../core/middleware/auth.js';
import { rateLimitByIp } from '../../core/middleware/rate-limit.js';
import { requireRoles } from '../../core/middleware/rbac.js';
import type { AppVariables } from '../../core/types.js';
import { ok } from '../../core/utils/response.js';
import {
  changePasswordSchema,
  loginSchema,
  refreshSchema,
  upsertPinSchema,
} from './auth.schema.js';
import * as authService from './auth.service.js';

export const authRoutes = new Hono<{ Variables: AppVariables }>();

authRoutes.post('/login', rateLimitByIp('auth_login', 20, 600), async (c) => {
  const body = loginSchema.parse(await c.req.json());
  const data = await authService.login(body, c.get('clientMeta'));
  return ok(c, data);
});

authRoutes.post('/refresh', rateLimitByIp('auth_refresh', 30, 600), async (c) => {
  const body = refreshSchema.parse(await c.req.json());
  const data = await authService.refreshTokens(body, c.get('clientMeta'));
  return ok(c, data);
});

authRoutes.post('/logout', requireAuth, async (c) => {
  await authService.logout(c.get('auth'), c.get('clientMeta'));
  return ok(c, { loggedOut: true });
});

authRoutes.post('/logout-all', requireAuth, async (c) => {
  await authService.logoutAll(c.get('auth'), c.get('clientMeta'));
  return ok(c, { loggedOutAll: true });
});

authRoutes.get('/me', requireAuth, (c) => {
  const auth = c.get('auth');
  return ok(c, {
    id: auth.userId,
    username: auth.username,
    fullName: auth.fullName,
    role: auth.role,
    mustChangePassword: auth.mustChangePassword,
    hasPin: auth.hasPin,
  });
});

authRoutes.post('/change-password', requireAuth, async (c) => {
  const body = changePasswordSchema.parse(await c.req.json());
  await authService.changePassword(c.get('auth'), body, c.get('clientMeta'));
  return ok(c, { changed: true });
});

authRoutes.post(
  '/pin',
  requireAuth,
  requirePasswordChanged,
  requireRoles('MASTER', 'BENDAHARA'),
  async (c) => {
    const body = upsertPinSchema.parse(await c.req.json());
    await authService.upsertPin(c.get('auth'), body, c.get('clientMeta'));
    return ok(c, { pinUpdated: true });
  },
);

authRoutes.get('/sessions', requireAuth, async (c) => {
  const data = await authService.listSessions(c.get('auth'));
  return ok(c, data);
});

authRoutes.delete('/sessions/:sessionId', requireAuth, async (c) => {
  const sessionId = z.uuid('ID sesi tidak valid.').parse(c.req.param('sessionId'));
  await authService.revokeOwnSession(c.get('auth'), sessionId, c.get('clientMeta'));
  return ok(c, { revoked: true });
});
