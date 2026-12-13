const DATE_REGEX = /^(\d{4})-(\d{2})-(\d{2})$/;

export function parseAccountingDate(dateStr: string): {
  year: number;
  month: number;
  day: number;
} {
  const match = DATE_REGEX.exec(dateStr);
  if (!match) {
    throw new Error('Format tanggal wajib YYYY-MM-DD');
  }

  const year = Number.parseInt(match[1] ?? '', 10);
  const month = Number.parseInt(match[2] ?? '', 10);
  const day = Number.parseInt(match[3] ?? '', 10);

  const check = new Date(Date.UTC(year, month - 1, day));
  if (
    check.getUTCFullYear() !== year ||
    check.getUTCMonth() !== month - 1 ||
    check.getUTCDate() !== day
  ) {
    throw new Error('Tanggal kalender tidak valid');
  }

  return { year, month, day };
}

export function getWibTodayString(now: Date = new Date()): string {
  // Asia/Jakarta is fixed UTC+7 (no DST)
  const wibMs = now.getTime() + 7 * 60 * 60 * 1000;
  const wib = new Date(wibMs);
  const y = wib.getUTCFullYear();
  const m = String(wib.getUTCMonth() + 1).padStart(2, '0');
  const d = String(wib.getUTCDate()).padStart(2, '0');
  return `${y}-${m}-${d}`;
}

export function getWibYearMonth(now: Date = new Date()): { year: number; month: number } {
  const today = getWibTodayString(now);
  const { year, month } = parseAccountingDate(today);
  return { year, month };
}
