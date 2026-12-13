import { z } from 'zod';

export const txTypeSchema = z.enum(['IN', 'OUT']);

export const listCategoriesQuerySchema = z.object({
  type: txTypeSchema.optional(),
  includeInactive: z
    .enum(['true', 'false'])
    .transform((v) => v === 'true')
    .optional()
    .default(false),
});

export const createCategorySchema = z.object({
  name: z.string().trim().min(2, 'Nama kategori minimal 2 karakter.').max(80),
  type: txTypeSchema,
});

export const updateCategorySchema = z
  .object({
    name: z.string().trim().min(2, 'Nama kategori minimal 2 karakter.').max(80).optional(),
    isActive: z.boolean().optional(),
  })
  .refine((d) => d.name !== undefined || d.isActive !== undefined, {
    message: 'Minimal satu field harus diubah.',
  });

export type ListCategoriesQuery = z.infer<typeof listCategoriesQuerySchema>;
export type CreateCategoryInput = z.infer<typeof createCategorySchema>;
export type UpdateCategoryInput = z.infer<typeof updateCategorySchema>;
