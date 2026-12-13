import { pgEnum } from 'drizzle-orm/pg-core';

export const userRoleEnum = pgEnum('user_role', [
  'MASTER',
  'BENDAHARA',
  'PENGAWAS',
  'ANGGOTA',
]);

export const txTypeEnum = pgEnum('tx_type', ['IN', 'OUT']);

export const txStatusEnum = pgEnum('tx_status', ['POSTED', 'VOIDED']);

export const periodStatusEnum = pgEnum('period_status', [
  'OPEN',
  'LOCKED',
  'TEMP_UNLOCKED',
]);

export const unlockReqStatusEnum = pgEnum('unlock_req_status', [
  'PENDING',
  'APPROVED',
  'REJECTED',
]);

export const noteSeverityEnum = pgEnum('note_severity', [
  'INFO',
  'WARNING',
  'FLAG',
]);

export type UserRole = (typeof userRoleEnum.enumValues)[number];
export type TxType = (typeof txTypeEnum.enumValues)[number];
export type TxStatus = (typeof txStatusEnum.enumValues)[number];
export type PeriodStatus = (typeof periodStatusEnum.enumValues)[number];
export type UnlockReqStatus = (typeof unlockReqStatusEnum.enumValues)[number];
export type NoteSeverity = (typeof noteSeverityEnum.enumValues)[number];
