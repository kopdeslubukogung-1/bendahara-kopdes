import { beforeAll, describe, expect, it } from 'vitest';
import { resetEnvCache } from '../src/config/env.js';
import {
  hashSecret,
  isStrongPassword,
  isValidPinFormat,
  verifySecret,
} from '../src/core/crypto/argon2.js';
import {
  GENESIS_HASH,
  canonicalJson,
  computeAuditLogHash,
  computeTransactionHash,
  verifyHashChain,
} from '../src/core/crypto/hash-chain.js';
import {
  ACCESS_TOKEN_TTL_SECONDS,
  generateOpaqueRefreshToken,
  hashRefreshToken,
  signAccessToken,
  verifyAccessToken,
} from '../src/core/crypto/token.js';

describe('Core Crypto — Argon2id', () => {
  it('hashes and verifies secrets with unique salts', async () => {
    const h1 = await hashSecret('RahasiaKopdes2026!');
    const h2 = await hashSecret('RahasiaKopdes2026!');

    expect(h1).not.toBe(h2);
    expect(h1.startsWith('argon2id$m=65536,t=3,p=1$')).toBe(true);
    expect(await verifySecret('RahasiaKopdes2026!', h1)).toBe(true);
    expect(await verifySecret('SalahPassword123', h1)).toBe(false);
    expect(await verifySecret('RahasiaKopdes2026!', 'invalid-hash')).toBe(false);
  });

  it('validates PIN and password policies', () => {
    expect(isValidPinFormat('123456')).toBe(true);
    expect(isValidPinFormat('12345')).toBe(false);
    expect(isValidPinFormat('12345a')).toBe(false);

    expect(isStrongPassword('Kopdes2026')).toBe(true);
    expect(isStrongPassword('12345678')).toBe(false);
    expect(isStrongPassword('abcdefgh')).toBe(false);
    expect(isStrongPassword('Ab1')).toBe(false);
  });
});

describe('Core Crypto — Tamper-Evident Hash Chain', () => {
  it('canonicalizes JSON regardless of key order (PostgreSQL JSONB safe)', () => {
    const a = canonicalJson({ z: 1, a: { c: 3, b: 2 } });
    const b = canonicalJson({ a: { b: 2, c: 3 }, z: 1 });
    expect(a).toBe(b);
  });

  it('validates intact transaction chain and detects DB tampering immediately', () => {
    const t1Date = new Date('2026-12-13T08:00:00.000Z');
    const t2Date = new Date('2026-12-13T09:00:00.000Z');

    const base1 = {
      seqNo: 1,
      id: '00000000-0000-4000-8000-000000000001',
      idempotencyKey: '00000000-0000-4000-8000-000000000101',
      cashAccountId: '00000000-0000-4000-8000-000000000201',
      categoryId: '00000000-0000-4000-8000-000000000301',
      type: 'IN',
      amount: 500000,
      balanceAfter: 500000,
      transactionDate: '2026-12-13',
      periodYear: 2026,
      periodMonth: 12,
      description: 'Setoran modal awal kas tunai',
      referenceNo: 'KW-001',
      isReversal: false,
      reversalOfId: null,
      createdBy: '00000000-0000-4000-8000-000000000401',
      createdAt: t1Date,
      prevHash: GENESIS_HASH,
    };
    const row1 = { ...base1, recordHash: computeTransactionHash(base1) };

    const base2 = {
      ...base1,
      seqNo: 2,
      id: '00000000-0000-4000-8000-000000000002',
      idempotencyKey: '00000000-0000-4000-8000-000000000102',
      type: 'OUT',
      amount: 100000,
      balanceAfter: 400000,
      description: 'Beli kertas HVS',
      referenceNo: 'KW-002',
      createdAt: t2Date,
      prevHash: row1.recordHash,
    };
    const row2 = { ...base2, recordHash: computeTransactionHash(base2) };

    const intact = verifyHashChain([row1, row2], computeTransactionHash);
    expect(intact).toEqual({ valid: true, checkedCount: 2, firstBrokenSeqNo: null });

    // Simulate direct database manipulation on row 1 amount
    const tamperedRow1 = { ...row1, amount: 450000 };
    const tampered = verifyHashChain([tamperedRow1, row2], computeTransactionHash);
    expect(tampered).toEqual({ valid: false, checkedCount: 2, firstBrokenSeqNo: 1 });
  });

  it('validates audit log chain with JSONB payloads', () => {
    const createdAt = new Date('2026-12-13T10:00:00.000Z');
    const base = {
      seqNo: 1,
      id: '00000000-0000-4000-8000-000000000901',
      actorId: '00000000-0000-4000-8000-000000000401',
      actorRole: 'BENDAHARA',
      action: 'TX_CREATE',
      entityType: 'transaction',
      entityId: '00000000-0000-4000-8000-000000000001',
      ipAddress: '127.0.0.1',
      deviceInfo: 'Android',
      beforeData: null,
      afterData: { amount: 100000, type: 'OUT' },
      createdAt,
      prevHash: GENESIS_HASH,
    };
    const row = { ...base, recordHash: computeAuditLogHash(base) };

    // Key order swapped in afterData (simulating PostgreSQL JSONB output)
    const reordered = { ...row, afterData: { type: 'OUT', amount: 100000 } };
    expect(verifyHashChain([reordered], computeAuditLogHash).valid).toBe(true);
  });
});

describe('Core Crypto — JWT (7-day) & Refresh Token', () => {
  beforeAll(() => {
    process.env.DATABASE_URL = 'postgresql://user:pass@localhost:5432/test';
    process.env.JWT_ACCESS_SECRET = 'a'.repeat(64);
    process.env.JWT_REFRESH_SECRET = 'b'.repeat(64);
    resetEnvCache();
  });

  it('signs and verifies 7-day access JWT and hashes refresh tokens', async () => {
    expect(ACCESS_TOKEN_TTL_SECONDS).toBe(604800);

    const token = await signAccessToken({
      sub: 'user-1',
      sid: 'session-1',
      role: 'BENDAHARA',
      username: 'bendahara',
    });

    const verified = await verifyAccessToken(token);
    expect(verified).toEqual({
      sub: 'user-1',
      sid: 'session-1',
      role: 'BENDAHARA',
      username: 'bendahara',
    });

    const refresh = generateOpaqueRefreshToken();
    expect(refresh.token.length).toBeGreaterThanOrEqual(60);
    expect(hashRefreshToken(refresh.token)).toBe(refresh.hash);
  });
});
