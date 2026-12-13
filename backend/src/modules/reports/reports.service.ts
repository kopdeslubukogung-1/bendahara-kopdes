import { getWibYearMonth } from '../../core/utils/date.js';
import { getDb } from '../../db/client.js';
import { findDefaultCashAccount } from '../cash-accounts/cash-accounts.repository.js';
import { findPeriodByYearMonth } from '../periods/periods.repository.js';
import {
  computeEffectivePeriodStatus,
  formatPeriodLabel,
} from '../periods/periods.service.js';
import * as repo from './reports.repository.js';

export async function getDashboardSummary() {
  const db = getDb();
  const now = new Date();
  const { year, month } = getWibYearMonth(now);

  const [cashAccount, periodRow, monthAgg, badges] = await Promise.all([
    findDefaultCashAccount(db),
    findPeriodByYearMonth(db, year, month),
    repo.getMonthAggregate(db, year, month),
    repo.countPendingBadges(db),
  ]);

  const effectiveStatus = periodRow ? computeEffectivePeriodStatus(periodRow, now) : 'OPEN';

  return {
    cashAccount: cashAccount
      ? {
          id: cashAccount.id,
          code: cashAccount.code,
          name: cashAccount.name,
          currentBalance: cashAccount.currentBalance,
        }
      : {
          id: null,
          code: 'KAS_TUNAI',
          name: 'Kas Tunai',
          currentBalance: 0,
        },
    currentPeriod: {
      year,
      month,
      label: formatPeriodLabel(year, month),
      status: effectiveStatus,
      unlockExpiresAt:
        effectiveStatus === 'TEMP_UNLOCKED' && periodRow?.unlockExpiresAt
          ? periodRow.unlockExpiresAt.toISOString()
          : null,
    },
    monthSummary: {
      totalIn: monthAgg.totalIn,
      totalOut: monthAgg.totalOut,
      netChange: monthAgg.totalIn - monthAgg.totalOut,
      postedCount: monthAgg.postedCount,
      voidedCount: monthAgg.voidedCount,
    },
    badges,
  };
}

export async function getMonthlyLedgerReport(year: number, month: number) {
  const db = getDb();
  const now = new Date();

  const [periodRow, openingBalance, rawEntries, categoryBreakdown] = await Promise.all([
    findPeriodByYearMonth(db, year, month),
    repo.getOpeningBalanceBeforePeriod(db, year, month),
    repo.getLedgerEntriesForPeriod(db, year, month),
    repo.getCategoryBreakdownForPeriod(db, year, month),
  ]);

  let runningBalance = openingBalance;
  let totalIn = 0;
  let totalOut = 0;

  const entries = rawEntries.map((entry) => {
    runningBalance += entry.type === 'IN' ? entry.amount : -entry.amount;

    if (entry.status === 'POSTED' && !entry.isReversal) {
      if (entry.type === 'IN') {
        totalIn += entry.amount;
      } else {
        totalOut += entry.amount;
      }
    }

    return {
      ...entry,
      runningBalance,
      createdAt: entry.createdAt.toISOString(),
    };
  });

  const effectiveStatus = periodRow ? computeEffectivePeriodStatus(periodRow, now) : 'OPEN';

  return {
    organization: 'Koperasi Desa Merah Putih Lubuk Ogung',
    reportTitle: `Buku Kas Umum — ${formatPeriodLabel(year, month)}`,
    generatedAt: now.toISOString(),
    period: {
      year,
      month,
      label: formatPeriodLabel(year, month),
      status: effectiveStatus,
    },
    openingBalance,
    totalIn,
    totalOut,
    closingBalance: openingBalance + totalIn - totalOut,
    entries,
    categoryBreakdown,
  };
}
