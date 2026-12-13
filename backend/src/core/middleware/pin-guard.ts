import { eq } from 'drizzle-orm';
import type { MiddlewareHandler } from 'hono';
import { getDb } from '../../db/client.js';
import { users } from '../../db/schema/users.js';
import { writeAuditLog } from '../audit/audit-writer.js';
import { isValidPinFormat, verifySecret } from '../crypto/argon2.js';
import { forbidden, locked, unauthorized } from '../errors/app-error.js';
import { ErrorCodes } from '../errors/error-codes.js';
import type { AppVariables } from '../types.js';

const MAX_FAILED_PIN_ATTEMPTS = 5;
const PIN_LOCK_MINUTES = 15;

export const requireTransactionPin: MiddlewareHandler<{ Variables: AppVariables }> = async (
  c,
  next,
) => {
  const auth = c.get('auth');
  const meta = c.get('clientMeta');
  const rawPin = c.req.header('x-transaction-pin')?.trim() ?? '';

  const db = getDb();
  const rows = await db
    .select({
      id: users.id,
      pinHash: users.pinHash,
      failedPinCount: users.failedPinCount,
      pinLockedUntil: users.pinLockedUntil,
    })
    .from(users)
    .where(eq(users.id, auth.userId))
    .limit(1);

  const user = rows[0];
  if (!user || !user.pinHash) {
    throw forbidden(
      ErrorCodes.AUTH_PIN_NOT_SET,
      'Anda wajib mengatur PIN Transaksi 6 digit terlebih dahulu.',
    );
  }

  const now = new Date();
  if (user.pinLockedUntil && user.pinLockedUntil > now) {
    const remainingSec = Math.ceil((user.pinLockedUntil.getTime() - now.getTime()) / 1000);
    throw locked(
      ErrorCodes.AUTH_PIN_LOCKED,
      'PIN Transaksi dikunci sementara karena percobaan salah beruntun.',
      { retryAfterSeconds: remainingSec },
    );
  }

  const valid = isValidPinFormat(rawPin) && (await verifySecret(rawPin, user.pinHash));
  if (!valid) {
    const nextCount = user.failedPinCount + 1;
    const shouldLock = nextCount >= MAX_FAILED_PIN_ATTEMPTS;
    const lockedUntil = shouldLock
      ? new Date(now.getTime() + PIN_LOCK_MINUTES * 60 * 1000)
      : null;

    await db.transaction(async (tx) => {
      await tx
        .update(users)
        .set({
          failedPinCount: shouldLock ? 0 : nextCount,
          pinLockedUntil: lockedUntil,
          updatedAt: now,
        })
        .where(eq(users.id, auth.userId));

      await writeAuditLog(tx, {
        actorId: auth.userId,
        actorRole: auth.role,
        action: shouldLock ? 'AUTH_PIN_LOCKED' : 'AUTH_PIN_FAILED',
        entityType: 'user',
        entityId: auth.userId,
        ipAddress: meta?.ipAddress ?? null,
        deviceInfo: meta?.deviceName ?? meta?.platform ?? null,
        afterData: {
          attemptCount: nextCount,
          lockedUntil: lockedUntil ? lockedUntil.toISOString() : null,
        },
      });
    });

    if (shouldLock) {
      throw locked(
        ErrorCodes.AUTH_PIN_LOCKED,
        `PIN salah ${MAX_FAILED_PIN_ATTEMPTS} kali. PIN dikunci selama ${PIN_LOCK_MINUTES} menit.`,
        { retryAfterSeconds: PIN_LOCK_MINUTES * 60 },
      );
    }

    throw unauthorized(ErrorCodes.AUTH_PIN_INVALID, 'PIN Transaksi tidak valid.', {
      remainingAttempts: MAX_FAILED_PIN_ATTEMPTS - nextCount,
    });
  }

  if (user.failedPinCount > 0 || user.pinLockedUntil !== null) {
    await db
      .update(users)
      .set({ failedPinCount: 0, pinLockedUntil: null, updatedAt: now })
      .where(eq(users.id, auth.userId));
  }

  await next();
};
