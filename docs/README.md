# Situs ServerSaku

Situs statis promosi & informasi: HTML + CSS + JS vanilla, tanpa build step.
Di-deploy ke GitHub Pages langsung dari folder `docs/` di branch `main`.

## Struktur

```
docs/
├── index.html        landing (ID)
├── pasang.html       panduan pasang + pemilih ABI + checksum
├── donasi.html       Saweria + QRIS
├── tentang.html      info aplikasi, tautan, kredit
├── privasi.html      kebijakan privasi
├── changelog.html    rilis (ditarik dari GitHub API)
├── en/               versi Inggris dari kelima halaman
├── demo/peta.html    Peta Arsitektur contoh (dihasilkan, jangan diedit manual)
└── assets/
    ├── styles.css    token kaca + tema terang/gelap
    ├── app.js        tema, tab, misi demo, rilis, ABI, salin
    ├── cat*.png      ikon kucing (merek + favicon)
    ├── qris.png      kode QRIS halaman donasi
    ├── og.png        gambar pratinjau sosial 1200×630
    ├── fonts/        Bricolage Grotesque + DM Sans (OFL)
    └── shots/        screenshot aplikasi (dihasilkan dari preview test)
```

## Regenerasi aset

Semua aset berasal dari kode aplikasi, bukan digambar manual.

```bash
cd serversaku

# Demo peta + jembatan misi → /tmp/opencode/site-demo/peta.html
flutter test test/preview/site_demo_export_test.dart
cp /tmp/opencode/site-demo/peta.html ../docs/demo/peta.html

# Screenshot layar (terang) → /tmp/opencode/site-shots
flutter test test/preview/site_shots_test.dart
cp /tmp/opencode/site-shots/*.png ../docs/assets/shots/

# Gambar OG 1200×630 → /tmp/opencode/site-og/og.png
flutter test test/preview/site_og_export_test.dart
cp /tmp/opencode/site-og/og.png ../docs/assets/og.png
```

Font disalin dari `serversaku/assets/fonts`.

## Hal yang perlu diisi manual

- **GoatCounter**: daftar gratis di [goatcounter.com](https://www.goatcounter.com), lalu ganti
  `https://serversaku.goatcounter.com/count` di setiap halaman dengan kode milikmu.
- **Checksum APK**: `data-checksum` di `pasang.html` dan `en/pasang.html` adalah SHA-256 rilis
  saat halaman ini dibuat. Perbarui tiap rilis baru (nilai ada di catatan rilis GitHub).
- **Alamat absolut**: canonical, `og:image`, dan `sitemap.xml` memakai
  `https://kurohig24.github.io/Server-Saku/`. Jika domain sendiri dipasang, ganti di semua
  halaman + `sitemap.xml` + `robots.txt`.

## Deploy

1. Repo → Settings → Pages → Source: **Deploy from a branch**, branch `main`, folder **/docs**
   (sekali saja; bisa juga lewat API `POST /repos/{owner}/{repo}/pages`).
2. Push perubahan di `docs/` ke `main`; GitHub Pages menerbitkannya otomatis.
3. URL: <https://kurohig24.github.io/Server-Saku/>.

`.nojekyll` disertakan supaya GitHub Pages menyajikan file apa adanya tanpa proses Jekyll.

## Prinsip

- Tanpa framework, tanpa CDN, tanpa cookie.
- Font self-host; satu-satunya skrip pihak ketiga adalah GoatCounter.
- Konten harus tetap terbaca tanpa JavaScript (animasi reveal hanya aktif dengan `.js`).
- Semua animasi menghormati `prefers-reduced-motion`.
