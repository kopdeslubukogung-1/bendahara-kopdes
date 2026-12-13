import { Hono } from 'hono';
import { secureHeaders } from 'hono/secure-headers';

export const app = new Hono().basePath('/api/v1');

app.use(
  '*',
  secureHeaders({
    xFrameOptions: 'DENY',
    xContentTypeOptions: 'nosniff',
    referrerPolicy: 'no-referrer',
    strictTransportSecurity: 'max-age=63072000; includeSubDomains; preload',
  }),
);

app.get('/health', (c) => {
  return c.json({
    ok: true,
    data: {
      status: 'ok',
      service: 'bendahara-kopdes-api',
      timestamp: new Date().toISOString(),
    },
  });
});

app.notFound((c) => {
  return c.json(
    {
      ok: false,
      error: {
        code: 'RESOURCE_NOT_FOUND',
        message: 'Endpoint tidak ditemukan.',
      },
    },
    404,
  );
});

export default app;
