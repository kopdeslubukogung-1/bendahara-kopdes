import { execFileSync } from 'node:child_process';
import { join } from 'node:path';

function runStep(cmd, args) {
  execFileSync(cmd, args, { stdio: 'inherit' });
}

// 1. Ensure public/index.html exists (does not overwrite Flutter Web output on deploy branch)
runStep(process.execPath, [join(process.cwd(), 'scripts', 'ensure-public.mjs')]);

// 2. Automatically migrate & seed Neon PostgreSQL when real Neon URL is injected (e.g. on Vercel build)
const dbUrl = process.env.DATABASE_URL_UNPOOLED ?? process.env.DATABASE_URL ?? '';
const isRealPostgresUrl = dbUrl.startsWith('postgres://') || dbUrl.startsWith('postgresql://');

if (!isRealPostgresUrl) {
  console.log('[vercel-build] DATABASE_URL tidak terdeteksi secara lokal, lewati auto-migrate.');
  process.exit(0);
}

const tsxCli = join(process.cwd(), 'node_modules', 'tsx', 'dist', 'cli.mjs');
console.log('[vercel-build] Menjalankan auto-migrate Neon PostgreSQL...');
runStep(process.execPath, [tsxCli, join(process.cwd(), 'backend', 'src', 'db', 'migrate.ts')]);

if (process.env.SEED_MASTER_PASSWORD && process.env.SEED_MASTER_PASSWORD !== '[SENSITIVE]') {
  console.log('[vercel-build] Menjalankan idempotent seed Neon PostgreSQL...');
  runStep(process.execPath, [tsxCli, join(process.cwd(), 'backend', 'src', 'db', 'seed.ts')]);
} else {
  console.log('[vercel-build] SEED_MASTER_PASSWORD tidak disetel, lewati seed.');
}
