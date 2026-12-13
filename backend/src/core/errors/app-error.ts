import type { ContentfulStatusCode } from 'hono/utils/http-status';
import { ErrorCodes, type ErrorCode } from './error-codes.js';

export class AppError extends Error {
  public readonly status: ContentfulStatusCode;
  public readonly code: ErrorCode;
  public readonly details?: Record<string, unknown>;

  constructor(
    status: ContentfulStatusCode,
    code: ErrorCode,
    message: string,
    details?: Record<string, unknown>,
  ) {
    super(message);
    this.name = 'AppError';
    this.status = status;
    this.code = code;
    this.details = details;
  }
}

export function badRequest(
  message: string,
  details?: Record<string, unknown>,
  code: ErrorCode = ErrorCodes.VALIDATION_ERROR,
): AppError {
  return new AppError(400, code, message, details);
}

export function unauthorized(
  code: ErrorCode,
  message: string,
  details?: Record<string, unknown>,
): AppError {
  return new AppError(401, code, message, details);
}

export function forbidden(
  code: ErrorCode,
  message: string,
  details?: Record<string, unknown>,
): AppError {
  return new AppError(403, code, message, details);
}

export function notFound(message = 'Data tidak ditemukan.'): AppError {
  return new AppError(404, ErrorCodes.RESOURCE_NOT_FOUND, message);
}

export function conflict(
  code: ErrorCode,
  message: string,
  details?: Record<string, unknown>,
): AppError {
  return new AppError(409, code, message, details);
}

export function locked(
  code: ErrorCode,
  message: string,
  details?: Record<string, unknown>,
): AppError {
  return new AppError(423, code, message, details);
}

export function tooManyRequests(message: string, details?: Record<string, unknown>): AppError {
  return new AppError(429, ErrorCodes.RATE_LIMITED, message, details);
}
