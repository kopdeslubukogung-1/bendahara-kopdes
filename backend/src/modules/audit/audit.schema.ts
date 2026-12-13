import { z } from 'zod';
import { accountingDateSchema } from '../transactions/transactions.schema.js';

export const listAuditLogsQuerySchema = z.object({
  action: z.string().trim().max(80).optional(),
  actorId: z.uuid().optional(),
  dateFrom: accountingDateSchema.optional(),
  dateTo: accountingDateSchema.optional(),
  page: z.string().optional(),
  limit: z.string().optional(),
});

export const listAuditNotesQuerySchema = z.object({
  transactionId: z.uuid().optional(),
  isResolved: z
    .enum(['true', 'false'])
    .transform((v) => v === 'true')
    .optional(),
});

export const createAuditNoteSchema = z.object({
  transactionId: z.uuid('ID transaksi tidak valid.'),
  severity: z.enum(['INFO', 'WARNING', 'FLAG']).default('INFO'),
  note: z.string().trim().min(3, 'Catatan pemeriksaan minimal 3 karakter.').max(500),
});

export type ListAuditLogsQuery = z.infer<typeof listAuditLogsQuerySchema>;
export type ListAuditNotesQuery = z.infer<typeof listAuditNotesQuerySchema>;
export type CreateAuditNoteInput = z.infer<typeof createAuditNoteSchema>;
