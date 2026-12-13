import { describe, expect, it } from 'vitest';
import { app } from '../src/app.js';

describe('API route authentication guards (unauthenticated requests)', () => {
  const protectedEndpoints: ReadonlyArray<[string, string]> = [
    ['GET', '/api/v1/auth/me'],
    ['GET', '/api/v1/users'],
    ['POST', '/api/v1/users'],
    ['GET', '/api/v1/cash-accounts'],
    ['GET', '/api/v1/categories'],
    ['GET', '/api/v1/transactions'],
    ['POST', '/api/v1/transactions'],
    ['GET', '/api/v1/periods'],
    ['GET', '/api/v1/audit/logs'],
    ['GET', '/api/v1/audit/verify-integrity'],
    ['GET', '/api/v1/reports/summary'],
    ['GET', '/api/v1/reports/ledger?year=2026&month=12'],
  ];

  for (const [method, path] of protectedEndpoints) {
    it(`rejects unauthenticated ${method} ${path} with 401 AUTH_TOKEN_INVALID`, async () => {
      const res = await app.request(path, { method });
      expect(res.status).toBe(401);

      const body = (await res.json()) as {
        ok: boolean;
        error: { code: string; message: string };
      };
      expect(body.ok).toBe(false);
      expect(body.error.code).toBe('AUTH_TOKEN_INVALID');
    });
  }
});
