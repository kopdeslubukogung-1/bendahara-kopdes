import 'dotenv/config';
import { join } from 'node:path';
import { Pool } from '@neondatabase/serverless';
import { drizzle } from 'drizzle-orm/neon-serverless';
import { migrate } from 'drizzle-orm/neon-serverless/migrator';

async function runMigrations(): Promise<void> {
  const connectionString = process.env.DATABASE_URL_UNPOOLED ?? process.env.DATABASE_URL;
  if (!connectionString || !connectionString.startsWith('postgres')) {
    throw new Error('DATABASE_URL_UNPOOLED atau DATABASE_URL tidak valid.');
  }

  const pool = new Pool({ connectionString });
  try {
    const db = drizzle(pool);
    const migrationsFolder = join(process.cwd(), 'backend', 'src', 'db', 'migrations');
    console.log(`[migrate] Menjalankan migrasi dari ${migrationsFolder}...`);
    await migrate(db, { migrationsFolder });
    console.log('[migrate] Semua migrasi berhasil diterapkan ke Neon PostgreSQL.');
  } finally {
    await pool.end();
  }
}

runMigrations().catch((err: unknown) => {
  console.error('[migrate] Gagal menjalankan migrasi:', err);
  process.exitCode = 1;
});
