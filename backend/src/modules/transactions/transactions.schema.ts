import { z } from 'zod';
import { parseAccountingDate } from '../../core/utils/date.js';

export const accountingDateSchema = z
  .string()
  .trim()
  .refine((val) => {
    try {
      parseAccountingDate(val);
      return true;
    } catch {
      return false;
    }
  }, 'Format tanggal wajib YYYY-MM-DD dan harus tanggal kalender yang valid.');

export const createTransactionSchema = z.object({
  type: z.enum(['IN', 'OUT']),
  cashAccountId: z.uuid('ID akun kas tidak valid.').optional(),
  categoryId: z.uuid('ID kategori tidak valid.'),
  amount: z
    .number()
    .int('Nominal wajib bilangan bulat Rupiah.')
    .positive('Nominal wajib lebih dari Rp 0.')
    .max(100_000_000_000, 'Nominal melebihi batas maksimum per transaksi.'),
  transactionDate: accountingDateSchema,
  description: z.string().trim().min(3, 'Uraian transaksi minimal 3 karakter.').max(500),
  referenceNo: z.string().trim().max(60).optional().nullable(),
});

export const voidTransactionSchema = z.object({
  reason: z.string().trim().min(5, 'Alasan pembatalan minimal 5 karakter.').max(300),
});

export const listTransactionsQuerySchema = z.object({
  year: z.coerce.number().int().min(2020).max(2100).optional(),
  month: z.coerce.number().int().min(1).max(12).optional(),
  type: z.enum(['IN', 'OUT']).optional(),
  categoryId: z.uuid().optional(),
  status: z.enum(['POSTED', 'VOIDED']).optional(),
  includeReversals: z
    .enum(['true', 'false'])
    .transform((v) => v === 'true')
    .optional()
    .default(true),
  search: z.string().trim().max(100).optional(),
  page: z.string().optional(),
  limit: z.string().optional(),
});

export type CreateTransactionInput = z.infer<typeof createTransactionSchema>;
export type VoidTransactionInput = z.infer<typeof voidTransactionSchema>;
export type ListTransactionsQuery = z.infer<typeof listTransactionsQuerySchema>;
