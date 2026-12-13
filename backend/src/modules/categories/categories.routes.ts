import { Hono } from 'hono';
import { z } from 'zod';
import { requireAuth, requirePasswordChanged } from '../../core/middleware/auth.js';
import { requireRoles } from '../../core/middleware/rbac.js';
import type { AppVariables } from '../../core/types.js';
import { ok } from '../../core/utils/response.js';
import {
  createCategorySchema,
  listCategoriesQuerySchema,
  updateCategorySchema,
} from './categories.schema.js';
import * as categoriesService from './categories.service.js';

export const categoriesRoutes = new Hono<{ Variables: AppVariables }>();

categoriesRoutes.use('*', requireAuth, requirePasswordChanged);

categoriesRoutes.get('/', async (c) => {
  const query = listCategoriesQuerySchema.parse(c.req.query());
  const data = await categoriesService.listCategories(query);
  return ok(c, data);
});

categoriesRoutes.post('/', requireRoles('MASTER'), async (c) => {
  const body = createCategorySchema.parse(await c.req.json());
  const data = await categoriesService.createCategory(c.get('auth'), body, c.get('clientMeta'));
  return ok(c, data, 201);
});

categoriesRoutes.patch('/:id', requireRoles('MASTER'), async (c) => {
  const id = z.uuid('ID kategori tidak valid.').parse(c.req.param('id'));
  const body = updateCategorySchema.parse(await c.req.json());
  const data = await categoriesService.updateCategory(
    c.get('auth'),
    id,
    body,
    c.get('clientMeta'),
  );
  return ok(c, data);
});
