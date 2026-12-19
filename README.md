<p align="center">
  <img src="docs/social-preview.png" alt="ServerSaku — Manajemen VPS di saku kamu">
</p>

<h1 align="center">ServerSaku</h1>

<p align="center">
  <b>Kelola VPS lewat SSH langsung dari ponsel.</b><br>
  Dashboard live, file manager SFTP, asisten AI, dan multi-server dalam satu aplikasi Flutter.
</p>

<p align="center">
  <img alt="Flutter" src="https://img.shields.io/badge/Flutter-3.50-02569B?logo=flutter&logoColor=white">
  <img alt="Dart" src="https://img.shields.io/badge/Dart-3.10-0175C2?logo=dart&logoColor=white">
  <img alt="Android" src="https://img.shields.io/badge/Android-API%2024%2B-3DDC84?logo=android&logoColor=white">
  <img alt="License" src="https://img.shields.io/badge/license-MIT-yellow">
</p>

<p align="center">
  <a href="#fitur">Fitur</a> · <a href="#tampilan">Tampilan</a> · <a href="#instalasi">Instalasi</a> ·
  <a href="#dokumentasi">Dokumentasi</a> · <a href="#build">Build</a> · <a href="#kontribusi">Kontribusi</a>
</p>

---

## Kenapa ServerSaku?

Server yang kamu kelola biasanya hanya bisa diakses dari laptop. ServerSaku memindahkan pekerjaan itu ke saku:
koneksi SSH langsung dari ponsel, dengan penyimpanan kredensial lokal dan pinning host key. Tidak ada backend,
tidak ada akun, dan tidak ada data yang dikirim ke server pengembang.

## Fitur

- **Login SSH** — host, port, username, password; host key di-pin setelah pertama kali dipercayai.
- **Dashboard live** — CPU, memori, disk, uptime, hostname, dan riwayat kesehatan.
- **Discovery otomatis** — mendeteksi layanan systemd dan web app (Nginx, dll.) dari server.
- **File manager SFTP** — jelajah, cari seluruh VPS, editor teks remote dengan deteksi konflik, chown, buat folder/file, copy/move/unduh batch, rename, chmod, dan hapus.
- **Server Tools** — log viewer (systemd/file kustom, filter, live tail, ekspor), panel Docker (container, image, compose, stats, shell), dan process manager (cari, sortir, kill aman).
- **Playbooks / runbook** — jalankan beberapa langkah sekaligus (perintah, restart layanan, cek exit code, tunggu, minta persetujuan), dengan template cek kesehatan, reload Nginx, bersihkan disk, dan deploy Laravel. Variabel otomatis di-quote, ada pratinjau, berhenti saat gagal, dan setiap eksekusi masuk audit log.
- **Disk Rescue** — pindai root disk, journal, cache APT/DNF, Docker, log lama, file temp, trash, dan file besar; lihat estimasi ruang kembali, pratinjau perintah, konfirmasi PIN, serta hasil before/after. Tidak ada penghapusan tanpa persetujuan.
- **Alert yang bisa ditindak** — notifikasi layanan mati punya tombol restart, lihat log, dan snooze; alert disk membuka Disk Rescue. Riwayat notifikasi menyediakan aksi cepat, snooze per jenis alert, dan bisukan layanan.
- **App Store 2.0** — 33 paket server dalam 9 kategori, pencarian, filter terpasang/update, versi terpasang & status service, detail aplikasi + dokumentasi, update WP-CLI/Composer, segarkan indeks repo, deteksi konflik, dan copot dengan opsi hapus konfigurasi.
- **VPS Doctor** — satu ketukan untuk memeriksa load, memori, swap, disk & inode, service gagal, update, reboot, container tidak sehat, NTP, OOM, dan error journal, dengan skor 0–100.
- **SSL & domain monitor** — masa berlaku sertifikat, status HTTP, redirect, HSTS, dan issuer per domain; domain disimpan per server dan dicek otomatis di latar belakang.
- **Website Wizard (Nginx)** — buat situs reverse proxy, statis, atau PHP-FPM dengan deteksi socket PHP, SSL Let's Encrypt sekali ketuk, dan log akses/error per situs.
- **Deploy App sekali ketuk** — 12 aplikasi Docker Compose (n8n, WordPress, Nextcloud, Gitea, Portainer, Grafana, dll.) dengan port otomatis, sandi acak, folder data siap tulis, reverse proxy/SSL opsional, dan kontrol container dari HP.
- **Cek Domain & DNS tanpa SSH** — A/AAAA/CNAME beserta propagasi Cloudflare, Google, dan AdGuard; TXT/MX, SPF/DKIM/DMARC, kedaluwarsa domain lewat RDAP, dan sertifikat TLS langsung dari perangkat.
- **Pengingat perpanjangan** — catat jatuh tempo VPS, domain, dan SSL; notifikasi sekali sehari saat masa pengingat tiba, menghormati jam tenang, dengan aksi cepat membuka daftar pengingat.
- **Panel keamanan** — firewall, fail2ban, kebijakan SSH root/password, login gagal 24 jam, login terakhir, port terbuka, update tertunda, dan skor risiko.
- **Antrean transfer SFTP** — unggah/unduh berurutan dengan progres, jeda, lanjutkan dari offset, retry, batal, dan layar antrean khusus.
- **Archive manager** — lihat isi, ekstrak, dan kompres `.zip/.tar/.tar.gz/.tar.bz2/.tar.xz/.7z/.gz` langsung dari file manager.
- **Docker lebih dalam** — edit & validasi compose YAML di server, serta jelajahi dan edit file di dalam container.
- **Audit log lokal** — riwayat aksi berisiko di perangkat dengan filter, salin, dan bersihkan.
- **Asisten AI** — terhubung ke OpenCode di server sendiri; streaming + stop, sesi tersimpan, lampiran file, preview hasil, serta Copilot dengan kartu perintah berlabel risiko dan approval.
- **AI Ops** — MCP Manager untuk OpenCode/Hermes (backup otomatis, transport lokal/remote, env/header, filter tool), MCP Client remote (Streamable HTTP), supervisi sesi & proses agen, pelacakan estimasi token & biaya per model/agen, pengelola skill & dokumen `AGENTS.md`, serta tugas agen terjadwal lewat cron VPS.
- **Multi-server** — ringkasan semua profil, dikelompokkan per grup, dengan grafik kesehatan.
- **Terminal SSH** — multi-tab, tombol ekstra, ukuran font, salin/paste, reconnect, dan sesi `tmux` sekali ketuk.
- **Notifikasi & foreground service** — peringatan layanan mati, CPU/memori/disk tinggi, sertifikat SSL hampir kedaluwarsa, ambang dan interval yang bisa diatur, aksi cepat dari notifikasi, snooze, bisukan layanan, serta riwayat alert.
- **Widget & Quick Settings tile** — status server terakhir di home screen, tile status di panel Quick Settings, dan tombol pasang tile otomatis di Android 13+.
- **Peta Arsitektur otomatis** — diagram berlapis Internet → Domain → Nginx → Situs → Upstream/Container → Database; zoom/pan, detail node dengan aksi cepat, dan ekspor PNG.
- **Responsif tablet & foldable** — rail samping di layar lebar, master-detail server & layanan, pintasan papan ketik (`Ctrl/Cmd+1..5`, `F1`/`Shift+/`, `Esc`), serta semantics/target sentuh 48dp.
- **Donasi** — tombol Saweria (`saweria.co/serversaku`) dan QRIS di layar Tentang.
- **Personalisasi** — Material You dinamis, mode gelap (default untuk instalasi baru; preferensi lama tetap dihormati), bahasa Indonesia/Inggris, dock neobrutalis 5 tab + aksi cepat.
- **Portabilitas** — ekspor/impor konfigurasi terenkripsi (AES-256-GCM + PBKDF2-SHA256).
- **Baru di 1.18.1** — Splash screen lebih cepat: splash native tanpa bitmap penuh, inisialisasi notifikasi tidak menahan frame pertama, dan durasi minimum splash dipangkas.
- **Baru di 1.18.0** — AI Ops: MCP Manager & Client, supervisi agen, pemakaian & biaya AI, skill & AGENTS.md, tugas agen terjadwal; mode gelap menjadi tema default.
- **Baru di 1.17.0** — Peta Arsitektur otomatis yang bisa di-zoom dan diekspor PNG, fondasi responsif tablet/foldable dengan rail samping dan master-detail server & layanan, pintasan papan ketik, aksesibilitas, serta donasi Saweria di layar Tentang.
- **1.16.0** — Website Wizard (statis/PHP/proxy + SSL + log per situs), deploy 12 aplikasi Docker Compose sekali ketuk, cek Domain & DNS tanpa SSH, pengingat perpanjangan VPS/domain/SSL, splash lebih cepat (maks. 6 detik), serta UI glassmorphism hangat.
- **1.14.0** — Playbooks/runbook dengan template dan variabel, aksi alert langsung dari notifikasi, dan Disk Rescue dengan pemindaian ruang + pembersihan teraudit.
- **1.13.0** — App Control Center, agen AI kedua (Hermes), pusat backup, auto-install SSL, push alert per kanal, dan tunnel web.
- **1.11.0** — App Store 2.0: 33 aplikasi, kategori, filter, versi & status service, detail aplikasi, update tool custom, purge, dan pre-install check.
- **Baru di 1.6.8** — Bubble AI Assistant fase tidak lagi menampilkan indikator menulis/fase lama setelah proses selesai.
- **Baru di 1.6.7** — Bubble AI Assistant fase selalu bisa dibuka (log proses) saat ada aktivitas; ikon fase di log proses kini bisa diklik untuk membuka detail fase.
- **Baru di 1.6.5** — Bubble AI Assistant bisa diklik untuk membuka Log proses (fase + detail aktivitas, live).
- **1.6.4** — Folder awal File manager mengikuti home directory user SSH (tidak lagi error `No such file` di `/root`), plus 6 tema warna: Saku, Samudra, Hutan, Senja, Lavender, dan Tengah malam.
- **1.6.3** — Bubble AI Assistant menampilkan tahap kerja (Berpikir, Membaca, Menulis, Membangun, Menjalankan) dengan durasi berjalan seperti ChatGPT/Claude.
- **1.6.2** — Panel keamanan dan VPS Doctor lebih andal saat banyak sesi SSH berjalan bersamaan; error `open failed` ditangani dengan pembatasan sesi dan retry otomatis.
- **1.6.1** — Label tombol perintah cepat di atas Terminal kini terbaca jelas di tema terang dan gelap.
- **1.6.0** — Monitoring latar belakang & alert, antrean transfer SFTP, archive manager, VPS Doctor, SSL & domain monitor, panel keamanan, Docker compose/file container, dan audit log lokal.
- **1.5.0** — **Server Tools** (log viewer, panel Docker, process manager), SFTP dengan editor teks remote + batch action, terminal dengan extra keys/tmux/font, **Quick Settings tile**, AI Copilot dengan approval perintah, dan UI yang lebih modern (kartu lembut, gradien, tipografi baru).
- **1.4.4** — AI Command Copilot dengan usulan perintah SSH, pilihan effort model (Low/Medium/High), catatan konteks per server, perbaikan warna AI Chat mode gelap, serta ikon dan label launcher baru **Server Saku**.
- **1.4.3** — Analisis dokumen AI lebih cepat (file diekstrak ke teks di VPS, tunggu hingga 15 menit) dan widget neobrutalis berwarna dengan 3 gambar kucing statis: widget Status, Aksi Cepat, dan Teman Kucing.
- **1.4.1** — Preview output AI langsung di bubble chat (gambar, video, PDF, teks/kode, dokumen Office) dan file hasil tersimpan otomatis di folder `Download/Server Saku` di file manager perangkat.
- **1.4.0** — AI dengan banner kesehatan model, aksi per pesan (salin/bacakan/buat ulang/edit/hapus), ekspor Markdown, pencarian riwayat, estimasi token, tabel & blok kode, serta preset gaya jawaban. Setelan kini berkelompok dan bisa dicari, dengan halaman Notifikasi, Widget, PIN, Server, dan Diagnostik.
- **1.3.0** — PIN lock, cek update GitHub Releases, widget dengan indikator data basi & pilih server, AI markdown/copy/stop, serta trash + multi-pilih file.

## Tampilan

| Dashboard | AI Assistant |
|---|---|
| <img src="docs/screenshots/01-dashboard.png" alt="Dashboard ServerSaku"> | <img src="docs/screenshots/02-ai-chat.png" alt="AI Assistant"> |

| File browser | Semua VPS |
|---|---|
| <img src="docs/screenshots/03-file-browser.png" alt="File browser SFTP"> | <img src="docs/screenshots/04-all-servers.png" alt="Dashboard multi-VPS"> |

| Setelan | Video promo |
|---|---|
| <img src="docs/screenshots/05-settings.png" alt="Halaman setelan"> | [Tonton Reels 36 detik](docs/promo/serversaku-reels.mp4) ([subtitle](docs/promo/serversaku-reels.srt)) |

Ilustrasi maskot, ikon launcher, dan splash dibuat khusus untuk ServerSaku oleh Sahrul Adami.

## Instalasi

Unduh APK release terbaru dari halaman [Releases](../../releases), lalu:

1. Buka file APK di Android (Android 8+ / API 24 ke atas).
2. Izinkan *Install unknown apps* jika diminta.
3. Buka ServerSaku, masukkan IP/host, port, username, dan password SSH.
4. Percayai sidik jari host key saat dialog konfirmasi muncul.
5. Selesai — dashboard akan menampilkan metrik langsung dari server.

> Kredensial hanya disimpan di perangkat. Jangan gunakan ServerSaku pada komputer bersama.

## Dokumentasi

- [Panduan pengguna](docs/USER_GUIDE.md)
- [Arsitektur & alur data](docs/ARCHITECTURE.md)
- [Keamanan](docs/SECURITY.md)
- [Kebijakan privasi](docs/PRIVACY.md)
- [Catatan rilis](CHANGELOG.md)
- [Panduan rilis & Play Store](docs/RELEASE.md)
- [Kontribusi](CONTRIBUTING.md)

## Build

```bash
cd app
flutter pub get
flutter analyze
flutter build apk --release       # APK signed (butuh key.properties)
flutter build appbundle --release # AAB untuk Play Console
```

Untuk build release, salin `android/key.properties.example` menjadi `android/key.properties` dan berikan path keystore milikmu.
Kunci upload **tidak** disimpan di repository ini. Lihat [docs/RELEASE.md](docs/RELEASE.md).

## Kontribusi

Kontribusi welcome — lihat [CONTRIBUTING.md](CONTRIBUTING.md). Sebelum membuka PR, jalankan `flutter analyze`
dan pastikan tidak ada error/warning. Jangan pernah commit kredensial, keystore, atau file `.env`.

## Lisensi & kredit

MIT — lihat [LICENSE](LICENSE). Dibuat oleh **Sahrul Adami** (Ngopi Dev). Maskot kucing ServerSaku adalah karya orisinal untuk proyek ini.
