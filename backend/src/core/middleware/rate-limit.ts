import { sql } from 'drizzle-orm';
import type { MiddlewareHandler } from 'hono';
import { getDb } from '../../db/client.js';
import { rateLimits } from '../../db/schema/security.js';
import { tooManyRequests } from '../errors/app-error.js';
import type { AppVariables } from '../types.js';

export async function consumeRateLimit(
  key: string,
  maxHits: number,
  windowSeconds: number,
): Promise<void> {
  const db = getDb();
  const now = new Date();
  const resetAt = new Date(now.getTime() + windowSeconds * 1000);

  const rows = await db
    .insert(rateLimits)
    .values({
      key: key.slice(0, 160),
      hits: 1,
      windowResetAt: resetAt,
    })
    .onConflictDoUpdate({
      target: rateLimits.key,
      set: {
        hits: sql`CASE WHEN ${rateLimits.windowResetAt} <= ${now} THEN 1 ELSE ${rateLimits.hits} + 1 END`,
        windowResetAt: sql`CASE WHEN ${rateLimits.windowResetAt} <= ${now} THEN ${resetAt} ELSE ${rateLimits.windowResetAt} END`,
      },
    })
    .returning({
      hits: rateLimits.hits,
      windowResetAt: rateLimits.windowResetAt,
    });

  const current = rows[0];
  if (current && current.hits > maxHits) {
    const retryAfterSec = Math.max(
      1,
      Math.ceil((current.windowResetAt.getTime() - now.getTime()) / 1000),
    );
    throw tooManyRequests('Terlalu banyak percobaan. Coba lagi beberapa saat lagi.', {
      retryAfterSeconds: retryAfterSec,
    });
  }
}

export function rateLimitByIp(
  prefix: string,
  maxHits: number,
  windowSeconds: number,
): MiddlewareHandler<{ Variables: AppVariables }> {
  return async (c, next) => {
    const meta = c.get('clientMeta');
    const ip = meta?.ipAddress ?? 'unknown';
    await consumeRateLimit(`${prefix}:ip:${ip}`, maxHits, windowSeconds);
    await next();
  };
}
