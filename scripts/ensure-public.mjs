import { existsSync, mkdirSync, writeFileSync } from 'node:fs';
import { join } from 'node:path';

const publicDir = join(process.cwd(), 'public');
const indexPath = join(publicDir, 'index.html');

if (existsSync(indexPath)) {
  console.log('[ensure-public] public/index.html already exists, skipping placeholder.');
  process.exit(0);
}

mkdirSync(publicDir, { recursive: true });
writeFileSync(
  indexPath,
  `<!DOCTYPE html>
<html lang="id">
<head>
  <meta charset="UTF-8" />
  <meta name="viewport" content="width=device-width, initial-scale=1.0" />
  <title>Bendahara Kopdes — Koperasi Desa Merah Putih Lubuk Ogung</title>
  <style>
    body { font-family: system-ui, sans-serif; background: #fafafa; color: #18181b; display: grid; place-items: center; min-height: 100vh; margin: 0; padding: 1.5rem; }
    .card { max-width: 480px; background: #fff; border: 1px solid #e4e4e7; border-top: 4px solid #b91c1c; border-radius: 12px; padding: 2rem; box-shadow: 0 4px 16px rgba(0,0,0,.05); }
    h1 { margin: 0 0 .5rem; font-size: 1.35rem; color: #991b1b; }
    p { margin: 0 0 1rem; line-height: 1.5; color: #3f3f46; }
    code { background: #f4f4f5; padding: .15rem .4rem; border-radius: 4px; font-size: .9rem; }
  </style>
</head>
<body>
  <main class="card">
    <h1>Bendahara Kopdes</h1>
    <p><strong>Koperasi Desa Merah Putih Lubuk Ogung</strong></p>
    <p>Fondasi API dan deployment Vercel Pola B sudah aktif. Aplikasi Web Flutter akan menggantikan halaman ini secara otomatis setelah modul Flutter selesai dibangun.</p>
    <p>Status API: <a href="/api/v1/health"><code>/api/v1/health</code></a></p>
  </main>
</body>
</html>
`,
  'utf8',
);
console.log('[ensure-public] Created initial public/index.html placeholder.');
