import { describe, expect, it } from 'vitest';
import { getWibTodayString, parseAccountingDate } from '../src/core/utils/date.js';

describe('Date utilities (WIB)', () => {
  it('parses valid accounting dates and rejects impossible calendar dates', () => {
    expect(parseAccountingDate('2026-12-13')).toEqual({ year: 2026, month: 12, day: 13 });
    expect(() => parseAccountingDate('2026-02-30')).toThrow();
    expect(() => parseAccountingDate('13-12-2026')).toThrow();
  });

  it('converts UTC timestamp to WIB (UTC+7) calendar date accurately', () => {
    // 2026-12-13 18:00 UTC = 2026-12-14 01:00 WIB
    const utcLate = new Date('2026-12-13T18:00:00.000Z');
    expect(getWibTodayString(utcLate)).toBe('2026-12-14');

    // 2026-12-13 16:59 UTC = 2026-12-13 23:59 WIB
    const utcBeforeMidnightWib = new Date('2026-12-13T16:59:00.000Z');
    expect(getWibTodayString(utcBeforeMidnightWib)).toBe('2026-12-13');
  });
});
