import { z } from 'zod';

export const yearMonthParamsSchema = z.object({
  year: z.coerce.number().int().min(2020).max(2100),
  month: z.coerce.number().int().min(1).max(12),
});

export const listPeriodsQuerySchema = z.object({
  year: z.coerce.number().int().min(2020).max(2100).optional(),
});

export const createUnlockRequestSchema = z.object({
  reason: z.string().trim().min(5, 'Alasan pembukaan kunci minimal 5 karakter.').max(500),
});

export const listUnlockRequestsQuerySchema = z.object({
  status: z.enum(['PENDING', 'APPROVED', 'REJECTED']).optional(),
});

export const approveUnlockRequestSchema = z.object({
  durationHours: z.number().int().min(1).max(168).optional().default(24),
  reviewNote: z.string().trim().max(300).optional(),
});

export const rejectUnlockRequestSchema = z.object({
  reviewNote: z.string().trim().min(3, 'Catatan penolakan minimal 3 karakter.').max(300),
});

export type YearMonthParams = z.infer<typeof yearMonthParamsSchema>;
export type CreateUnlockRequestInput = z.infer<typeof createUnlockRequestSchema>;
export type ApproveUnlockRequestInput = z.infer<typeof approveUnlockRequestSchema>;
export type RejectUnlockRequestInput = z.infer<typeof rejectUnlockRequestSchema>;
