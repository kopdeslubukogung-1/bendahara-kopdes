# Arsitektur Sistem — Bendahara Kopdes

**Nama Aplikasi:** Bendahara Kopdes  
**Instansi:** Koperasi Desa Merah Putih Lubuk Ogung  
**Platform:** Android (utama) + Web (responsif), 1 codebase Flutter  
**Model Deploy:** Monorepo Pola B — 1 Project Vercel Gabungan (`/` Flutter Web, `/api/*` Backend API) via **GitHub Actions → branch `deploy` → Vercel Git Integration** (tanpa Vercel CLI)  
**Database:** Neon PostgreSQL (serverless, TLS wajib, ACID)

---

## 1. Lingkungan & Toolchain Terverifikasi

Diverifikasi langsung di mesin pengembangan:
- **Node.js:** `v24.19.0` (mendukung built-in `node:crypto` `argon2` tanpa native addon eksternal; Vercel runtime dipin ke `24.x`)
- **npm:** `11.17.0`
- **Flutter:** `3.47.7` (channel `stable`)
- **Dart:** `3.13.5`
- **Git:** `2.56.0`

---

## 2. Kontrak Batasan Pengembangan (Engineering Guardrails)

Aturan berikut bersifat **wajib** dan berlaku untuk setiap modul, PR, dan sesi pengembangan agar proyek tidak pernah membutuhkan refactor besar:

### 2.1 Anti-Monolitik
1. **Batas ukuran file:** Maksimal **500–650 baris per file**. Jika file mendekati batas, pecah menjadi modul/helper/widget terpisah sebelum melanjutkan.
2. **Pemisahan lapisan tegas:**
   - **Backend:** File `*.routes.ts` dilarang berisi query database maupun logika bisnis. File `*.repository.ts` dilarang membaca HTTP request/response.
   - **Frontend Flutter:** File `views/` (Widget) dilarang memanggil HTTP/Dio atau mengakses local storage secara langsung. Semua state & aksi lewat `view_models/` → `repositories/` → `services/`.
3. **Single Responsibility:** Setiap file dan class hanya memegang satu tanggung jawab yang jelas.

### 2.2 Anti-Kode Halu (Zero Hallucination)
1. **Verifikasi dependensi nyata:** Tidak boleh menebak nama package, versi, atau API method. Setiap package yang dipasang di `package.json` atau `pubspec.yaml` wajib dicek versi & kompatibilitasnya secara nyata.
2. **Verifikasi build & test per tahap:** Setiap selesai satu modul, wajib lulus pemeriksaan nyata:
   - Backend: `tsc --noEmit` (`strict: true`, nol `any`) + unit/integration test.
   - Flutter: `dart analyze` (**0 error, 0 warning**) + unit/widget test.
3. **Larangan kode palsu:** Tidak ada data dummy/mock yang disamarkan seolah dari server, tidak ada `// TODO` di alur keamanan/saldo, tidak ada `catch` kosong yang menelan error.
4. **Satu sumber kebenaran:** Bentuk JSON antara Backend (`Zod`) dan Flutter (`data/models/`) wajib 100% selaras dengan `docs/API_CONTRACT.md`.

### 2.3 Disiplin Keamanan
1. **Tidak ada secret di kode:** JWT secret, Pepper/HMAC key, dan `DATABASE_URL` wajib dari environment variable (`.env` masuk `.gitignore`).
2. **Tidak ada jalan pintas autentikasi:** Tidak boleh ada bypass login/PIN/RBAC dengan alasan testing atau pengembangan.
3. **Semua aturan bisnis di server:** Client Flutter hanya menampilkan UI dan mengirim niat aksi; validasi saldo, kunci bulan, role, dan hash-chain sepenuhnya dieksekusi di Backend.

---

## 3. Struktur Monorepo (Pola B — 1 Vercel Project)

```text
Bendahara-kopdes/
├── .github/
│   └── workflows/
│       └── deploy-branch.yml     # Build Flutter Web + typecheck/test Backend -> push ke branch `deploy`
├── api/
│   └── [[...route]].ts           # Entrypoint Vercel Serverless meneruskan /api/* ke Hono app
├── backend/
│   ├── src/
│   │   ├── app.ts                # Registrasi middleware global & mount semua module routes
│   │   ├── config/
│   │   │   └── env.ts            # Validasi environment variables (Zod)
│   │   ├── core/
│   │   │   ├── crypto/           # argon2.ts (node:crypto), hash-chain.ts (SHA-256), token.ts (JWT)
│   │   │   ├── errors/           # AppError, error-codes.ts, error-handler.ts
│   │   │   ├── middleware/       # auth.ts, rbac.ts, rate-limit.ts, security-headers.ts, pin-guard.ts
│   │   │   └── utils/            # date.ts (WIB/UTC), pagination.ts, response.ts
│   │   ├── db/
│   │   │   ├── client.ts         # Neon serverless Pool + Drizzle instance
│   │   │   ├── schema/           # 1 file per grup tabel (users, ledger, periods, audit, security)
│   │   │   ├── migrations/       # SQL migrations (Drizzle Kit)
│   │   │   └── seed.ts           # Seed akun Master awal, dompet Kas Tunai, kategori bawaan
│   │   └── modules/
│   │       ├── auth/             # schema, routes, service, repository
│   │       ├── users/            # schema, routes, service, repository
│   │       ├── categories/       # schema, routes, service, repository
│   │       ├── cash-accounts/    # schema, routes, service, repository
│   │       ├── transactions/     # schema, routes, service, repository
│   │       ├── periods/          # schema, routes, service, repository
│   │       ├── audit/            # schema, routes, service, repository
│   │       └── reports/          # schema, routes, service, repository
│   ├── tests/                    # Unit & integration tests (Vitest)
│   ├── drizzle.config.ts
│   ├── package.json
│   └── tsconfig.json
├── app/                          # Flutter (Android-first + Web responsif)
│   ├── lib/
│   │   ├── main.dart
│   │   ├── app.dart              # MaterialApp.router + Theme Merah Putih + AutoLockListener
│   │   ├── core/
│   │   │   ├── config/           # Env/Base URL (same-origin di Web, HTTPS API di Android)
│   │   │   ├── network/          # Dio client, JWT interceptor, auto-refresh, idempotency UUID
│   │   │   ├── security/         # SecureStorage, BiometricService, AutoLockController, ScreenGuard
│   │   │   ├── routing/          # GoRouter + Role & Auth Redirect Guards
│   │   │   ├── theme/            # Warna Merah Putih, tipografi, spacing
│   │   │   └── utils/            # Format Rupiah, format tanggal Indonesia, Result<T>
│   │   ├── data/
│   │   │   ├── models/           # API DTO (JSON serialization)
│   │   │   ├── services/         # Remote API services + LocalEncryptedDraftService
│   │   │   └── repositories/     # Single source of truth (transform API -> Domain + cache/draft)
│   │   ├── domain/
│   │   │   ├── models/           # Immutable Domain Models & Enums
│   │   │   └── use_cases/        # Hanya untuk alur lintas-repository (misal sinkron draft + PIN)
│   │   └── ui/
│   │       ├── core/             # ResponsiveShell (BottomNav <-> NavRail), PinDialog, shared widgets
│   │       └── features/
│   │           ├── auth/         # view_models/ & views/ (Login, ForceChangePassword, SetupPin)
│   │           ├── dashboard/    # Saldo Kas Tunai, ringkasan bulan berjalan, quick actions
│   │           ├── transactions/ # List detail, Filter, Form Kas Masuk/Keluar, Void, Draft Lokal
│   │           ├── periods/      # Daftar periode bulanan, Kunci Bulan, Pengajuan/Approval Buka Kunci
│   │           ├── audit/        # Audit Log, Cek Integritas Hash-Chain, Catatan Pengawas
│   │           ├── users/        # Manajemen akun & sesi perangkat (khusus Master)
│   │           ├── categories/   # Manajemen kategori kas (khusus Master)
│   │           └── reports/      # Buku Kas Umum, Rekap Bulanan, Ekspor PDF/CSV
│   └── test/                     # Unit & widget tests
├── public/                       # Output sementara hasil `flutter build web` saat CI deploy (gitignored)
├── docs/
│   ├── ARCHITECTURE.md
│   └── API_CONTRACT.md
├── vercel.json                   # Konfigurasi routing Pola B
└── package.json                  # Root scripts & Pin Node 24.x
```

---

## 4. Arsitektur Backend (Feature-Based Modular Layered)

### 4.1 Stack Backend
- **Framework:** Hono (ringan, cold start sangat rendah di Vercel Serverless)
- **Language:** TypeScript (`strict: true`, `noUncheckedIndexedAccess: true`)
- **ORM & Migrations:** Drizzle ORM + `@neondatabase/serverless` (driver HTTP/WebSocket pooler resmi Neon)
- **Validation:** Zod
- **Password & PIN Hashing:** `node:crypto` `argon2` (`argon2id`, memory 64 MiB, passes 3, parallelism 1, salt 16 byte acak) — nol native addon eksternal
- **JWT:** `jose` (standar WebCrypto, HS256/EdDSA)
- **Testing:** Vitest

### 4.2 Aliran Request di Setiap Modul
```text
HTTP Request
  -> Security Headers & CORS/Origin Check
  -> Rate Limiter (Neon rate_limits)
  -> Auth Middleware (Verifikasi Access JWT 7 hari + cek sesi aktif & user aktif)
  -> RBAC Middleware (Cek role yang diizinkan)
  -> Zod Schema Validation (*.schema.ts)
  -> Route Handler (*.routes.ts)
  -> Service (*.service.ts: PIN check, period lock check, hash-chain, audit log)
  -> Repository (*.repository.ts: ACID transaction + SELECT ... FOR UPDATE)
  -> Neon PostgreSQL
```

---

## 5. Arsitektur Frontend Flutter (Layered MVVM + Riverpod + GoRouter)

Mengikuti panduan arsitektur resmi Flutter dengan pemisahan tegas **UI → Domain → Data**:

1. **Data Layer (`lib/data/`):**
   - `services/`: stateless wrapper untuk panggilan HTTP (`Dio`) dan penyimpanan lokal terenkripsi (`flutter_secure_storage` / draft lokal).
   - `repositories/`: mengubah DTO API menjadi `domain/models/`, mengelola cache *read-only* untuk sinyal lemah, dan antrean *Draft Lokal* untuk Bendahara.
2. **Domain Layer (`lib/domain/`):**
   - `models/`: kelas *immutable* (nominal Rupiah wajib `int`, bukan `double`; enum ketat `UserRole`, `TxType`, `TxStatus`, `PeriodStatus`).
   - `use_cases/`: dibuat hanya jika ada koordinasi lintas repository (misal: kirim draft dengan idempotency key + refresh saldo + refresh daftar transaksi).
3. **UI Layer (`lib/ui/`):**
   - `view_models/`: Riverpod `Notifier` / `AsyncNotifier` yang menerima Repository melalui provider DI, mengekspos state *immutable* (`loading`, `data`, `error`), dan menyediakan command method.
   - `views/`: Widget ramping yang hanya membaca state dari ViewModel dan meneruskan event user.
4. **Layout Responsif Android + Web (`lib/ui/core/responsive_shell.dart`):**
   - Lebar `< 840px` (Android / Mobile Web): `Scaffold` dengan `NavigationBar` (bawah) dan `FloatingActionButton` untuk Bendahara.
   - Lebar `>= 840px` (Desktop Web / Tablet): `NavigationRail` di kiri + konten terpusat maksimal 1200px agar tabel Buku Kas & Audit Log nyaman dibaca.
5. **Konfigurasi Base URL Pola B:**
   - **Flutter Web:** otomatis menggunakan relative origin (`/api/v1`) karena satu domain dengan backend (*same-origin*).
   - **Flutter Android:** menggunakan `--dart-define=API_BASE_URL=https://<domain-vercel>/api/v1` (HTTPS wajib; cleartext HTTP dinonaktifkan di build release Android).

---

## 6. Skema Database (Neon PostgreSQL)

Semua nominal uang disimpan sebagai **`BIGINT` (satuan Rupiah utuh)** — dilarang memakai `FLOAT`/`DOUBLE`. Semua timestamp disimpan dalam **`TIMESTAMPTZ` (UTC)** dan diformat ke **WIB (`Asia/Jakarta`, UTC+7)** di UI & laporan.

### 6.1 Tabel Utama (10 Tabel)

1. **`users`**
   - `id` (`UUID` PK), `username` (`VARCHAR(50)` UNIQUE NOT NULL, lowercase alfanumerik/underscore)
   - `full_name` (`VARCHAR(120)` NOT NULL)
   - `role` (`user_role` ENUM: `MASTER`, `BENDAHARA`, `PENGAWAS`, `ANGGOTA`)
   - `password_hash` (`TEXT` NOT NULL — format `argon2id$m=65536,t=3,p=1$<salt>$<hash>`)
   - `pin_hash` (`TEXT` NULL — wajib diisi saat setup pertama untuk `MASTER` & `BENDAHARA`)
   - `must_change_password` (`BOOLEAN` DEFAULT `true`)
   - `is_active` (`BOOLEAN` DEFAULT `true`)
   - `failed_login_count` (`INTEGER` DEFAULT `0`), `locked_until` (`TIMESTAMPTZ` NULL)
   - `failed_pin_count` (`INTEGER` DEFAULT `0`), `pin_locked_until` (`TIMESTAMPTZ` NULL)
   - `created_at`, `updated_at`

2. **`sessions`**
   - `id` (`UUID` PK), `user_id` (`UUID` FK → `users.id`)
   - `token_family_id` (`UUID` NOT NULL — untuk deteksi *refresh token reuse*)
   - `refresh_token_hash` (`VARCHAR(64)` UNIQUE NOT NULL — SHA-256)
   - `device_name` (`VARCHAR(120)`), `platform` (`VARCHAR(20)`: `android` | `web`)
   - `ip_address` (`VARCHAR(64)`), `user_agent` (`TEXT`)
   - `last_used_at`, `expires_at`, `revoked_at` (`TIMESTAMPTZ` NULL), `created_at`

3. **`cash_accounts`**
   - `id` (`UUID` PK), `code` (`VARCHAR(30)` UNIQUE — bawaan: `KAS_TUNAI`)
   - `name` (`VARCHAR(100)` — bawaan: `Kas Tunai`)
   - `current_balance` (`BIGINT` NOT NULL DEFAULT `0`, `CHECK (current_balance >= 0)`)
   - `is_active` (`BOOLEAN` DEFAULT `true`)
   - `created_at`, `updated_at`
   - *Catatan:* UI tahap awal langsung memakai `KAS_TUNAI` secara otomatis tanpa membingungkan user, namun struktur tabel sudah siap jika suatu hari koperasi membuka Rekening Bank.

4. **`categories`**
   - `id` (`UUID` PK), `name` (`VARCHAR(80)` NOT NULL)
   - `type` (`tx_type` ENUM: `IN`, `OUT`)
   - `is_active` (`BOOLEAN` DEFAULT `true`)
   - `created_by` (`UUID` FK → `users.id`), `created_at`, `updated_at`
   - `UNIQUE (lower(name), type)`

5. **`transactions`** *(Append-Only Ledger + Hash Chain)*
   - `id` (`UUID` PK), `seq_no` (`BIGSERIAL` UNIQUE NOT NULL — urutan absolut untuk hash chain)
   - `idempotency_key` (`UUID` UNIQUE NOT NULL — anti dobel saat sinyal lemah)
   - `cash_account_id` (`UUID` FK → `cash_accounts.id`)
   - `category_id` (`UUID` FK → `categories.id`)
   - `type` (`tx_type` ENUM: `IN`, `OUT`)
   - `amount` (`BIGINT` NOT NULL, `CHECK (amount > 0)`)
   - `balance_after` (`BIGINT` NOT NULL — snapshot saldo setelah transaksi ini)
   - `transaction_date` (`DATE` NOT NULL — tanggal transaksi pembukuan)
   - `period_year` (`SMALLINT` NOT NULL), `period_month` (`SMALLINT` NOT NULL)
   - `description` (`VARCHAR(500)` NOT NULL)
   - `reference_no` (`VARCHAR(60)` NULL — nomor kwitansi/nota fisik opsional)
   - `status` (`tx_status` ENUM: `POSTED`, `VOIDED` DEFAULT `POSTED`)
   - `void_reason` (`VARCHAR(300)` NULL), `voided_at` (`TIMESTAMPTZ` NULL), `voided_by` (`UUID` FK → `users.id` NULL)
   - `created_by` (`UUID` FK → `users.id` NOT NULL), `created_at` (`TIMESTAMPTZ` NOT NULL)
   - `prev_hash` (`VARCHAR(64)` NOT NULL), `record_hash` (`VARCHAR(64)` NOT NULL)
   - *Aturan Mutlak:* Tidak ada operasi `DELETE` dan tidak ada `UPDATE` pada nominal/kategori/tanggal. Pembatalan hanya mengubah status `POSTED → VOIDED` + mencatat baris jurnal balik saldo secara atomik di dalam transaksi DB (atau mencatat entry reversal terpisah — **keputusan desain:** kita gunakan **Reversal Entry**: transaksi asli ditandai `VOIDED` dengan `void_reason`, lalu dibuat 1 baris transaksi koreksi `is_reversal = true` dengan `reversal_of_id` yang mengembalikan saldo dan ikut dirantai di `hash_chain`, sehingga urutan hash transaksi lama **tidak pernah rusak/berubah**!).

   > **Detail Penting Hash-Chain + Void:**  
   > Karena `record_hash` dihitung dari kolom inti yang tidak pernah berubah (`seq_no|idempotency_key|cash_account_id|category_id|type|amount|transaction_date|description|reference_no|is_reversal|reversal_of_id|created_by|created_at|prev_hash`), maka status `VOIDED` hanyalah penanda tampilan, sementara angka & jejak saldo tetap 100% *append-only* dan rantai hash tetap valid selamanya!

6. **`accounting_periods`**
   - `id` (`UUID` PK)
   - `year` (`SMALLINT` NOT NULL), `month` (`SMALLINT` NOT NULL, `CHECK (month BETWEEN 1 AND 12)`)
   - `status` (`period_status` ENUM: `OPEN`, `LOCKED`, `TEMP_UNLOCKED`)
   - `opening_balance` (`BIGINT` NOT NULL DEFAULT `0`)
   - `closing_balance` (`BIGINT` NULL — diisi saat dikunci)
   - `locked_by` (`UUID` FK → `users.id` NULL), `locked_at` (`TIMESTAMPTZ` NULL)
   - `unlock_expires_at` (`TIMESTAMPTZ` NULL — otomatis dianggap `LOCKED` jika `NOW() > unlock_expires_at`)
   - `UNIQUE (year, month)`

7. **`period_unlock_requests`**
   - `id` (`UUID` PK), `period_id` (`UUID` FK → `accounting_periods.id`)
   - `requested_by` (`UUID` FK → `users.id` — Bendahara)
   - `reason` (`VARCHAR(500)` NOT NULL)
   - `status` (`unlock_req_status` ENUM: `PENDING`, `APPROVED`, `REJECTED`)
   - `reviewed_by` (`UUID` FK → `users.id` NULL — Master)
   - `review_note` (`VARCHAR(300)` NULL), `duration_hours` (`SMALLINT` DEFAULT `24`)
   - `created_at`, `reviewed_at`

8. **`audit_notes`** *(Catatan Pemeriksaan Pengawas)*
   - `id` (`UUID` PK), `transaction_id` (`UUID` FK → `transactions.id`)
   - `author_id` (`UUID` FK → `users.id` — Pengawas)
   - `severity` (`note_severity` ENUM: `INFO`, `WARNING`, `FLAG`)
   - `note` (`VARCHAR(500)` NOT NULL)
   - `is_resolved` (`BOOLEAN` DEFAULT `false`), `resolved_at` (`TIMESTAMPTZ` NULL), `resolved_by` (`UUID` FK → `users.id` NULL)
   - `created_at`

9. **`audit_logs`** *(Append-Only + Hash Chain)*
   - `id` (`UUID` PK), `seq_no` (`BIGSERIAL` UNIQUE NOT NULL)
   - `actor_id` (`UUID` FK → `users.id` NULL), `actor_role` (`VARCHAR(20)` NULL)
   - `action` (`VARCHAR(80)` NOT NULL — misal `AUTH_LOGIN_SUCCESS`, `TX_CREATE`, `TX_VOID`, `PERIOD_LOCK`, `PERIOD_UNLOCK_APPROVE`, `USER_RESET_PIN`)
   - `entity_type` (`VARCHAR(50)`), `entity_id` (`VARCHAR(64)`)
   - `ip_address` (`VARCHAR(64)`), `device_info` (`VARCHAR(160)`)
   - `before_data` (`JSONB` NULL), `after_data` (`JSONB` NULL)
   - `created_at` (`TIMESTAMPTZ` NOT NULL)
   - `prev_hash` (`VARCHAR(64)` NOT NULL), `record_hash` (`VARCHAR(64)` NOT NULL)

10. **`rate_limits`**
    - `key` (`VARCHAR(160)` PK — misal `login:ip:<ip>` atau `pin:user:<id>`)
    - `hits` (`INTEGER` NOT NULL), `window_reset_at` (`TIMESTAMPTZ` NOT NULL)

---

## 7. Matriks Hak Akses 4 Role (RBAC)

| Kemampuan | MASTER (Admin Sistem) | BENDAHARA | PENGAWAS | ANGGOTA |
| :--- | :---: | :---: | :---: | :---: |
| Kelola user (buat, edit, nonaktif, reset password/PIN, force logout) | **Ya** | - | - | - |
| Kelola kategori kas | **Ya** | Lihat | Lihat | Lihat |
| Lihat saldo Kas Tunai & detail transaksi | Ya | Ya | Ya | **Ya** |
| Catat Kas Masuk & Pengeluaran | **Tidak** *(pemisahan tugas)* | **Ya (+ PIN)** | - | - |
| Batalkan/Koreksi transaksi (Void + Reversal) | **Tidak** | **Ya (+ PIN & Alasan)** | - | - |
| Kunci Bulan (`LOCK`) | - | **Ya (+ PIN)** | - | - |
| Ajukan Permintaan Buka Kunci Bulan | - | **Ya (+ PIN & Alasan)** | - | - |
| Setujui / Tolak Permintaan Buka Kunci Bulan | **Ya (+ PIN)** | Lihat status | Lihat riwayat | - |
| Beri Catatan / Flag Pemeriksaan transaksi | Lihat | Lihat | **Ya** | - |
| Lihat Audit Log penuh & Cek Integritas Hash-Chain | **Ya** | - | **Ya** | - |
| Lihat & ekspor Laporan Buku Kas Umum (PDF/CSV) | Ya | Ya | Ya | Ya |

---

## 8. Lapisan Keamanan Ketat

1. **Autentikasi & Manajemen Sesi:**
   - Login berbasis `username` + password (hash `Argon2id` via `node:crypto`).
   - User baru wajib ganti password awal (`must_change_password = true`); `MASTER` dan `BENDAHARA` wajib membuat **PIN Transaksi 6 digit** sebelum bisa menjalankan aksi sensitif.
   - **Access Token (JWT 7 hari / 1 minggu)** yang membawa `sid` (Session ID) + **Refresh Token (30 hari, rotasi setiap refresh)**. Agar keamanan tetap sangat ketat meski JWT berumur 7 hari, middleware autentikasi selalu memverifikasi status sesi (`sessions.revoked_at IS NULL`) dan status user (`users.is_active = true`) secara real-time—sehingga **Force Logout, Ganti Password, atau Nonaktif Akun langsung membatalkan token seketika**. Jika refresh token lama dicoba dipakai ulang (*replay attack*), seluruh sesi dalam `token_family_id` langsung dicabut (*revoke*) dan dicatat di `audit_logs`.
   - **Account Lockout:** 5x gagal login → akun dikunci 15 menit. 5x gagal PIN → PIN dikunci 15 menit + alert di audit log.
2. **Integritas Keuangan & Anti-Manipulasi:**
   - Setiap transaksi `IN`, `OUT`, dan `VOID/REVERSAL` berjalan di dalam `db.transaction()` dengan `SELECT ... FOR UPDATE` pada baris `cash_accounts` dan `pg_advisory_xact_lock` untuk urutan `hash_chain`, sehingga tidak mungkin terjadi race condition atau saldo minus diam-diam.
   - **Verifikasi Integritas Hash-Chain (`GET /api/v1/audit/verify-integrity`):** Menghitung ulang seluruh rantai SHA-256 di `transactions` dan `audit_logs` secara deterministik dan melaporkan `VALID` atau nomor urut (`seq_no`) pertama yang rusak jika ada manipulasi langsung di database.
3. **Keamanan Sisi Android & Sinyal Lemah:**
   - Token disimpan di `flutter_secure_storage` (Android Keystore).
   - **Auto-Lock:** Aplikasi otomatis meminta biometrik / PIN lokal / login ulang jika idle lebih dari 5 menit atau kembali dari background lebih dari 2 menit.
   - **Android Screen Protection:** `FLAG_SECURE` aktif di layar Login, Setup/Input PIN, dan Manajemen User/Sesi.
   - **Anti Transaksi Dobel:** Setiap tombol "Simpan Transaksi" menghasilkan `X-Idempotency-Key` (UUID v4). Jika sinyal putus lalu diulang, server mengembalikan transaksi yang sama tanpa memotong saldo dua kali.
   - **Draft Lokal Terenkripsi:** Jika sinyal benar-benar mati di lapangan, Bendahara dapat menyimpan transaksi sebagai draft lokal terenkripsi di HP, lalu mengirimnya ke server dengan konfirmasi PIN begitu sinyal kembali.
   - **Build Release:** `flutter build appbundle --release --obfuscate --split-debug-info=...` dan `android:usesCleartextTraffic="false"`.
4. **HTTP Security Headers (Vercel & Hono):**
   - `Strict-Transport-Security`, `X-Content-Type-Options: nosniff`, `X-Frame-Options: DENY`, `Referrer-Policy: no-referrer`, `Content-Security-Policy` ketat untuk Flutter Web.

---

## 9. Pipeline CI/CD (GitHub Actions → Branch `deploy` → Vercel Git Integration)

Deploy sepenuhnya menggunakan **Vercel Git Integration resmi** (tanpa Vercel CLI, sehingga tidak bentrok):

Saat ada push ke branch `main`:
1. **Job 1 — Backend Verify:** `npm ci` → `tsc --noEmit` → `vitest run` (gagal = batal update branch `deploy`).
2. **Job 2 — Flutter Verify & Build Web:** Setup Flutter `3.47.7` → `flutter pub get` → `dart analyze` → `flutter test` → `flutter build web --release --dart-define=API_BASE_URL=/api/v1`.
3. **Job 3 — Publish ke Branch `deploy`:**
   - Salin output `app/build/web/*` ke folder `public/`.
   - Menyusun commit deploy bersih yang berisi `api/`, `backend/`, `public/`, `vercel.json`, dan `package.json`, lalu push ke branch **`deploy`** menggunakan `GITHUB_TOKEN` bawaan GitHub.
4. **Auto-Deploy Vercel Git:**
   - Di Dashboard Vercel (*Project Settings → Git → Production Branch*), atur Production Branch ke **`deploy`**.
   - Setiap branch `deploy` diperbarui, Vercel langsung men-deploy otomatis dalam ~15 detik tanpa perlu memasang Flutter SDK di server Vercel.
5. **Routing `vercel.json` (Pola B):**
   - `/api/(.*)` → Serverless Function `api/[[...route]].ts`
   - `/(.*)` → Static SPA `public/` (fallback `index.html` untuk GoRouter Flutter Web)

---

## 10. Rencana Implementasi Bertahap

- **Tahap 1 — Fondasi Monorepo & Database:** Inisialisasi repo, `backend/` (Hono + Drizzle + Neon schema + migrations + seed + core crypto/auth/hash-chain/rate-limit) + `vercel.json` + GitHub Actions workflow. Verifikasi dengan `tsc` & unit test core crypto/hash-chain.
- **Tahap 2 — Modul Backend Lengkap:** Implementasi 8 modul (`auth`, `users`, `categories`, `cash-accounts`, `transactions`, `periods`, `audit`, `reports`) sesuai `docs/API_CONTRACT.md` + integration test tiap modul.
- **Tahap 3 — Fondasi Flutter (`app/`):** Setup Flutter Android + Web, tema Merah Putih, Riverpod, GoRouter + RBAC guard, Dio + auto-refresh + idempotency, Secure Storage, Biometrik/PIN dialog, Auto-Lock, Responsive Shell. Verifikasi `dart analyze` & test.
- **Tahap 4 — Fitur Flutter Lengkap:** Sambungkan seluruh layar ke Backend nyata (Dashboard, Transaksi + Void + Draft Lokal, Kunci Bulan + Unlock Request, Pengawas Audit & Cek Integritas, Master User & Kategori, Laporan Buku Kas Umum + Ekspor PDF/CSV).
- **Tahap 5 — Hardening & Uji Rilis:** Audit keamanan akhir, uji build APK/AAB (`--obfuscate`), uji build Flutter Web, dan verifikasi deploy Pola B ke Vercel + Neon.
