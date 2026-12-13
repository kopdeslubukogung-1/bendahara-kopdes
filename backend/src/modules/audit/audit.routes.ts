import { Hono } from 'hono';
import { z } from 'zod';
import { requireAuth, requirePasswordChanged } from '../../core/middleware/auth.js';
import { requireRoles } from '../../core/middleware/rbac.js';
import type { AppVariables } from '../../core/types.js';
import { ok } from '../../core/utils/response.js';
import {
  createAuditNoteSchema,
  listAuditLogsQuerySchema,
  listAuditNotesQuerySchema,
} from './audit.schema.js';
import * as auditService from './audit.service.js';

export const auditRoutes = new Hono<{ Variables: AppVariables }>();

auditRoutes.use('*', requireAuth, requirePasswordChanged);

auditRoutes.get('/logs', requireRoles('MASTER', 'PENGAWAS'), async (c) => {
  const query = listAuditLogsQuerySchema.parse(c.req.query());
  const { items, meta } = await auditService.listAuditLogs(query);
  return ok(c, items, 200, meta);
});

auditRoutes.get('/verify-integrity', requireRoles('MASTER', 'PENGAWAS'), async (c) => {
  const data = await auditService.verifyIntegrity(c.get('auth'), c.get('clientMeta'));
  return ok(c, data);
});

auditRoutes.get('/notes', requireRoles('MASTER', 'BENDAHARA', 'PENGAWAS'), async (c) => {
  const query = listAuditNotesQuerySchema.parse(c.req.query());
  const data = await auditService.listAuditNotes(query);
  return ok(c, data);
});

auditRoutes.post('/notes', requireRoles('PENGAWAS'), async (c) => {
  const body = createAuditNoteSchema.parse(await c.req.json());
  const data = await auditService.createAuditNote(c.get('auth'), body, c.get('clientMeta'));
  return ok(c, data, 201);
});

auditRoutes.patch('/notes/:id/resolve', requireRoles('PENGAWAS'), async (c) => {
  const id = z.uuid('ID catatan tidak valid.').parse(c.req.param('id'));
  const data = await auditService.resolveAuditNote(c.get('auth'), id, c.get('clientMeta'));
  return ok(c, data);
});
