import { z } from 'zod';
import { isStrongPassword, isValidPinFormat } from '../../core/crypto/argon2.js';

export const usernameSchema = z
  .string()
  .trim()
  .toLowerCase()
  .min(3, 'Username minimal 3 karakter.')
  .max(50, 'Username maksimal 50 karakter.')
  .regex(
    /^[a-z0-9_.-]+$/,
    'Username hanya boleh huruf kecil, angka, titik, strip, atau garis bawah.',
  );

export const strongPasswordSchema = z
  .string()
  .min(8, 'Password minimal 8 karakter.')
  .max(128, 'Password maksimal 128 karakter.')
  .refine(isStrongPassword, 'Password wajib mengandung minimal satu huruf dan satu angka.');

export const pinSchema = z
  .string()
  .trim()
  .refine(isValidPinFormat, 'PIN Transaksi wajib tepat 6 digit angka.');

export const loginSchema = z.object({
  username: usernameSchema,
  password: z.string().min(1, 'Password wajib diisi.').max(128),
});

export const refreshSchema = z.object({
  refreshToken: z.string().min(20, 'Refresh token tidak valid.').max(256),
});

export const logoutSchema = z.object({
  refreshToken: z.string().min(20).max(256).optional(),
});

export const changePasswordSchema = z.object({
  currentPassword: z.string().min(1, 'Password saat ini wajib diisi.').max(128),
  newPassword: strongPasswordSchema,
});

export const setInitialPinSchema = z.object({
  currentPassword: z.string().min(1, 'Password wajib diisi.').max(128),
  pin: pinSchema,
});

export const changePinSchema = z.object({
  currentPin: pinSchema,
  newPin: pinSchema,
});

export const upsertPinSchema = z.union([setInitialPinSchema, changePinSchema]);

export type LoginInput = z.infer<typeof loginSchema>;
export type RefreshInput = z.infer<typeof refreshSchema>;
export type ChangePasswordInput = z.infer<typeof changePasswordSchema>;
export type UpsertPinInput = z.infer<typeof upsertPinSchema>;
