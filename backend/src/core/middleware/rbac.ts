import type { MiddlewareHandler } from 'hono';
import type { UserRole } from '../../db/schema/enums.js';
import { forbidden } from '../errors/app-error.js';
import { ErrorCodes } from '../errors/error-codes.js';
import type { AppVariables } from '../types.js';

export function requireRoles(
  ...allowedRoles: UserRole[]
): MiddlewareHandler<{ Variables: AppVariables }> {
  return async (c, next) => {
    const auth = c.get('auth');
    if (!allowedRoles.includes(auth.role)) {
      throw forbidden(
        ErrorCodes.AUTH_FORBIDDEN,
        'Role Anda tidak memiliki izin untuk mengakses tindakan ini.',
      );
    }
    await next();
  };
}
