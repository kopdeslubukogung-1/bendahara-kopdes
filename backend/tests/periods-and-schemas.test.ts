import { describe, expect, it } from 'vitest';
import {
  computeEffectivePeriodStatus,
  formatPeriodLabel,
} from '../src/modules/periods/periods.service.js';
import {
  createTransactionSchema,
  voidTransactionSchema,
} from '../src/modules/transactions/transactions.schema.js';
import { createUserSchema } from '../src/modules/users/users.schema.js';

describe('Period status & locking rules', () => {
  it('auto-locks TEMP_UNLOCKED periods once unlockExpiresAt has passed', () => {
    const now = new Date('2026-12-13T12:00:00.000Z');
    const future = new Date('2026-12-14T12:00:00.000Z');
    const past = new Date('2026-12-13T11:59:59.000Z');

    expect(
      computeEffectivePeriodStatus({ status: 'OPEN', unlockExpiresAt: null }, now),
    ).toBe('OPEN');
    expect(
      computeEffectivePeriodStatus({ status: 'LOCKED', unlockExpiresAt: null }, now),
    ).toBe('LOCKED');
    expect(
      computeEffectivePeriodStatus({ status: 'TEMP_UNLOCKED', unlockExpiresAt: future }, now),
    ).toBe('TEMP_UNLOCKED');
    expect(
      computeEffectivePeriodStatus({ status: 'TEMP_UNLOCKED', unlockExpiresAt: past }, now),
    ).toBe('LOCKED');
    expect(
      computeEffectivePeriodStatus({ status: 'TEMP_UNLOCKED', unlockExpiresAt: null }, now),
    ).toBe('LOCKED');
  });

  it('formats Indonesian period labels cleanly', () => {
    expect(formatPeriodLabel(2026, 1)).toBe('Januari 2026');
    expect(formatPeriodLabel(2026, 12)).toBe('Desember 2026');
  });
});

describe('Strict Zod input schemas', () => {
  it('enforces integer positive Rupiah amounts and valid calendar dates on transactions', () => {
    const valid = createTransactionSchema.safeParse({
      type: 'OUT',
      categoryId: '00000000-0000-4000-8000-000000000001',
      amount: 125000,
      transactionDate: '2026-12-13',
      description: 'Beli kertas HVS 2 rim',
      referenceNo: 'KW-014',
    });
    expect(valid.success).toBe(true);

    // Reject float Rupiah
    const floatAmount = createTransactionSchema.safeParse({
      type: 'OUT',
      categoryId: '00000000-0000-4000-8000-000000000001',
      amount: 125000.5,
      transactionDate: '2026-12-13',
      description: 'Test float',
    });
    expect(floatAmount.success).toBe(false);

    // Reject zero/negative amount
    const zeroAmount = createTransactionSchema.safeParse({
      type: 'IN',
      categoryId: '00000000-0000-4000-8000-000000000001',
      amount: 0,
      transactionDate: '2026-12-13',
      description: 'Test zero',
    });
    expect(zeroAmount.success).toBe(false);

    // Reject invalid calendar date
    const badDate = createTransactionSchema.safeParse({
      type: 'IN',
      categoryId: '00000000-0000-4000-8000-000000000001',
      amount: 50000,
      transactionDate: '2026-02-30',
      description: 'Tanggal salah',
    });
    expect(badDate.success).toBe(false);
  });

  it('requires meaningful void reason and strong user passwords', () => {
    expect(voidTransactionSchema.safeParse({ reason: 'abc' }).success).toBe(false);
    expect(voidTransactionSchema.safeParse({ reason: 'Salah nominal input' }).success).toBe(
      true,
    );

    expect(
      createUserSchema.safeParse({
        username: 'bendahara_lo',
        fullName: 'Ibu Siti',
        role: 'BENDAHARA',
        temporaryPassword: 'password123',
      }).success,
    ).toBe(true);

    expect(
      createUserSchema.safeParse({
        username: 'spasi tidak boleh',
        fullName: 'Test',
        role: 'ANGGOTA',
        temporaryPassword: 'password123',
      }).success,
    ).toBe(false);
  });
});
