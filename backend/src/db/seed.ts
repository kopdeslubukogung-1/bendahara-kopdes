import 'dotenv/config';
import { eq } from 'drizzle-orm';
import { writeAuditLog } from '../core/audit/audit-writer.js';
import { hashSecret, isStrongPassword } from '../core/crypto/argon2.js';
import { getWibYearMonth } from '../core/utils/date.js';
import { closeDb, getDb } from './client.js';
import {
  accountingPeriods,
  cashAccounts,
  categories,
  users,
  type TxType,
} from './schema/index.js';

const DEFAULT_CATEGORIES: ReadonlyArray<{ name: string; type: TxType }> = [
  { name: 'Simpanan Pokok', type: 'IN' },
  { name: 'Simpanan Wajib', type: 'IN' },
  { name: 'Simpanan Sukarela', type: 'IN' },
  { name: 'Modal Awal / Dana Desa', type: 'IN' },
  { name: 'Hasil Usaha Koperasi', type: 'IN' },
  { name: 'Pemasukan Lain-lain', type: 'IN' },
  { name: 'Operasional Kantor & ATK', type: 'OUT' },
  { name: 'Konsumsi Rapat & Kegiatan', type: 'OUT' },
  { name: 'Transport & Perjalanan Dinas', type: 'OUT' },
  { name: 'Pemeliharaan & Utilitas', type: 'OUT' },
  { name: 'Pengeluaran Lain-lain', type: 'OUT' },
];

async function runSeed(): Promise<void> {
  const masterUsername = (process.env.SEED_MASTER_USERNAME ?? 'master').trim().toLowerCase();
  const masterFullName = (
    process.env.SEED_MASTER_FULL_NAME ?? 'Administrator Koperasi'
  ).trim();
  const masterPassword = process.env.SEED_MASTER_PASSWORD ?? '';

  if (!isStrongPassword(masterPassword)) {
    throw new Error(
      'SEED_MASTER_PASSWORD wajib diisi di .env (minimal 8 karakter, mengandung huruf dan angka).',
    );
  }

  const db = getDb();

  await db.transaction(async (tx) => {
    // 1. Seed Master user (idempotent)
    let masterId: string;
    const existingMaster = await tx
      .select({ id: users.id })
      .from(users)
      .where(eq(users.username, masterUsername))
      .limit(1);

    if (existingMaster[0]) {
      masterId = existingMaster[0].id;
      console.log(`[seed] Akun Master '${masterUsername}' sudah ada, dilewati.`);
    } else {
      const passwordHash = await hashSecret(masterPassword);
      const inserted = await tx
        .insert(users)
        .values({
          username: masterUsername,
          fullName: masterFullName,
          role: 'MASTER',
          passwordHash,
          mustChangePassword: true,
          isActive: true,
        })
        .returning({ id: users.id });

      const created = inserted[0];
      if (!created) {
        throw new Error('Gagal membuat akun Master awal.');
      }
      masterId = created.id;

      await writeAuditLog(tx, {
        actorId: masterId,
        actorRole: 'MASTER',
        action: 'SYSTEM_SEED_MASTER',
        entityType: 'user',
        entityId: masterId,
        afterData: { username: masterUsername, role: 'MASTER' },
      });
      console.log(`[seed] Akun Master '${masterUsername}' berhasil dibuat.`);
    }

    // 2. Seed default Kas Tunai account (idempotent)
    await tx
      .insert(cashAccounts)
      .values({
        code: 'KAS_TUNAI',
        name: 'Kas Tunai',
        currentBalance: 0,
        isActive: true,
      })
      .onConflictDoNothing({ target: cashAccounts.code });
    console.log('[seed] Dompet default KAS_TUNAI siap.');

    // 3. Seed starter categories (idempotent)
    for (const item of DEFAULT_CATEGORIES) {
      await tx
        .insert(categories)
        .values({
          name: item.name,
          type: item.type,
          isActive: true,
          createdBy: masterId,
        })
        .onConflictDoNothing();
    }
    console.log(`[seed] ${DEFAULT_CATEGORIES.length} kategori awal siap.`);

    // 4. Seed current WIB accounting period (idempotent)
    const { year, month } = getWibYearMonth();
    await tx
      .insert(accountingPeriods)
      .values({
        year,
        month,
        status: 'OPEN',
        openingBalance: 0,
      })
      .onConflictDoNothing();
    console.log(`[seed] Periode pembukuan aktif ${year}-${String(month).padStart(2, '0')} siap.`);
  });
}

runSeed()
  .then(() => {
    console.log('[seed] Selesai dengan sukses.');
  })
  .catch((err: unknown) => {
    console.error('[seed] Gagal:', err);
    process.exitCode = 1;
  })
  .finally(async () => {
    await closeDb();
  });
