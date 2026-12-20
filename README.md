<p align="center">
  <img src="serversaku/docs/banner.png" alt="ServerSaku — Kelola VPS dari saku kamu" width="100%">
</p>

<h1 align="center">ServerSaku 🐱☕</h1>

<p align="center">
  <b>Kelola VPS lewat SSH langsung dari ponsel.</b><br>
  Dashboard live, terminal, file manager SFTP, AI Ops, dan multi-server dalam satu aplikasi Flutter.
</p>

<p align="center">
  <img alt="Flutter" src="https://img.shields.io/badge/Flutter-3.50-02569B?logo=flutter&logoColor=white">
  <img alt="Dart" src="https://img.shields.io/badge/Dart-3.10-0175C2?logo=dart&logoColor=white">
  <img alt="Android" src="https://img.shields.io/badge/Android-API%2024%2B-3DDC84?logo=android&logoColor=white">
  <img alt="Version" src="https://img.shields.io/badge/versi-1.20.0-C9FF4A">
  <img alt="License" src="https://img.shields.io/badge/lisensi-MIT-yellow">
  <img alt="Gratis" src="https://img.shields.io/badge/harga-gratis-success">
</p>

<p align="center">
  <a href="https://kurohig24.github.io/Server-Saku/">Situs</a> ·
  <a href="#-fitur">Fitur</a> ·
  <a href="#-tampilan">Tampilan</a> ·
  <a href="#-instalasi">Instalasi</a> ·
  <a href="#-tutorial-singkat">Tutorial</a> ·
  <a href="#-dokumentasi">Dokumentasi</a> ·
  <a href="#-donasi">Donasi</a> ·
  <a href="#-build-dari-sumber">Build</a>
</p>

---

## Kenapa ServerSaku?

Server biasanya hanya bisa dikelola dari laptop. ServerSaku memindahkan pekerjaan itu ke saku:
SSH langsung dari ponsel, kredensial tersimpan **lokal** di Android Keystore, dan host key di-*pin*
setelah persetujuan pertama.

- 🔒 **Lokal-first** — tidak ada backend, tidak ada akun, tidak ada data yang dikirim ke server pengembang.
- 📱 **Dibuat untuk HP** — dock bawah di ponsel, rail samping di tablet/foldable.
- 🌙 **Mode gelap default** (bisa diganti), 12 preset tema, Material You.
- 🇮🇩🇬🇧 **Bilingual** Indonesia / English.
- 💸 **Gratis & open source** (MIT).

## ✨ Fitur

### Koneksi & keamanan
- Login SSH (password atau SSH key) dengan **host-key pinning** dan penyimpanan di Keystore.
- Profil server tersimpan: nama, grup, warna, model AI default; bisa banyak server sekaligus.
- Kunci aplikasi (PIN), ekspor/impor konfigurasi terenkripsi (AES-256-GCM + PBKDF2).
- Audit log lokal untuk aksi berisiko (restart, hapus, kill, reboot, backup, …).

### Dashboard & monitoring
- Hostname, IP, OS, uptime, load, CPU, memori, disk, latensi probe, riwayat kesehatan.
- Alert yang bisa ditindak: tombol **Restart**, **Lihat log**, **Snooze** dari notifikasi.
- Monitoring latar belakang (foreground service): interval 1–60 menit, ambang CPU/disk/memori,
  jam tenang, bisukan layanan, alert SSL, dan notifikasi uji.
- Push alert eksternal ke **ntfy**, **Telegram**, atau **webhook**.
- Widget layar utama + Quick Settings tile untuk status server.

### Layanan & proses
- Start / stop / restart unit **systemd** maupun proses non-systemd (deteksi otomatis).
- Panel log per layanan, auto-refresh, pencarian, dan sortir.
- Process manager: SIGTERM/SIGKILL dengan proteksi PID kritis, panel Docker, live stats.

### File & transfer
- File manager **SFTP**: jelajah, cari, pratinjau, editor teks remote dengan deteksi konflik,
  chmod/chown, batch copy/move/hapus, dan folder sampah dengan undo.
- Antrean transfer: upload/download berurutan, progres, jeda, lanjutkan, retry, batal.
- Archive manager: ekstrak `.zip/.tar/.tar.gz/.tar.bz2/.tar.xz/.7z/.gz`, kompres ke TAR.GZ/ZIP.

### Web & situs
- **Web Apps**: WebView + tunnel SSH otomatis untuk port lokal VPS (phpMyAdmin, Cockpit, dll).
- **Website Wizard (Nginx)**: reverse proxy, statis, atau PHP-FPM; deteksi socket PHP;
  SSL Let's Encrypt sekali ketuk.
- **Peta Arsitektur otomatis**: Internet → Domain → Nginx → Situs → Upstream/Container → Database,
  mode Semua Layanan (semua port listening), audit keandalan, blueprint vs realita, paritas
  antar server, ekspor PNG/HTML interaktif, dan "Tanya AI tentang peta".
- **Orientasi pertama kali**: tur 3 halaman (bisa dilewati & dibuka lagi dari
  Setelan → Bantuan) dan contoh peta berisi data fiktif untuk mencoba tanpa VPS.
- Domain & DNS tanpa SSH: A/AAAA/CNAME + propagasi Cloudflare/Google/AdGuard, TXT/MX,
  SPF/DKIM/DMARC, masa berlaku domain (RDAP), sertifikat TLS langsung dari perangkat.
- SSL monitor & SSL otomatis (Certbot + redirect HTTPS + renew + timer).

### AI Ops
- **AI Ops Room** dengan asisten OpenCode & Hermes: chat streaming, konteks server otomatis,
  redaksi rahasia, guardrail lokal, verifikasi hasil perintah, rencana multi-langkah dengan checkpoint,
  kartu aksi (playbook/cron/log), ringkasan sesi, handoff antar agen, panel diff & tabel hasil.
- **Kartu usulan perintah** dengan klasifikasi risiko dan persetujuan sebelum eksekusi.
- **MCP**: kelola server MCP, konfigurasi, dan client.
- **Agen**: supervision, skills, tasks, dan usage pelacakan token/biaya.
- Pustaka prompt pribadi (`{{server}}`, `{{unit}}`), slash commands, lampiran file dari HP.

### Tools server
- **Log viewer**: systemd/file kustom, filter level, live tail, export.
- **Playbooks / runbook**: beberapa langkah sekaligus (shell, restart, cek exit code, tunggu, approval),
  template kesehatan, reload Nginx, bersihkan disk, deploy Laravel; berhenti otomatis saat gagal.
- **Disk Rescue**: pindai disk, journal, cache APT/DNF, Docker, log lama, temp, trash, file besar;
  estimasi ruang kembali + konfirmasi PIN; before/after.
- **VPS Doctor**: load, memori, swap, inode, service gagal, update tertunda, reboot, OOM, NTP,
  error journal → skor 0–100.
- **Backup Center**: restic terenkripsi (lokal/remote rclone), snapshot & restore, retensi 7/4/6,
  jadwal cron harian.
- **Cron scheduler**, **Terminal multi-tab** (ANSI, snippet, tmux), **Transfers**, **Notifications**.

### Paket, database & WordPress
- **App Store 2.0**: 33 paket server di 9 kategori, cari/filter/update, detail + dokumentasi,
  apt/dnf, cek konflik (Nginx vs Apache), post-install enable.
- **App Control Center**: status service, PID/memori/uptime, start/stop/reload, autostart,
  log, port/listener, aksi per aplikasi (tes Nginx, ping MySQL/Redis, Fail2ban, ClamAV, SMART, WireGuard).
- **Database manager**: MySQL/MariaDB & PostgreSQL — daftar + ukuran, user, buat/hapus, query.
- **WP Toolkit**: deteksi WordPress, update plugin/tema/core + skema DB sekali tap (WP-CLI).
- **Deploy App sekali ketuk**: 12 aplikasi Docker Compose (n8n, WordPress, Nextcloud, Gitea,
  Portainer, …) dengan port otomatis, sandi acak, reverse proxy/SSL opsional.
- **Docker lebih dalam**: edit & validasi compose YAML di server, jelajahi/edit file dalam container.

### Multi-server & responsif
- Tab **Semua VPS**: ringkasan rata-rata CPU/memori/disk, jumlah online, kartu per server per grup.
- Master-detail di layar lebar untuk daftar server dan layanan.
- Pintasan papan ketik: `Ctrl/Cmd+1..5`, `F1` / `Shift+/`, `Esc`.

## 📸 Tampilan

| Terang | Gelap |
|---|---|
| <img src="serversaku/docs/screenshots/dashboard-light.jpg" width="300"> | <img src="serversaku/docs/screenshots/dashboard-dark.jpg" width="300"> |
| <img src="serversaku/docs/screenshots/services-light.jpg" width="300"> | <img src="serversaku/docs/screenshots/services-dark.jpg" width="300"> |
| <img src="serversaku/docs/screenshots/web-apps-light.jpg" width="300"> | <img src="serversaku/docs/screenshots/web-apps-dark.jpg" width="300"> |
| <img src="serversaku/docs/screenshots/files-light.jpg" width="300"> | <img src="serversaku/docs/screenshots/files-dark.jpg" width="300"> |

<details>
<summary><b>Lebih banyak screenshot</b> (ops, setelan, login, splash, cron, sheet)</summary>

| Terang | Gelap |
|---|---|
| <img src="serversaku/docs/screenshots/ops-light.jpg" width="300"> | <img src="serversaku/docs/screenshots/ops-dark.jpg" width="300"> |
| <img src="serversaku/docs/screenshots/settings-light.jpg" width="300"> | <img src="serversaku/docs/screenshots/settings-dark.jpg" width="300"> |
| <img src="serversaku/docs/screenshots/login-light.jpg" width="300"> | <img src="serversaku/docs/screenshots/login-dark.jpg" width="300"> |
| <img src="serversaku/docs/screenshots/splash-light.jpg" width="300"> | <img src="serversaku/docs/screenshots/splash-dark.jpg" width="300"> |
| <img src="serversaku/docs/screenshots/cron-light.jpg" width="300"> | <img src="serversaku/docs/screenshots/cron-dark.jpg" width="300"> |
| <img src="serversaku/docs/screenshots/inner-sheet-light.jpg" width="300"> | <img src="serversaku/docs/screenshots/inner-sheet-dark.jpg" width="300"> |

</details>

## 📦 Instalasi

### APK siap pakai (Android 7.0+, API 24+)

Unduh dari **[Releases](https://github.com/kurohig24/Server-Saku/releases)**:

| APK | Untuk perangkat | Ukuran |
|---|---|---|
| `app-arm64-v8a-release.apk` | HP Android modern (64-bit) — **paling umum** | ~28 MB |
| `app-armeabi-v7a-release.apk` | HP/perangkat lama (32-bit) | ~27 MB |
| `app-x86_64-release.apk` | Emulator / Chromebook x86 | ~30 MB |
| `app-release.apk` | Universal (semua ABI, paling besar) | ~76 MB |

1. Unduh APK sesuai perangkatmu.
2. Buka file APK → izinkan **"Instal aplikasi tak dikenal"** untuk aplikasi yang membukanya (Files/Chrome).
3. Pasang, lalu buka ServerSaku.

> Tidak yakin ABI perangkatmu? Pakai `app-release.apk` (universal) atau `app-arm64-v8a-release.apk` untuk HP modern.

## 🚀 Tutorial singkat

1. **Hubungkan VPS** — isi nama server, IP/hostname, username, port, dan password SSH
   (atau pakai SSH key). Tekan **Hubungkan**.
2. **Percayai host key** — cocokkan sidik jari yang tampil dengan yang ada di VPS-mu, lalu
   **Percayai & simpan**. Setelah itu koneksi berikutnya otomatis divalidasi.
3. **Jelajahi dashboard** — metrik CPU/memori/disk/uptime, status layanan, dan aksi cepat
   (terminal, restart, backup DB, log).
4. **Dock bawah** — Dashboard · Layanan · Web · File · AI, plus tombol Setelan.
5. **Deteksi ulang** dari Setelan kalau ada layanan/web app baru di VPS.

Panduan lengkap: **[docs/USER_GUIDE.md](serversaku/docs/USER_GUIDE.md)**

## 📚 Dokumentasi

| Dokumen | Isi |
|---|---|
| [Panduan Pengguna](serversaku/docs/USER_GUIDE.md) | Tutorial tiap fitur: koneksi, file manager, AI, multi-server, setelan |
| [Arsitektur](serversaku/docs/ARCHITECTURE.md) | Struktur kode, alur koneksi, keamanan |
| [Kebijakan Privasi](serversaku/docs/PRIVACY.md) | Data apa yang disimpan (semua lokal) dan izin Android |
| [README proyek](serversaku/README.md) | Daftar fitur detail versi terbaru |

## 💛 Donasi

ServerSaku gratis dan akan tetap gratis. Kalau mau mendukung pengembangan:

<p>
  <a href="https://saweria.co/serversaku"><img alt="Saweria" src="https://img.shields.io/badge/Donasi%20via-Saweria-FFA500?style=for-the-badge"></a>
</p>

Atau scan QRIS:

<p>
  <img src="serversaku/assets/images/qris.png" alt="QRIS ServerSaku" width="260">
</p>

## 🛠 Build dari sumber

Butuh Flutter 3.50+ dan Android SDK.

```bash
cd serversaku
flutter pub get
flutter test
flutter build apk --release
# -> build/app/outputs/flutter-apk/app-release.apk
```

APK per ABI (lebih kecil):

```bash
flutter build apk --release --split-per-abi
```

Pasang ke HP:

```bash
adb install -r build/app/outputs/flutter-apk/app-release.apk
```

## 🤝 Kontribusi

- Laporkan bug / usulkan fitur lewat [Issues](https://github.com/kurohig24/Server-Saku/issues).
- Kirim PR: buat branch dari `main`, jalankan `flutter analyze` dan `flutter test` dulu.
- Jangan sertakan kredensial, keystore, atau data pribadi server di issue/PR.

## 📄 Lisensi

MIT © Sahrul Adami — lihat [serversaku/LICENSE](serversaku/LICENSE).

<p align="center"><i>Dibuat dengan ❤️ di Mataram, Lombok.</i></p>
