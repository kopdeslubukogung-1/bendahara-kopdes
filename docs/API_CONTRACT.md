# Kontrak API — Bendahara Kopdes

Dokumen ini adalah **satu-satunya patokan kontrak** antara `backend/` (Hono + Zod) dan `app/` (Flutter Android + Web). Setiap perubahan endpoint atau struktur JSON wajib memperbarui dokumen ini terlebih dahulu.

**Base Path (Pola B):**
- Web (same-origin): `/api/v1`
- Android: `https://<domain-vercel>/api/v1`
- Format payload: `application/json; charset=utf-8`
- Format waktu: ISO-8601 UTC (`2026-12-13T13:30:00.000Z`); tanggal pembukuan: `YYYY-MM-DD` (WIB)
- Format uang: integer Rupiah utuh (`number`, contoh `150000` = Rp 150.000)

---

## 1. Standar Header & Response

### 1.1 Header Request
| Header | Wajib | Keterangan |
| :--- | :---: | :--- |
| `Authorization` | Ya (selain login/refresh/health) | `Bearer <access_token>` |
| `X-Transaction-Pin` | Pada aksi sensitif | PIN 6 digit (dikirim hanya lewat HTTPS, tidak pernah dicatat di log) |
| `X-Idempotency-Key` | Wajib di `POST /transactions` & `POST /transactions/:id/void` | UUID v4 unik per aksi untuk mencegah duplikasi saat sinyal lemah |
| `X-Device-Name` | Opsional (direkomendasikan) | Nama perangkat (misal `Samsung A15` / `Chrome Desktop`) |
| `X-Platform` | Opsional | `android` \| `web` |

### 1.2 Format Response Sukses
```json
{
  "ok": true,
  "data": {},
  "meta": {
    "page": 1,
    "limit": 20,
    "total": 125
  }
}
```
*(Field `meta` hanya disertakan pada endpoint daftar/pagination.)*

### 1.3 Format Response Error
```json
{
  "ok": false,
  "error": {
    "code": "PERIOD_LOCKED",
    "message": "Periode November 2026 sudah dikunci. Ajukan permintaan buka kunci ke Master.",
    "details": {}
  }
}
```

### 1.4 Katalog Kode Error Utama
| HTTP | `error.code` | Arti |
| :---: | :--- | :--- |
| `400` | `VALIDATION_ERROR` | Payload/query tidak lolos validasi Zod |
| `401` | `AUTH_INVALID_CREDENTIALS` | Username atau password salah |
| `401` | `AUTH_TOKEN_EXPIRED` | Access token kedaluwarsa (client harus refresh) |
| `401` | `AUTH_TOKEN_INVALID` | Token tidak valid atau sesi telah dicabut |
| `401` | `AUTH_PIN_INVALID` | PIN Transaksi salah |
| `403` | `AUTH_FORBIDDEN` | Role tidak memiliki izin ke endpoint ini |
| `403` | `AUTH_MUST_CHANGE_PASSWORD` | User wajib mengganti password awal terlebih dahulu |
| `403` | `AUTH_PIN_NOT_SET` | User (`MASTER`/`BENDAHARA`) wajib mengatur PIN transaksi dulu |
| `403` | `AUTH_USER_INACTIVE` | Akun dinonaktifkan oleh Master |
| `404` | `RESOURCE_NOT_FOUND` | Data tidak ditemukan |
| `409` | `IDEMPOTENCY_CONFLICT` | `X-Idempotency-Key` dipakai ulang dengan payload berbeda |
| `409` | `PERIOD_LOCKED` | Periode bulan pembukuan sedang dikunci |
| `409` | `ALREADY_VOIDED` | Transaksi sudah pernah dibatalkan |
| `409` | `INSUFFICIENT_BALANCE` | Saldo Kas Tunai tidak cukup untuk pengeluaran/koreksi |
| `409` | `DUPLICATE_RESOURCE` | Username / kategori / pengajuan aktif sudah ada |
| `423` | `AUTH_ACCOUNT_LOCKED` | Akun terkunci sementara akibat gagal login beruntun |
| `423` | `AUTH_PIN_LOCKED` | PIN terkunci sementara akibat salah PIN beruntun |
| `429` | `RATE_LIMITED` | Terlalu banyak permintaan dalam rentang waktu singkat |
| `500` | `INTERNAL_ERROR` | Kesalahan server (detail teknis tidak dibocorkan ke client) |

---

## 2. Daftar Endpoint per Modul

### 2.1 Health
- `GET /api/v1/health` — Publik. Mengembalikan `{ status: "ok", timestamp }`.

---

### 2.2 Auth (`/api/v1/auth`)
| Method | Path | Role | PIN | Ringkasan |
| :--- | :--- | :--- | :---: | :--- |
| `POST` | `/auth/login` | Publik | - | Login `{ username, password }` → `{ accessToken, refreshToken, user }` |
| `POST` | `/auth/refresh` | Publik | - | Rotasi `{ refreshToken }` → `{ accessToken, refreshToken }` |
| `POST` | `/auth/logout` | Semua | - | Cabut sesi saat ini (`{ refreshToken }`) |
| `POST` | `/auth/logout-all` | Semua | - | Cabut seluruh sesi perangkat milik user sendiri |
| `GET` | `/auth/me` | Semua | - | Profil user aktif + status `mustChangePassword` & `hasPin` |
| `POST` | `/auth/change-password` | Semua | - | Ubah password `{ currentPassword, newPassword }` (mencabut sesi lain) |
| `POST` | `/auth/pin` | `MASTER`, `BENDAHARA` | - | Set PIN pertama kali `{ currentPassword, pin }` atau ubah PIN `{ currentPin, newPin }` |
| `GET` | `/auth/sessions` | Semua | - | Daftar perangkat/sesi aktif milik sendiri |
| `DELETE` | `/auth/sessions/:sessionId` | Semua | - | Cabut satu sesi perangkat milik sendiri |

---

### 2.3 Users (`/api/v1/users`) — Khusus `MASTER`
| Method | Path | Role | PIN | Ringkasan |
| :--- | :--- | :--- | :---: | :--- |
| `GET` | `/users` | `MASTER` | - | Daftar semua user + filter `role`, `isActive`, `search` |
| `POST` | `/users` | `MASTER` | Ya | Buat user `{ username, fullName, role, temporaryPassword }` |
| `PATCH` | `/users/:id` | `MASTER` | Ya | Ubah `fullName`, `role`, atau `isActive` (Master tidak boleh menonaktifkan dirinya sendiri) |
| `POST` | `/users/:id/reset-password` | `MASTER` | Ya | Set password sementara baru + `mustChangePassword = true` + cabut semua sesi user |
| `POST` | `/users/:id/reset-pin` | `MASTER` | Ya | Hapus PIN lama agar user wajib set PIN baru |
| `POST` | `/users/:id/revoke-sessions` | `MASTER` | Ya | Paksa keluar seluruh perangkat user tersebut |

---

### 2.4 Cash Accounts (`/api/v1/cash-accounts`)
| Method | Path | Role | PIN | Ringkasan |
| :--- | :--- | :--- | :---: | :--- |
| `GET` | `/cash-accounts` | Semua | - | Daftar akun kas aktif (tahap 1: `KAS_TUNAI`) beserta `currentBalance` real-time |

---

### 2.5 Categories (`/api/v1/categories`)
| Method | Path | Role | PIN | Ringkasan |
| :--- | :--- | :--- | :---: | :--- |
| `GET` | `/categories` | Semua | - | Daftar kategori (`?type=IN\|OUT&includeInactive=false`) |
| `POST` | `/categories` | `MASTER` | - | Tambah kategori `{ name, type }` |
| `PATCH` | `/categories/:id` | `MASTER` | - | Ubah `{ name?, isActive? }` |

---

### 2.6 Transactions (`/api/v1/transactions`)
| Method | Path | Role | PIN | Ringkasan |
| :--- | :--- | :--- | :---: | :--- |
| `GET` | `/transactions` | Semua | - | Daftar detail transaksi (filter: `year`, `month`, `type`, `categoryId`, `status`, `search`, `page`, `limit`) |
| `GET` | `/transactions/:id` | Semua | - | Detail 1 transaksi termasuk info koreksi/reversal & catatan Pengawas (jika ada) |
| `POST` | `/transactions` | `BENDAHARA` | **Ya** | Catat Kas Masuk / Pengeluaran (wajib `X-Idempotency-Key`) |
| `POST` | `/transactions/:id/void` | `BENDAHARA` | **Ya** | Batalkan transaksi `{ reason }` → menandai `VOIDED` + membuat baris reversal saldo secara atomik |

**Contoh Payload `POST /api/v1/transactions`:**
```json
{
  "type": "OUT",
  "categoryId": "uuid-kategori",
  "amount": 125000,
  "transactionDate": "2026-12-13",
  "description": "Pembelian kertas HVS dan tinta printer kantor koperasi",
  "referenceNo": "KW-2026-12-014"
}
```
*(Catatan: `cashAccountId` opsional — jika tidak dikirim, backend otomatis memilih akun default `KAS_TUNAI`.)*

**Aturan Server saat `POST /transactions` dan `POST /transactions/:id/void`:**
1. Validasi `X-Transaction-Pin` (Argon2id + proteksi lockout).
2. Cek `X-Idempotency-Key`: jika sudah ada dengan payload sama → kembalikan response asli (status `200`); jika payload beda → `409 IDEMPOTENCY_CONFLICT`.
3. Cek `accounting_periods` untuk `(year, month)` dari `transactionDate`: tolak dengan `409 PERIOD_LOCKED` jika status `LOCKED` atau `TEMP_UNLOCKED` sudah lewat `unlock_expires_at`.
4. Kunci baris `cash_accounts` dengan `SELECT ... FOR UPDATE`; tolak `409 INSUFFICIENT_BALANCE` jika saldo akhir `< 0`.
5. Hitung `record_hash` SHA-256 bersambung dari `prev_hash`, simpan transaksi, perbarui `current_balance`, dan tulis baris baru ke `audit_logs` dalam **satu transaksi ACID**.

---

### 2.7 Accounting Periods & Unlock Requests (`/api/v1/periods`)
| Method | Path | Role | PIN | Ringkasan |
| :--- | :--- | :--- | :---: | :--- |
| `GET` | `/periods` | Semua | - | Daftar status periode bulanan (`?year=2026`) |
| `POST` | `/periods/:year/:month/lock` | `BENDAHARA` | **Ya** | Kunci buku bulan tersebut (`OPEN`/`TEMP_UNLOCKED` → `LOCKED`) |
| `POST` | `/periods/:year/:month/unlock-requests` | `BENDAHARA` | **Ya** | Ajukan permintaan buka kunci `{ reason }` |
| `GET` | `/periods/unlock-requests` | `MASTER`, `BENDAHARA`, `PENGAWAS` | - | Daftar permintaan buka kunci (`?status=PENDING\|APPROVED\|REJECTED`) |
| `POST` | `/periods/unlock-requests/:id/approve` | `MASTER` | **Ya** | Setujui buka kunci `{ durationHours?: 24, reviewNote? }` → periode jadi `TEMP_UNLOCKED` |
| `POST` | `/periods/unlock-requests/:id/reject` | `MASTER` | **Ya** | Tolak permintaan `{ reviewNote }` |

---

### 2.8 Audit & Pemeriksaan Pengawas (`/api/v1/audit`)
| Method | Path | Role | PIN | Ringkasan |
| :--- | :--- | :--- | :---: | :--- |
| `GET` | `/audit/logs` | `MASTER`, `PENGAWAS` | - | Riwayat audit log lengkap (filter `action`, `actorId`, `dateFrom`, `dateTo`, pagination) |
| `GET` | `/audit/verify-integrity` | `MASTER`, `PENGAWAS` | - | Verifikasi rantai hash SHA-256 pada tabel `transactions` dan `audit_logs` |
| `GET` | `/audit/notes` | `MASTER`, `BENDAHARA`, `PENGAWAS` | - | Daftar catatan pemeriksaan Pengawas (`?isResolved=false`) |
| `POST` | `/audit/notes` | `PENGAWAS` | - | Tambah catatan/flag pada transaksi `{ transactionId, severity, note }` |
| `PATCH` | `/audit/notes/:id/resolve` | `PENGAWAS` | - | Tandai catatan pemeriksaan selesai diklarifikasi |

**Format Response `GET /api/v1/audit/verify-integrity`:**
```json
{
  "ok": true,
  "data": {
    "checkedAt": "2026-12-13T14:00:00.000Z",
    "transactions": {
      "valid": true,
      "checkedCount": 142,
      "firstBrokenSeqNo": null
    },
    "auditLogs": {
      "valid": true,
      "checkedCount": 318,
      "firstBrokenSeqNo": null
    }
  }
}
```

---

### 2.9 Reports (`/api/v1/reports`)
| Method | Path | Role | PIN | Ringkasan |
| :--- | :--- | :--- | :---: | :--- |
| `GET` | `/reports/summary` | Semua | - | Dashboard: saldo Kas Tunai, total masuk & keluar bulan berjalan, jumlah transaksi, status periode bulan ini |
| `GET` | `/reports/ledger` | Semua | - | Data Buku Kas Umum (`?year=2026&month=12`): saldo awal, daftar baris transaksi berurutan + saldo berjalan, total masuk/keluar, saldo akhir, breakdown per kategori (dipakai untuk tampilan rekap & generator PDF/CSV di Flutter) |
