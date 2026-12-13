import type { Context } from 'hono';
import { HTTPException } from 'hono/http-exception';
import { ZodError } from 'zod';
import { AppError } from './app-error.js';
import { ErrorCodes } from './error-codes.js';

export function globalErrorHandler(err: Error, c: Context): Response {
  if (err instanceof AppError) {
    return c.json(
      {
        ok: false,
        error: {
          code: err.code,
          message: err.message,
          ...(err.details ? { details: err.details } : {}),
        },
      },
      err.status,
    );
  }

  if (err instanceof ZodError) {
    const fieldErrors: Record<string, string[]> = {};
    for (const issue of err.issues) {
      const key = issue.path.join('.') || '_root';
      const existing = fieldErrors[key] ?? [];
      existing.push(issue.message);
      fieldErrors[key] = existing;
    }

    return c.json(
      {
        ok: false,
        error: {
          code: ErrorCodes.VALIDATION_ERROR,
          message: 'Input tidak valid. Periksa kembali data yang dikirim.',
          details: { fields: fieldErrors },
        },
      },
      400,
    );
  }

  if (err instanceof HTTPException) {
    const status = err.status;
    return c.json(
      {
        ok: false,
        error: {
          code: status === 404 ? ErrorCodes.RESOURCE_NOT_FOUND : ErrorCodes.VALIDATION_ERROR,
          message: err.message || 'Permintaan tidak dapat diproses.',
        },
      },
      status,
    );
  }

  // Never leak stack trace or DB connection details to clients
  console.error('[UNHANDLED_ERROR]', {
    name: err.name,
    message: err.message,
    path: c.req.path,
    method: c.req.method,
  });

  return c.json(
    {
      ok: false,
      error: {
        code: ErrorCodes.INTERNAL_ERROR,
        message: 'Terjadi kesalahan internal pada server.',
      },
    },
    500,
  );
}
