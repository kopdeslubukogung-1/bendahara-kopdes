import { randomUUID } from 'node:crypto';
import { writeAuditLog } from '../../core/audit/audit-writer.js';
import { hashSecret, verifySecret } from '../../core/crypto/argon2.js';
import {
  ACCESS_TOKEN_TTL_SECONDS,
  generateOpaqueRefreshToken,
  hashRefreshToken,
  signAccessToken,
} from '../../core/crypto/token.js';
import {
  badRequest,
  forbidden,
  locked,
  notFound,
  unauthorized,
} from '../../core/errors/app-error.js';
import { ErrorCodes } from '../../core/errors/error-codes.js';
import type { AuthContextUser, ClientMetadata } from '../../core/types.js';
import { getDb } from '../../db/client.js';
import type { UserRow } from '../../db/schema/users.js';
import * as repo from './auth.repository.js';
import type {
  ChangePasswordInput,
  LoginInput,
  RefreshInput,
  UpsertPinInput,
} from './auth.schema.js';

const MAX_FAILED_LOGIN = 5;
const LOGIN_LOCK_MINUTES = 15;

export interface PublicUserDto {
  id: string;
  username: string;
  fullName: string;
  role: UserRow['role'];
  mustChangePassword: boolean;
  hasPin: boolean;
  isActive: boolean;
}

function toPublicUser(user: UserRow): PublicUserDto {
  return {
    id: user.id,
    username: user.username,
    fullName: user.fullName,
    role: user.role,
    mustChangePassword: user.mustChangePassword,
    hasPin: user.pinHash !== null,
    isActive: user.isActive,
  };
}

export async function login(input: LoginInput, meta: ClientMetadata) {
  const db = getDb();
  const now = new Date();
  const user = await repo.findUserByUsername(db, input.username);

  if (!user) {
    throw unauthorized(ErrorCodes.AUTH_INVALID_CREDENTIALS, 'Username atau password salah.');
  }

  if (!user.isActive) {
    throw forbidden(
      ErrorCodes.AUTH_USER_INACTIVE,
      'Akun Anda telah dinonaktifkan oleh Master.',
    );
  }

  if (user.lockedUntil && user.lockedUntil > now) {
    const retryAfterSeconds = Math.ceil((user.lockedUntil.getTime() - now.getTime()) / 1000);
    throw locked(
      ErrorCodes.AUTH_ACCOUNT_LOCKED,
      'Akun terkunci sementara akibat gagal login beruntun.',
      { retryAfterSeconds },
    );
  }

  const passwordValid = await verifySecret(input.password, user.passwordHash);
  if (!passwordValid) {
    const nextFailed = user.failedLoginCount + 1;
    const shouldLock = nextFailed >= MAX_FAILED_LOGIN;
    const lockedUntil = shouldLock
      ? new Date(now.getTime() + LOGIN_LOCK_MINUTES * 60 * 1000)
      : null;

    await db.transaction(async (tx) => {
      await repo.updateLoginFailure(
        tx,
        user.id,
        shouldLock ? 0 : nextFailed,
        lockedUntil,
        now,
      );
      await writeAuditLog(tx, {
        actorId: user.id,
        actorRole: user.role,
        action: shouldLock ? 'AUTH_ACCOUNT_LOCKED' : 'AUTH_LOGIN_FAILED',
        entityType: 'user',
        entityId: user.id,
        ipAddress: meta.ipAddress,
        deviceInfo: meta.deviceName ?? meta.platform,
        afterData: {
          attemptCount: nextFailed,
          lockedUntil: lockedUntil ? lockedUntil.toISOString() : null,
        },
      });
    });

    if (shouldLock) {
      throw locked(
        ErrorCodes.AUTH_ACCOUNT_LOCKED,
        `Gagal login ${MAX_FAILED_LOGIN} kali. Akun dikunci selama ${LOGIN_LOCK_MINUTES} menit.`,
        { retryAfterSeconds: LOGIN_LOCK_MINUTES * 60 },
      );
    }

    throw unauthorized(ErrorCodes.AUTH_INVALID_CREDENTIALS, 'Username atau password salah.');
  }

  const refresh = generateOpaqueRefreshToken();
  const tokenFamilyId = randomUUID();

  const session = await db.transaction(async (tx) => {
    await repo.resetLoginFailure(tx, user.id, now);
    const created = await repo.createSession(tx, {
      userId: user.id,
      tokenFamilyId,
      refreshTokenHash: refresh.hash,
      deviceName: meta.deviceName,
      platform: meta.platform,
      ipAddress: meta.ipAddress,
      userAgent: meta.userAgent,
      lastUsedAt: now,
      expiresAt: refresh.expiresAt,
    });

    await writeAuditLog(tx, {
      actorId: user.id,
      actorRole: user.role,
      action: 'AUTH_LOGIN_SUCCESS',
      entityType: 'session',
      entityId: created.id,
      ipAddress: meta.ipAddress,
      deviceInfo: meta.deviceName ?? meta.platform,
      afterData: { platform: meta.platform, deviceName: meta.deviceName },
    });

    return created;
  });

  const accessToken = await signAccessToken({
    sub: user.id,
    sid: session.id,
    role: user.role,
    username: user.username,
  });

  return {
    accessToken,
    accessTokenExpiresIn: ACCESS_TOKEN_TTL_SECONDS,
    refreshToken: refresh.token,
    user: toPublicUser(user),
  };
}

export async function refreshTokens(input: RefreshInput, meta: ClientMetadata) {
  const db = getDb();
  const now = new Date();
  const tokenHash = hashRefreshToken(input.refreshToken);
  const existing = await repo.findSessionByRefreshHash(db, tokenHash);

  if (!existing) {
    throw unauthorized(ErrorCodes.AUTH_TOKEN_INVALID, 'Refresh token tidak valid.');
  }

  // Detect refresh token reuse (replay attack) -> revoke entire token family!
  if (existing.revokedAt !== null) {
    await db.transaction(async (tx) => {
      await repo.revokeSessionFamily(tx, existing.tokenFamilyId, now);
      await writeAuditLog(tx, {
        actorId: existing.userId,
        actorRole: null,
        action: 'AUTH_TOKEN_REUSE_DETECTED',
        entityType: 'session',
        entityId: existing.id,
        ipAddress: meta.ipAddress,
        deviceInfo: meta.deviceName ?? meta.platform,
        afterData: { tokenFamilyId: existing.tokenFamilyId },
      });
    });

    throw unauthorized(
      ErrorCodes.AUTH_TOKEN_INVALID,
      'Terdeteksi penggunaan ulang token lama. Semua sesi perangkat terkait telah dicabut.',
    );
  }

  if (existing.expiresAt <= now) {
    throw unauthorized(ErrorCodes.AUTH_TOKEN_EXPIRED, 'Refresh token telah kedaluwarsa.');
  }

  const user = await repo.findUserById(db, existing.userId);
  if (!user || !user.isActive) {
    throw forbidden(
      ErrorCodes.AUTH_USER_INACTIVE,
      'Akun tidak aktif. Silakan hubungi Master.',
    );
  }

  const nextRefresh = generateOpaqueRefreshToken();

  const rotated = await db.transaction(async (tx) => {
    await repo.revokeSessionById(tx, existing.id, user.id, now);
    return repo.createSession(tx, {
      userId: user.id,
      tokenFamilyId: existing.tokenFamilyId,
      refreshTokenHash: nextRefresh.hash,
      deviceName: meta.deviceName ?? existing.deviceName,
      platform: meta.platform ?? existing.platform,
      ipAddress: meta.ipAddress,
      userAgent: meta.userAgent ?? existing.userAgent,
      lastUsedAt: now,
      expiresAt: nextRefresh.expiresAt,
    });
  });

  const accessToken = await signAccessToken({
    sub: user.id,
    sid: rotated.id,
    role: user.role,
    username: user.username,
  });

  return {
    accessToken,
    accessTokenExpiresIn: ACCESS_TOKEN_TTL_SECONDS,
    refreshToken: nextRefresh.token,
  };
}

export async function logout(auth: AuthContextUser, meta: ClientMetadata): Promise<void> {
  const db = getDb();
  const now = new Date();
  await db.transaction(async (tx) => {
    await repo.revokeSessionById(tx, auth.sessionId, auth.userId, now);
    await writeAuditLog(tx, {
      actorId: auth.userId,
      actorRole: auth.role,
      action: 'AUTH_LOGOUT',
      entityType: 'session',
      entityId: auth.sessionId,
      ipAddress: meta.ipAddress,
      deviceInfo: meta.deviceName ?? meta.platform,
    });
  });
}

export async function logoutAll(auth: AuthContextUser, meta: ClientMetadata): Promise<void> {
  const db = getDb();
  const now = new Date();
  await db.transaction(async (tx) => {
    await repo.revokeAllUserSessions(tx, auth.userId, now);
    await writeAuditLog(tx, {
      actorId: auth.userId,
      actorRole: auth.role,
      action: 'AUTH_LOGOUT_ALL',
      entityType: 'user',
      entityId: auth.userId,
      ipAddress: meta.ipAddress,
      deviceInfo: meta.deviceName ?? meta.platform,
    });
  });
}

export async function changePassword(
  auth: AuthContextUser,
  input: ChangePasswordInput,
  meta: ClientMetadata,
): Promise<void> {
  const db = getDb();
  const user = await repo.findUserById(db, auth.userId);
  if (!user) {
    throw notFound('User tidak ditemukan.');
  }

  const currentValid = await verifySecret(input.currentPassword, user.passwordHash);
  if (!currentValid) {
    throw unauthorized(
      ErrorCodes.AUTH_INVALID_CREDENTIALS,
      'Password saat ini tidak sesuai.',
    );
  }

  if (input.currentPassword === input.newPassword) {
    throw badRequest('Password baru tidak boleh sama dengan password lama.');
  }

  const nextHash = await hashSecret(input.newPassword);
  const now = new Date();

  await db.transaction(async (tx) => {
    await repo.updateUserPassword(tx, auth.userId, nextHash, now);
    await repo.revokeAllUserSessions(tx, auth.userId, now, auth.sessionId);
    await writeAuditLog(tx, {
      actorId: auth.userId,
      actorRole: auth.role,
      action: 'AUTH_PASSWORD_CHANGED',
      entityType: 'user',
      entityId: auth.userId,
      ipAddress: meta.ipAddress,
      deviceInfo: meta.deviceName ?? meta.platform,
    });
  });
}

export async function upsertPin(
  auth: AuthContextUser,
  input: UpsertPinInput,
  meta: ClientMetadata,
): Promise<void> {
  const db = getDb();
  const user = await repo.findUserById(db, auth.userId);
  if (!user) {
    throw notFound('User tidak ditemukan.');
  }

  const now = new Date();
  let newPinPlain: string;

  if (user.pinHash === null) {
    if (!('currentPassword' in input)) {
      throw badRequest('Untuk pengaturan PIN pertama kali, masukkan password akun Anda.');
    }
    const passValid = await verifySecret(input.currentPassword, user.passwordHash);
    if (!passValid) {
      throw unauthorized(ErrorCodes.AUTH_INVALID_CREDENTIALS, 'Password akun tidak sesuai.');
    }
    newPinPlain = input.pin;
  } else {
    if (!('currentPin' in input)) {
      throw badRequest('PIN sudah diatur. Masukkan PIN lama dan PIN baru untuk mengubahnya.');
    }
    const pinValid = await verifySecret(input.currentPin, user.pinHash);
    if (!pinValid) {
      throw unauthorized(ErrorCodes.AUTH_PIN_INVALID, 'PIN lama tidak sesuai.');
    }
    if (input.currentPin === input.newPin) {
      throw badRequest('PIN baru tidak boleh sama dengan PIN lama.');
    }
    newPinPlain = input.newPin;
  }

  const pinHash = await hashSecret(newPinPlain);

  await db.transaction(async (tx) => {
    await repo.updateUserPin(tx, auth.userId, pinHash, now);
    await writeAuditLog(tx, {
      actorId: auth.userId,
      actorRole: auth.role,
      action: user.pinHash === null ? 'AUTH_PIN_SET' : 'AUTH_PIN_CHANGED',
      entityType: 'user',
      entityId: auth.userId,
      ipAddress: meta.ipAddress,
      deviceInfo: meta.deviceName ?? meta.platform,
    });
  });
}

export async function listSessions(auth: AuthContextUser) {
  const db = getDb();
  const list = await repo.listActiveUserSessions(db, auth.userId, new Date());
  return list.map((s) => ({
    id: s.id,
    deviceName: s.deviceName,
    platform: s.platform,
    ipAddress: s.ipAddress,
    lastUsedAt: s.lastUsedAt.toISOString(),
    expiresAt: s.expiresAt.toISOString(),
    createdAt: s.createdAt.toISOString(),
    isCurrent: s.id === auth.sessionId,
  }));
}

export async function revokeOwnSession(
  auth: AuthContextUser,
  sessionId: string,
  meta: ClientMetadata,
): Promise<void> {
  const db = getDb();
  const now = new Date();
  const revoked = await db.transaction(async (tx) => {
    const okRevoked = await repo.revokeSessionById(tx, sessionId, auth.userId, now);
    if (okRevoked) {
      await writeAuditLog(tx, {
        actorId: auth.userId,
        actorRole: auth.role,
        action: 'AUTH_SESSION_REVOKED',
        entityType: 'session',
        entityId: sessionId,
        ipAddress: meta.ipAddress,
        deviceInfo: meta.deviceName ?? meta.platform,
      });
    }
    return okRevoked;
  });

  if (!revoked) {
    throw notFound('Sesi perangkat tidak ditemukan atau sudah dicabut.');
  }
}
