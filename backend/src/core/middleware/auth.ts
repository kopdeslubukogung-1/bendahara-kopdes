import { and, eq, gt, isNull } from 'drizzle-orm';
import type { MiddlewareHandler } from 'hono';
import { getDb } from '../../db/client.js';
import { sessions, users } from '../../db/schema/users.js';
import { verifyAccessToken } from '../crypto/token.js';
import { forbidden, unauthorized } from '../errors/app-error.js';
import { ErrorCodes } from '../errors/error-codes.js';
import type { AppVariables } from '../types.js';

export const requireAuth: MiddlewareHandler<{ Variables: AppVariables }> = async (c, next) => {
  const authHeader = c.req.header('authorization');
  if (!authHeader || !authHeader.startsWith('Bearer ')) {
    throw unauthorized(ErrorCodes.AUTH_TOKEN_INVALID, 'Autentikasi diperlukan.');
  }

  const token = authHeader.slice('Bearer '.length).trim();
  if (!token) {
    throw unauthorized(ErrorCodes.AUTH_TOKEN_INVALID, 'Autentikasi diperlukan.');
  }

  const payload = await verifyAccessToken(token);
  const db = getDb();
  const now = new Date();

  const rows = await db
    .select({
      sessionId: sessions.id,
      userId: users.id,
      username: users.username,
      fullName: users.fullName,
      role: users.role,
      isActive: users.isActive,
      mustChangePassword: users.mustChangePassword,
      pinHash: users.pinHash,
    })
    .from(sessions)
    .innerJoin(users, eq(sessions.userId, users.id))
    .where(
      and(
        eq(sessions.id, payload.sid),
        eq(sessions.userId, payload.sub),
        isNull(sessions.revokedAt),
        gt(sessions.expiresAt, now),
      ),
    )
    .limit(1);

  const active = rows[0];
  if (!active) {
    throw unauthorized(
      ErrorCodes.AUTH_TOKEN_INVALID,
      'Sesi tidak valid atau telah dicabut. Silakan login kembali.',
    );
  }

  if (!active.isActive) {
    throw forbidden(
      ErrorCodes.AUTH_USER_INACTIVE,
      'Akun Anda telah dinonaktifkan oleh Master.',
    );
  }

  c.set('auth', {
    userId: active.userId,
    sessionId: active.sessionId,
    username: active.username,
    fullName: active.fullName,
    role: active.role,
    mustChangePassword: active.mustChangePassword,
    hasPin: active.pinHash !== null,
  });

  await next();
};

export const requirePasswordChanged: MiddlewareHandler<{ Variables: AppVariables }> = async (
  c,
  next,
) => {
  const auth = c.get('auth');
  if (auth.mustChangePassword) {
    throw forbidden(
      ErrorCodes.AUTH_MUST_CHANGE_PASSWORD,
      'Anda wajib mengganti password awal terlebih dahulu sebelum mengakses fitur ini.',
    );
  }
  await next();
};
