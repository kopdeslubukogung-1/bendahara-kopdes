import { describe, expect, it } from 'vitest';
import { app } from '../src/app.js';

describe('Health endpoint', () => {
  it('returns 200 ok with standard contract and security headers', async () => {
    const res = await app.request('/api/v1/health');
    expect(res.status).toBe(200);
    expect(res.headers.get('x-content-type-options')).toBe('nosniff');
    expect(res.headers.get('x-frame-options')).toBe('DENY');

    const body = (await res.json()) as {
      ok: boolean;
      data: { status: string; service: string; timestamp: string };
    };
    expect(body.ok).toBe(true);
    expect(body.data.status).toBe('ok');
    expect(body.data.service).toBe('bendahara-kopdes-api');
    expect(Number.isNaN(Date.parse(body.data.timestamp))).toBe(false);
  });

  it('returns 404 standard error for unknown API routes', async () => {
    const res = await app.request('/api/v1/unknown-route');
    expect(res.status).toBe(404);

    const body = (await res.json()) as {
      ok: boolean;
      error: { code: string; message: string };
    };
    expect(body.ok).toBe(false);
    expect(body.error.code).toBe('RESOURCE_NOT_FOUND');
  });
});
