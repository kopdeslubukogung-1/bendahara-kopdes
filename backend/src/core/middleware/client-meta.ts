import type { MiddlewareHandler } from 'hono';
import type { AppVariables } from '../types.js';

export const clientMetaMiddleware: MiddlewareHandler<{ Variables: AppVariables }> = async (
  c,
  next,
) => {
  const forwarded = c.req.header('x-forwarded-for');
  const realIp = c.req.header('x-real-ip');
  const ipAddress = (forwarded?.split(',')[0]?.trim() || realIp?.trim() || 'unknown').slice(0, 64);

  const rawDevice = c.req.header('x-device-name')?.trim() || null;
  const rawPlatform = c.req.header('x-platform')?.trim().toLowerCase();
  const platform =
    rawPlatform === 'android' || rawPlatform === 'web' ? rawPlatform : null;
  const userAgent = c.req.header('user-agent')?.slice(0, 300) || null;

  c.set('clientMeta', {
    ipAddress,
    deviceName: rawDevice ? rawDevice.slice(0, 120) : null,
    platform,
    userAgent,
  });

  await next();
};
