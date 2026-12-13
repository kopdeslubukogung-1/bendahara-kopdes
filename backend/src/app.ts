import { Hono } from 'hono';
import { cors } from 'hono/cors';
import { secureHeaders } from 'hono/secure-headers';
import { getAllowedOrigins } from './config/env.js';
import { ErrorCodes } from './core/errors/error-codes.js';
import { globalErrorHandler } from './core/errors/error-handler.js';
import { clientMetaMiddleware } from './core/middleware/client-meta.js';
import type { AppVariables } from './core/types.js';
import { ok } from './core/utils/response.js';
import { auditRoutes } from './modules/audit/audit.routes.js';
import { authRoutes } from './modules/auth/auth.routes.js';
import { cashAccountsRoutes } from './modules/cash-accounts/cash-accounts.routes.js';
import { categoriesRoutes } from './modules/categories/categories.routes.js';
import { periodsRoutes } from './modules/periods/periods.routes.js';
import { reportsRoutes } from './modules/reports/reports.routes.js';
import { transactionsRoutes } from './modules/transactions/transactions.routes.js';
import { usersRoutes } from './modules/users/users.routes.js';

export const app = new Hono<{ Variables: AppVariables }>().basePath('/api/v1');

app.use(
  '*',
  secureHeaders({
    xFrameOptions: 'DENY',
    xContentTypeOptions: 'nosniff',
    referrerPolicy: 'no-referrer',
    strictTransportSecurity: 'max-age=63072000; includeSubDomains; preload',
  }),
);

app.use(
  '*',
  cors({
    origin: (origin) => {
      if (!origin) return '';
      const allowed = getAllowedOrigins();
      return allowed.includes(origin) ? origin : '';
    },
    allowMethods: ['GET', 'POST', 'PATCH', 'DELETE', 'OPTIONS'],
    allowHeaders: [
      'Content-Type',
      'Authorization',
      'X-Transaction-Pin',
      'X-Idempotency-Key',
      'X-Device-Name',
      'X-Platform',
    ],
    maxAge: 600,
  }),
);

app.use('*', clientMetaMiddleware);

app.onError(globalErrorHandler);

app.get('/health', (c) => {
  return ok(c, {
    status: 'ok',
    service: 'bendahara-kopdes-api',
    timestamp: new Date().toISOString(),
  });
});

app.route('/auth', authRoutes);
app.route('/users', usersRoutes);
app.route('/cash-accounts', cashAccountsRoutes);
app.route('/categories', categoriesRoutes);
app.route('/transactions', transactionsRoutes);
app.route('/periods', periodsRoutes);
app.route('/audit', auditRoutes);
app.route('/reports', reportsRoutes);

app.notFound((c) => {
  return c.json(
    {
      ok: false,
      error: {
        code: ErrorCodes.RESOURCE_NOT_FOUND,
        message: 'Endpoint tidak ditemukan.',
      },
    },
    404,
  );
});

export default app;
