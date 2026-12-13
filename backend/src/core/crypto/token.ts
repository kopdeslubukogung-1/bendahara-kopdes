import { randomBytes } from 'node:crypto';
import { SignJWT, errors as joseErrors, jwtVerify } from 'jose';
import { getEnv } from '../../config/env.js';
import type { UserRole } from '../../db/schema/enums.js';
import { unauthorized } from '../errors/app-error.js';
import { ErrorCodes } from '../errors/error-codes.js';
import { sha256Hex } from './hash-chain.js';

export const ACCESS_TOKEN_TTL_SECONDS = 7 * 24 * 60 * 60; // 7 hari (1 minggu)
export const REFRESH_TOKEN_TTL_DAYS = 30;
const JWT_ISSUER = 'bendahara-kopdes';
const JWT_AUDIENCE = 'bendahara-kopdes-client';

export interface AccessTokenPayload {
  sub: string;
  sid: string;
  role: UserRole;
  username: string;
}

function getAccessSecretKey(): Uint8Array {
  return new TextEncoder().encode(getEnv().JWT_ACCESS_SECRET);
}

export async function signAccessToken(payload: AccessTokenPayload): Promise<string> {
  return new SignJWT({
    sid: payload.sid,
    role: payload.role,
    username: payload.username,
  })
    .setProtectedHeader({ alg: 'HS256', typ: 'JWT' })
    .setIssuer(JWT_ISSUER)
    .setAudience(JWT_AUDIENCE)
    .setSubject(payload.sub)
    .setIssuedAt()
    .setExpirationTime(`${ACCESS_TOKEN_TTL_SECONDS}s`)
    .sign(getAccessSecretKey());
}

export async function verifyAccessToken(token: string): Promise<AccessTokenPayload> {
  try {
    const { payload } = await jwtVerify(token, getAccessSecretKey(), {
      algorithms: ['HS256'],
      issuer: JWT_ISSUER,
      audience: JWT_AUDIENCE,
    });

    const sub = typeof payload.sub === 'string' ? payload.sub : '';
    const sid = typeof payload.sid === 'string' ? payload.sid : '';
    const role = typeof payload.role === 'string' ? (payload.role as UserRole) : null;
    const username = typeof payload.username === 'string' ? payload.username : '';

    if (!sub || !sid || !role || !username) {
      throw unauthorized(ErrorCodes.AUTH_TOKEN_INVALID, 'Token autentikasi tidak valid.');
    }

    return { sub, sid, role, username };
  } catch (err) {
    if (err instanceof joseErrors.JWTExpired) {
      throw unauthorized(ErrorCodes.AUTH_TOKEN_EXPIRED, 'Sesi token telah kedaluwarsa.');
    }
    if (err instanceof Error && err.name === 'AppError') {
      throw err;
    }
    throw unauthorized(ErrorCodes.AUTH_TOKEN_INVALID, 'Token autentikasi tidak valid.');
  }
}

export function generateOpaqueRefreshToken(): {
  token: string;
  hash: string;
  expiresAt: Date;
} {
  const token = randomBytes(48).toString('base64url');
  const hash = hashRefreshToken(token);
  const expiresAt = new Date(Date.now() + REFRESH_TOKEN_TTL_DAYS * 24 * 60 * 60 * 1000);
  return { token, hash, expiresAt };
}

export function hashRefreshToken(token: string): string {
  const pepper = getEnv().JWT_REFRESH_SECRET;
  return sha256Hex(`${pepper}:${token}`);
}
