import { z } from 'zod';
import { strongPasswordSchema, usernameSchema } from '../auth/auth.schema.js';

export const userRoleSchema = z.enum(['MASTER', 'BENDAHARA', 'PENGAWAS', 'ANGGOTA']);

export const listUsersQuerySchema = z.object({
  role: userRoleSchema.optional(),
  isActive: z
    .enum(['true', 'false'])
    .transform((v) => v === 'true')
    .optional(),
  search: z.string().trim().max(80).optional(),
  page: z.string().optional(),
  limit: z.string().optional(),
});

export const createUserSchema = z.object({
  username: usernameSchema,
  fullName: z.string().trim().min(2, 'Nama lengkap minimal 2 karakter.').max(120),
  role: userRoleSchema,
  temporaryPassword: strongPasswordSchema,
});

export const updateUserSchema = z
  .object({
    fullName: z.string().trim().min(2).max(120).optional(),
    role: userRoleSchema.optional(),
    isActive: z.boolean().optional(),
  })
  .refine(
    (data) =>
      data.fullName !== undefined || data.role !== undefined || data.isActive !== undefined,
    { message: 'Minimal satu field harus diubah.' },
  );

export const resetPasswordSchema = z.object({
  temporaryPassword: strongPasswordSchema,
});

export type ListUsersQuery = z.infer<typeof listUsersQuerySchema>;
export type CreateUserInput = z.infer<typeof createUserSchema>;
export type UpdateUserInput = z.infer<typeof updateUserSchema>;
export type ResetPasswordInput = z.infer<typeof resetPasswordSchema>;
