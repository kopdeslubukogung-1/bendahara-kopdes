import { argon2, randomBytes, timingSafeEqual } from 'node:crypto';

const ARGON2_MEMORY_KIB = 65536; // 64 MiB (OWASP recommended)
const ARGON2_PASSES = 3;
const ARGON2_PARALLELISM = 1;
const ARGON2_TAG_LENGTH = 32;
const SALT_BYTES = 16;

function deriveArgon2id(
  secret: string,
  nonce: Buffer,
  memory: number,
  passes: number,
  parallelism: number,
  tagLength: number,
): Promise<Buffer> {
  return new Promise((resolve, reject) => {
    argon2(
      'argon2id',
      {
        message: secret,
        nonce,
        memory,
        passes,
        parallelism,
        tagLength,
      },
      (err, derivedKey) => {
        if (err) {
          reject(err);
          return;
        }
        resolve(derivedKey);
      },
    );
  });
}

export async function hashSecret(plain: string): Promise<string> {
  const salt = randomBytes(SALT_BYTES);
  const hash = await deriveArgon2id(
    plain,
    salt,
    ARGON2_MEMORY_KIB,
    ARGON2_PASSES,
    ARGON2_PARALLELISM,
    ARGON2_TAG_LENGTH,
  );
  return `argon2id$m=${ARGON2_MEMORY_KIB},t=${ARGON2_PASSES},p=${ARGON2_PARALLELISM}$${salt.toString('base64')}$${hash.toString('base64')}`;
}

export async function verifySecret(plain: string, encoded: string): Promise<boolean> {
  const parts = encoded.split('$');
  if (parts.length !== 4 || parts[0] !== 'argon2id') {
    return false;
  }

  const paramPart = parts[1] ?? '';
  const saltB64 = parts[2] ?? '';
  const hashB64 = parts[3] ?? '';

  const paramMatch = /^m=(\d+),t=(\d+),p=(\d+)$/.exec(paramPart);
  if (!paramMatch) {
    return false;
  }

  const memory = Number.parseInt(paramMatch[1] ?? '', 10);
  const passes = Number.parseInt(paramMatch[2] ?? '', 10);
  const parallelism = Number.parseInt(paramMatch[3] ?? '', 10);
  if (memory <= 0 || passes <= 0 || parallelism <= 0) {
    return false;
  }

  const salt = Buffer.from(saltB64, 'base64');
  const expectedHash = Buffer.from(hashB64, 'base64');
  if (salt.length === 0 || expectedHash.length === 0) {
    return false;
  }

  const derived = await deriveArgon2id(
    plain,
    salt,
    memory,
    passes,
    parallelism,
    expectedHash.length,
  );
  if (derived.length !== expectedHash.length) {
    return false;
  }

  return timingSafeEqual(derived, expectedHash);
}

const PIN_REGEX = /^\d{6}$/;

export function isValidPinFormat(pin: string): boolean {
  return PIN_REGEX.test(pin);
}

export function isStrongPassword(password: string): boolean {
  if (password.length < 8 || password.length > 128) {
    return false;
  }
  const hasLetter = /[A-Za-z]/.test(password);
  const hasDigit = /\d/.test(password);
  return hasLetter && hasDigit;
}
