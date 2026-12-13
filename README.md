# Bendahara Kopdes

Aplikasi pencatatan kas dan pengeluaran untuk **Bendahara Koperasi Desa Merah Putih Lubuk Ogung** (Android-first + Web responsif) dengan fokus keamanan tinggi, integritas data *append-only*, *tamper-evident hash chain*, dan transparansi penuh bagi Pengawas serta Anggota.

## Dokumentasi Utama
- [Arsitektur & Batasan Pengembangan](docs/ARCHITECTURE.md)
- [Kontrak API (`/api/v1`)](docs/API_CONTRACT.md)

## Ringkasan Stack
- **Frontend:** Flutter (Android + Web responsif), Riverpod, GoRouter
- **Backend:** Hono + TypeScript + Drizzle ORM + Zod (Node.js 24, `node:crypto` Argon2id)
- **Database:** Neon PostgreSQL
- **Deploy:** Monorepo Pola B (1 Project Vercel Gabungan) melalui **GitHub Actions → branch `deploy` → Vercel Git Integration**
