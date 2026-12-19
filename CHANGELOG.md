# Changelog

## 1.18.1 (40) — 2026-12-19

- **Splash & startup lebih cepat** — inisialisasi UI mode dan plugin notifikasi tidak lagi menahan frame pertama; notifikasi tetap diproses setelah UI tampil.
- Splash native tidak lagi mendekode bitmap penuh 1080×2340 (2.7 MB); latar solid `#0B4E78`, ikon splash sistem Android 12+ dipertahankan, dan mode gelap `values-night-v31` ditambahkan.
- Durasi splash Flutter dipercepat: minimum 450 ms (dari 1200 ms), progress 800 ms, fallback 4 detik (dari 6 detik), dengan `RepaintBoundary` untuk cakram kaca.
- 195 tes lulus; `flutter analyze` tanpa error/warning baru.

## 1.18.0 (39) — 2026-12-19

- **AI Ops** — pusat kendali baru di menu Ops yang menyatukan enam layar lokal-first lewat SSH.
- **MCP Manager** — kelola server MCP OpenCode (JSONC `mcp.servers` V2 atau format V1) dan Hermes (`~/.hermes/config.yaml` lewat Python + PyYAML di VPS), dengan tambah/edit/hapus/toggle, backup `.serversaku.bak`, transport lokal (stdio) atau remote (HTTP), environment, header, dan filter tool.
- **MCP Client** — koneksi Streamable HTTP JSON-RPC langsung dari perangkat untuk `initialize`, `tools/list`, dan `tools/call`, lengkap dengan editor argumen JSON dan tampilan skema input. Server lokal tetap dipanggil lewat agen OpenCode/Hermes.
- **Supervisi Agen** — pantau proses OpenCode/Hermes di VPS, hentikan proses (SIGTERM/SIGKILL), serta daftar sesi OpenCode dengan aksi interrupt dan hapus.
- **Pemakaian & Biaya AI** — catat pemakaian otomatis dari chat OpenCode dan Hermes, estimasi token dan biaya, ringkasan hari ini/7 hari/30 hari/semua, grafik 7 hari, rincian per model & per agen, dan riwayat terbaru.
- **Skill & AGENTS.md** — buat, ubah, dan hapus skill agen OpenCode/Hermes, serta kelola dokumen instruksi `AGENTS.md`, `SOUL.md`, `MEMORY.md`, dan `USER.md`.
- **Tugas Agen Terjadwal** — jadwalkan prompt OpenCode/Hermes lewat cron VPS dengan preset harian/tiap jam/mingguan/custom, toggle, jalankan sekarang, log, dan sinkronisasi crontab aman bertanda `# serversaku-agent:<id>`.
- **Mode gelap default** — instalasi baru langsung memakai tema gelap; preferensi pengguna lama tetap dihormati.
- **Bilingual ID/EN** — seluruh teks baru tersedia dalam Bahasa Indonesia dan Inggris.
- 15 tes baru untuk parser JSONC/MCP, estimasi token & biaya, normalisasi cron, keamanan baris cron, dan persistensi (total **195 tes lulus**); `flutter analyze` tanpa error/warning.

## 1.17.0 (38) — 2026-12-19

- **Peta Arsitektur otomatis** — layar baru di Ops memetakan alur Internet → Domain → Nginx → Situs → Upstream/Container → Database dari data `NginxService`, `DiscoveryService`, `DockerService`, dan daftar layanan. Node bisa diketuk untuk detail fakta & aksi cepat (buka Nginx, Docker, Web Apps, DNS, Layanan), peta bisa di-zoom/geser dan di-reset, serta diekspor sebagai PNG lewat `RepaintBoundary`.
- **Fondasi responsif tablet & foldable** — breakpoint compact `<600`, medium `600–839`, expanded `≥840`; `AppSideRail` menggantikan dock bawah di layar lebar. Daftar server memakai master-detail dengan metrik dan grafik riwayat; daftar layanan memakai master-detail dengan panel log yang bisa dimuat ulang.
- **Pintasan papan ketik & aksesibilitas** — `Ctrl/Cmd+1..5` berpindah tab, `F1`/`Shift+/` membuka daftar pintasan, `Esc` menutup fokus/dialog; semantics label/selected pada rail dan kartu terpilih serta target tombol 48dp.
- **Donasi Saweria** — kartu tombol di layar Tentang membuka `https://saweria.co/serversaku` di browser, dengan indikator loading dan pesan gagal; QRIS tetap tersedia.
- **UI/tema** — tetap glassmorphism hangat, bilingual ID/EN, tanpa dependensi baru dan tanpa paywall.
- 11 tes baru untuk breakpoint/rail/master-detail, penyusun graf & layout peta, serta tombol Saweria; total **180 tes lulus** dan `flutter analyze` tanpa error/warning.

## 1.16.0 (37) — 2026-12-18

- **Website Wizard (Nginx)** — buat situs **reverse proxy**, **statis**, atau **PHP-FPM** langsung dari HP. Socket PHP-FPM dideteksi otomatis, document root dan halaman awal dibuat, path socket divalidasi (menolak `..`), dan `fastcgi_pass` memakai prefix `unix:` yang benar.
- **SSL & log per situs** — terbitkan Let's Encrypt sekali ketuk untuk situs yang baru dibuat, lalu lihat log akses/error masing-masing situs dari bottom sheet.
- **Deploy App sekali ketuk** — katalog 12 aplikasi Docker Compose (n8n, Uptime Kuma, Gitea, WordPress, Nextcloud, Portainer, Grafana, Node-RED, Vaultwarden, Ghost, Metabase, code-server). Cek Docker/Compose, saran port bebas, sandi acak, folder data `./data` yang dibuat dan diberi izin tulis, reverse proxy + SSL opsional, serta daftar app terpasang dengan start/stop/restart/log/hapus.
- **Cek Domain & DNS tanpa SSH** — A/AAAA/CNAME lewat DNS-over-HTTPS Cloudflare, Google, dan AdGuard beserta perbandingan propagasi dan latensi; TXT/MX, SPF, DKIM (8 selector umum), dan DMARC; masa berlaku domain + registrar lewat RDAP; masa berlaku sertifikat TLS port 443 dengan parser DER X.509 bawaan (tanpa paket tambahan).
- **Pengingat Perpanjangan** — simpan item VPS, domain, dan SSL dengan tanggal jatuh tempo, opsi pengingat 3/7/14/30 hari, dan catatan. Notifikasi dicek sekali sehari per item, menghormati jam tenang, dan aksi **Lihat pengingat** membuka layar pengingat.
- **Splash lebih cepat** — bootstrap paralel dengan timeout per pembacaan, progress ditahan di 92% sampai data siap, batas keras 6 detik, dan tugas latar belakang (cek update, audit, pengingat) dijalankan setelah UI tampil.
- **UI glassmorphism hangat** — Bricolage Grotesque + DM Sans, palet kaca terang/gelap, ikon launcher & widget diperbarui, dan halaman pratinjau untuk QA visual.
- 169 tes lulus (termasuk tes baru untuk deploy, DNS/X.509, pengingat, dan wizard Nginx); `flutter analyze` tanpa error/warning.

## 1.15.0 (36) — 2026-12-16

- **Konteks server otomatis + redaksi rahasia** — ringkasan profil, metrik terakhir, layanan, domain, alert, ambang, dan catatan server disisipkan ke prompt. Password, token, bearer, private key, SSH key, dan kredensial URL disamarkan sebelum dikirim ke AI.
- **Verifikasi otomatis** — setelah perintah dijalankan dari Copilot atau rencana, aplikasi memilih cek yang relevan (`systemctl is-active`, `nginx -t`, `docker inspect`, `test -d`, `ufw status`, `command -v`) dan menandai hasilnya berhasil/perlu dicek.
- **Guardrail lokal** — pola wajib seperti `rm -rf /`, `mkfs`, `dd if=`, dan fork bomb, ditambah pola milik pengguna. Setiap blokir dicatat di audit log.
- **Rencana multi-langkah** — kartu rencana dengan progres per langkah, konfirmasi tiap langkah, PIN untuk risiko tinggi, berhenti di kegagalan pertama, dan tombol hentikan.
- **Kartu aksi terstruktur** — membuka Playbooks, Cron, Logs dengan unit terkait, Disk Rescue, Layanan, File, Terminal, atau Web langsung dari jawaban AI.
- **Kompaksi sesi** — sesi panjang diringkas otomatis; ringkasan disimpan per sesi dan dipakai sebagai konteks awal.
- **Tanya lintas VPS** — bandingkan metrik lokal semua profil tersimpan tanpa membuka koneksi SSH tambahan.
- **Handoff agen** — OpenCode ↔ Hermes membawa ringkasan percakapan saat berganti agen.
- **Pustaka prompt pribadi** — simpan, ubah, dan hapus prompt dengan variabel `{{server}}`, `{{unit}}`, dan `{{path}}`.
- **Panel artefak** — diff berwarna dengan label pratinjau dan tabel hasil yang bisa diurutkan per kolom.
- 17 tes baru untuk guardrail, redaksi, template prompt, kompaksi, parser rencana/aksi/tabel, dan serialisasi ringkasan sesi (total 80 tes).

## 1.14.0 (35) — 2026-12-09

- **Playbooks / runbook** — jalankan beberapa langkah berurutan: perintah shell, restart/reload layanan systemd, cek exit code, tunggu, dan langkah persetujuan manual.
- Template bawaan: cek kesehatan cepat, uji + reload Nginx, bersihkan disk aman, dan deploy Laravel. Template bisa diduplikasi lalu diubah.
- **Variabel** — `{{path}}`, `{{branch}}`, dan variabel lain diisi saat dijalankan dan di-quote otomatis sebelum masuk perintah.
- **Pratinjau (dry-run)** sebelum eksekusi, berhenti otomatis di langkah pertama yang gagal, tombol hentikan setelah langkah berjalan, dan output live.
- Playbook kustom bisa dibuat, diedit, diurutkan ulang, dan dihapus dari Ops → Playbooks; langkah berisiko meminta konfirmasi + PIN. Semua eksekusi dicatat di audit log.
- **Alert yang bisa ditindak** — notifikasi layanan mati menampilkan tombol Restart, Lihat log, dan Snooze (hingga 3 aksi di Android).
- Riwayat notifikasi punya aksi cepat lengkap: restart layanan, buka log unit terkait, buka Disk Rescue, cek SSL, snooze 1 jam, dan bisukan layanan.
- **Snooze & mute** disimpan di perangkat; layanan yang dibisukan dilewati saat pengecekan alert. Restart layanan custom memakai perintah restart milik layanan tersebut.
- **Disk Rescue** — pindai pemakaian root, journal systemd, cache APT/DNF, Docker reclaimable, log rotasi, file temp lama, trash, dan file besar (maks. 20 hasil).
- Setiap kandidat menampilkan estimasi ruang yang bisa kembali, pratinjau perintah, dan status aman/hati-hati. Perintah pembersihan memakai daftar tetap yang teraudit; file besar hanya dihapus per pilihan eksplisit.
- Konfirmasi PIN untuk pembersihan destruktif, progres pembersihan, dan ringkasan ruang sebelum/sesudah.
- Tes baru untuk runner playbook, substitusi variabel, serialisasi, parser Disk Rescue, dan pemetaan aksi alert (total 63 tes).

## 1.13.0 (34) — 2026-12-08

- **App Control Center** — setiap aplikasi terpasang punya tombol Kelola: status service systemd (PID, memori, uptime), start/stop/restart/reload/autostart, log journalctl, port & listener, info runtime, aksi cepat per aplikasi, preset Terminal, dan Web UI lokal lewat tunnel SSH.
- **Hermes Agent** — agen NousResearch sebagai pilihan kedua di samping OpenCode, dengan pemasangan otomatis, pengaturan model/provider/API key, doctor, dan chat streaming yang bisa dilanjutkan.
- **Backup Center** — backup terenkripsi restic (lokal atau remote rclone), snapshot + restore, retensi 7/4/6, jadwal cron, dan log backup.
- **SSL Otomatis** — terbitkan Let's Encrypt via Certbot untuk domain Nginx, redirect HTTPS, uji & renew, dan status certbot.timer.
- **Push alert eksternal** — kirim alert CPU, disk, memori, layanan, dan SSL ke ntfy, Telegram, atau webhook; token disimpan di Android Keystore.
- **Tunnel web** — buka Web UI lokal (phpMyAdmin, Cockpit) lewat tunnel SSH tanpa membuka port ke internet.

## 1.11.0 (33) — 2026-12-07

- **App Store 2.0** — katalog diperluas dari 15 menjadi **33 aplikasi** dalam 9 kategori: Web, Database, Runtime, DevOps, Keamanan, Monitoring, Backup, Jaringan, dan Utilitas.
- Aplikasi baru: phpMyAdmin, Composer, Python 3, Go, OpenJDK 17, Docker Compose, rclone, restic, ncdu, btop, smartmontools, ClamAV, Lynis, WireGuard, Cockpit, jq, tmux, dan Build Essential.
- Pencarian dan filter kategori, serta filter **Terpasang** dan **Ada update** dengan jumlah aplikasi.
- Kartu aplikasi menampilkan versi terpasang, status service systemd, dan badge update.
- **Detail aplikasi** — deskripsi, paket apt/dnf, versi, status service, dokumentasi resmi, catatan pasca-pasang, salin nama paket, serta aksi pasang/update/copot.
- **Update tool custom** — WP-CLI dan Composer kini bisa diperbarui dari aplikasi.
- **Segarkan indeks repo** (`apt-get update` / `dnf makecache`) sebelum mengecek update.
- **Copot + hapus konfigurasi** (purge) untuk apt, terpisah dari copot biasa.
- **Pre-install check** — mendeteksi konflik Nginx vs Apache sebelum pemasangan.
- **Post-install** — service systemd diaktifkan otomatis bila tersedia; PostgreSQL di RHEL/Rocky/Alma dijalankan `postgresql-setup --initdb`.
- Perbaikan metadata paket: UFW hanya untuk apt, EPEL untuk phpMyAdmin/Certbot/Lynis, catatan MariaDB/Redis/Docker/Fail2ban.
- Status terpasang, versi, dan service diambil dalam satu perintah SSH agar katalog besar tetap ringan; pengecekan update dibatasi dan tahan gagal.

## 1.10.0 (32) — 2026-12-07

- **Nginx Site Manager** — daftar vhost standar (`sites-available`, `sites-enabled`, `conf.d`), aktif/nonaktif, hapus, tambah reverse proxy + WebSocket, reload dengan `nginx -t`. Vhost panel tetap read-only.
- **Database lanjutan** — ekspor `.sql` ke folder Documents, impor `.sql` via SFTP, query console dengan konfirmasi untuk statement yang menulis data, kelola grant/revoke, buat/hapus user, ganti password.
- **App Store lanjutan** — deteksi paket yang bisa di-update, update satuan atau semua, uninstall, log instalasi realtime dari server.
- **WP Toolkit lanjutan** — daftar plugin/tema + update satuan, maintenance mode, buat situs WordPress baru lengkap dengan database dan vhost Nginx opsional.
- **Tema & font** — warna aksen kustom, 6 pasangan font, pratinjau tema full-screen sebelum diterapkan.
- **Animasi** — transisi halaman fade, kartu mengecil saat ditekan, skeleton shimmer.

## 1.9.1 (31) — 2026-12-05

- **Chatbot-only** — eksperimen kantor 3D Claw3D dihapus (layar, service, adapter, route, entri Setelan); tab AI kembali langsung membuka chatbot.
- **Install OpenCode** — tombol di Setelan → Control Panel tetap dipertahankan agar chatbot bisa dipasang & dihubungkan otomatis di VPS.

## 1.9.0 (30) — 2026-12-04

- **AI Ops Room** — ruangan agen 2.5D isometrik, gerak mengikuti `AiPhaseEvent` OpenCode; dirender di device, eksekusi tetap di VPS.
- **Install OpenCode** — tombol di Setelan → Control Panel: pasang otomatis via SSH, jalankan `opencode serve`, verifikasi `/api/model`, audit log.

## 1.8.4 (29) — 2026-12-03

- Hilangkan **button aksi cepat** di dock; rapikan dock + tombol.

## 1.8.3 (28) — 2026-12-03

- Hilangkan **Layanan & web app** + **Web app** di Setelan.
- **Preset Firewall** berwarna + teks.
- **confirmRisk app-wide 100%** (`showDialog<bool>`=0); **snack app-wide 100%**.

## 1.8.2 (27) — 2026-12-03

- **snack app-wide 100%** + **confirmRisk app-wide** (simple + kustom konten + type-to-confirm `_remove` + docker `_confirm`); skeleton + a11y.

## 1.8.1 (26) — 2026-12-03

- **Sweep app-wide** — snackbar konsisten (`snack`), `confirmRisk` untuk dialog berisiko, skeleton, aksesibilitas/responsif.

## 1.8.0 (25) — 2026-12-03

- **Skeleton loader** — shimmer `Skeleton`/`SkeletonCard` saat data memuat.
- **Konfirmasi konsisten** — `confirmRisk` untuk aksi berisiko + **pengaman SSH** (tidak kunci port 22).
- **Haptic + feedback** — `snack` konsisten; **aksesibilitas** (Semantics) + **responsif** (Wrap).
- **Firewall** — **preset aman** (SSH-only, Web, Web+SMTP); **reset aman** tetap buka SSH + enable; **filter & jumlah aturan**.

## 1.7.2 (24) — 2026-12-03

- **Firewall layout** — tombol "Nonaktifkan" tidak lagi terpotong; tombol wrap otomatis & lebih pendek.
- **Versi Setelan** — teks versi tidak lagi hardcoded `1.4.5`; dibaca runtime dari `pubspec.yaml` + build number.

## 1.7.1 (23) — 2026-12-03

- **Firewall UI** — panel keamanan kini interaktif: status UFW, daftar aturan, tambah aturan (allow/deny port), aktifkan/nonaktifkan firewall, reset.

## 1.7.0 (22) — 2026-12-02

- **SSH Key login** — perbaikan di halaman login: auth pakai Ed25519 Keystore, password opsional, validasi key ada, audit log login.
- **Permission/role** — mengikuti SSH user/root: deteksi root/sudo/docker, tampil di Control Panel; server tetap enforce.
- **Rate limit** — lockout bertahap PIN + impor konfigurasi terenkripsi; salt acak kriptografis.
- **Control Panel** — Setelan diperkaya: permission, SSH key, PIN, rate limit, audit, update.
- **Bug update** — notifikasi update selalu muncul diperbaiki; `currentVersion` tidak lagi hardcoded `1.4.5`.
- **Versi** — teks versi Tentang dibaca runtime dari `pubspec.yaml`, tidak hardcoded; versi app tidak bisa diubah manual.


## 1.6.8 (21) — 2026-12-01

- **AI Assistant** — bubble fase tidak lagi menampilkan indikator menulis/fase lama setelah proses selesai; fase hanya aktif saat AI benar-benar berjalan.
- **AI Assistant** — iklik fase pada log proses tetap berfungsi untuk Berpikir, Membaca, Menulis, Membangun, dan Menjalankan.

## 1.6.7 (20) — 2026-12-01

- **AI Assistant** — bubble fase selalu tampil (atau ikon fase-nya bisa diklik) saat ada proses AI berjalan atau fase sudah tercatat, sehingga fase yang sedang dikerjakan bisa dibuka kembali dari proses ke proses.
- **AI Assistant** — ikon fase pada log proses sekarang bisa diklik untuk membuka detail fase.

## 1.6.5 (18) — 2026-12-01

- **AI Assistant** — bubble jawaban bisa diklik untuk membuka **Log proses**: daftar fase berturut-turut (Berpikir, Mengunggah, Membaca, Menulis, Membangun, Menjalankan) berisi detail tool/perintah/teks yang sedang diproses, live-otomatis.
- **AI Assistant** — detail tool diambil dari input tool (perintah bash, path file, pola grep, URL) sehingga proses yang sedang berjalan jelas.

## 1.6.4 (17) — 2026-12-01

- **File manager** — folder awal kini mengikuti home directory user SSH, bukan hardcoded `/root`. Login sebagai user biasa tidak lagi menampilkan `SftpStatusError: No such file (code 2)`.
- **File manager** — pesan error lebih jelas saat folder tidak ditemukan, izin ditolak, atau server menolak sesi SSH baru.
- **Tema warna** — pilih palet dari Pengaturan: Saku, Samudra, Hutan, Senja, Lavender, dan Tengah malam. Tema berlaku di mode terang dan gelap, termasuk latar, kartu, input, dialog, dan gradasi hero.

## 1.6.3 (16) — 2026-12-01

- **AI Assistant** — bubble jawaban kini menampilkan tahap kerja langsung seperti ChatGPT/Claude: Berpikir, Mengunggah, Membaca, Menulis, Membangun, atau Menjalankan, lengkap dengan durasi berjalan dalam detik.
- **AI Assistant** — tahap berubah otomatis mengikuti aktivitas OpenCode (membaca file, menjalankan tool, menulis jawaban), sehingga proses yang dikerjakan selalu terlihat.
- **AI Assistant** — spinner tunggal diganti pil status beranimasi dengan ikon dan timer per detik.

## 1.6.2 (15) — 2026-12-01

- **Panel keamanan & VPS Doctor** — tidak lagi gagal dengan pesan `SSHChannel OpenError(2: open failed)`.
- **SshService** — jumlah sesi SSH pendek yang berjalan bersamaan dibatasi, dan kegagalan membuka kanal dicoba ulang otomatis dengan jeda singkat. Ini mencegah server menolak sesi saat terminal, log live, dashboard, dan panel keamanan berjalan bersamaan.
- **Pesan error** — kalau server tetap menolak sesi baru, pengguna mendapat penjelasan yang jelas untuk menutup terminal/log live lain lalu memeriksa ulang.

## 1.6.1 (14) — 2026-12-01

- **Terminal** — deretan perintah cepat di atas layar (htop, top, uptime, df -h, free -h, ss, journalctl) kini memakai latar, border, dan warna teks eksplisit sehingga labelnya terbaca di tema terang maupun gelap.
- **Terminal** — tinggi baris perintah cepat ditambah agar label tidak terpotong dan area sentuh lebih nyaman.

## 1.6.0 (13) — 2026-12-01

- **Monitoring latar belakang & alert** — interval cek 1–60 menit, ambang CPU/disk/memori yang bisa diatur, alert sertifikat SSL, jam tenang, dan tombol notifikasi uji. Memakai foreground service yang sudah ada.
- **Antrean transfer SFTP** — unggah/unduh dijalankan berurutan lewat satu antrean dengan progres langsung, jeda, lanjutkan dari offset, retry, batal, dan layar antrean khusus.
- **Archive manager** — lihat isi arsip, ekstrak `.zip/.tar/.tar.gz/.tar.bz2/.tar.xz/.7z/.gz` di tempat, dan kompres pilihan menjadi TAR.GZ atau ZIP.
- **VPS Doctor** — laporan kesehatan sekali ketuk: load, memori, swap, disk & inode, service gagal, update tertunda, reboot, container tidak sehat, NTP, OOM, dan error journal, lengkap dengan skor 0–100.
- **SSL & domain monitor** — masa berlaku sertifikat, status HTTP, redirect, HSTS, dan issuer per domain; disimpan per server dan dicek otomatis di latar belakang.
- **Panel keamanan** — status firewall & fail2ban, kebijakan root/password SSH, login gagal 24 jam, login terakhir, port terbuka, update tertunda, dan skor risiko.
- **Docker lebih dalam** — edit & validasi compose YAML di server, serta jelajahi, edit, buat, dan hapus file di dalam container yang berjalan.
- **Audit log lokal** — aksi berisiko (layanan, container, compose, kill proses, hapus file, arsip, edit compose/file container, reboot, backup) dicatat di perangkat dengan filter, salin, dan bersihkan.
- **File manager** — memakai satu klien SFTP bersama dengan antrean transfer, plus aksi arsip di menu item dan batch.

## 1.5.1 (12) — 2026-12-01

- **Terminal** — tombol extra-key kini punya kontras lebih kuat, area sentuh lebih besar, dan label yang jelas di tema terang maupun gelap.
- **Terminal** — tombol yang nonaktif tetap terlihat saat shell sedang menyambung, tidak lagi memudar hampir hilang.

## 1.5.0 (11) — 2026-12-01

- **Server Tools** — hub operasional baru di dashboard dan Setelan:
  - **Log viewer**: sumber systemd/journal atau file kustom, snapshot 500 baris, live tail lewat SSH, filter level, pencarian, pause, salin, dan ekspor `.log`.
  - **Panel Docker**: deteksi Docker, daftar container/image/compose, start/stop/restart/pause/hapus dengan konfirmasi, log, stats, prune, dan shell masuk container.
  - **Process manager**: pencarian, sortir CPU/RAM/PID, auto-refresh 2 detik, SIGTERM/SIGKILL dengan konfirmasi, detail proses, dan proteksi PID kritis.
- **SFTP lebih lengkap** — editor teks remote dengan deteksi konflik `mtime`+`size`, chown, buat folder/file, copy/move single dan batch, serta unduh batch.
- **Terminal** — tombol ekstra (Ctrl/Alt/panah/Home/End/simbol), Ctrl+C nyata, ukuran font yang diingat, salin pilihan, paste, clear, reconnect, `initialCommand`, dan sesi `tmux` sekali ketuk.
- **Quick Settings tile** — tile native berisi status server terakhir dan pintasan ke Server Tools; tombol **Pasang tile sekarang** memakai `requestAddTileService` di Android 13+.
- **AI Copilot** — kartu usulan perintah dengan label risiko, approval sebelum eksekusi, blokir perintah destruktif, salin perintah, quick prompts, streaming, dan stop.
- **UI baru** — kartu lembut, gradien, radius 16–28 px, shadow halus, Plus Jakarta Sans + Baloo 2, dock mengambang, dan kartu Server Tools di dashboard.

## 1.4.5 (10) — 2026-11-30

- File manager: menghapus file dari dalam folder sampah sekarang **benar-benar menghapus permanen**, bukan memindahkannya kembali ke sampah dengan nama baru.
- Tombol **Kosongkan sampah** tersedia saat membuka folder sampah, dan ada pengingat bahwa Hapus di folder tersebut bersifat permanen.
- File manager: menu **Rincian file / Properties** menampilkan jenis, path, ukuran, izin (oktal + rwx), UID/GID, waktu diubah, dan waktu diakses langsung dari metadata SFTP.
- Teks konfirmasi hapus kini membedakan "pindah ke sampah" dan "hapus permanen".

## 1.4.4 (9) — 2026-11-30

- **AI Command Copilot** — mode baru yang mengusulkan perintah SSH dalam kartu aksi dengan label risiko. Perintah dijalankan hanya setelah konfirmasi; perintah destruktif katastropik diblokir.
- **Effort model** — pengguna bisa memilih Low, Medium, atau High per percakapan. Pilihan disimpan di riwayat chat dan disertakan dalam ekspor Markdown.
- **Catatan konteks per server** — catatan dari Setelan → Server disisipkan ke prompt AI untuk server terkait, dengan pintasan di banner AI Chat.
- **Perbaikan mode gelap AI Chat** — teks Markdown, blok kode, tabel, bubble, dan ikon kini punya kontras yang baik di tema gelap.
- **Launcher** — ikon baru dan label aplikasi menjadi **Server Saku** (dengan spasi), termasuk label widget.

## 1.4.3 (8) — 2026-11-30

- Analisis dokumen di AI Chat tidak lagi mudah timeout: file doc/docx/xls/xlsx/ppt/pptx/pdf/odt diekstrak jadi teks di VPS sebelum dikirim ke model, waktu tunggu diperpanjang sampai 15 menit, dan ada indikator "Membaca dan mengekstrak isi file".
- Widget didesain ulang neobrutalis berwarna dengan kartu CPU/RAM/Disk dan memakai 3 gambar kucing statis.
- Widget baru: **Aksi Cepat** (Server, AI Chat, File, Terminal) dan **Teman Kucing** (gambar kucing berganti sesuai status server). Tombol widget membuka langsung halaman yang dituju.

## 1.4.2 (7) — 2026-11-30

- Perbaikan: kartu pratinjau output kini dilampirkan langsung ke pesan AI yang bersangkutan, bukan lagi bergantung pada penyebutan nama file di teks jawaban.
- Perbaikan: folder `Download/Server Saku` dibuat lebih awal dan memakai storage legacy untuk Android 10, MediaStore untuk Android 11+.
- Tombol "Folder file hasil AI" di Setelan dan tombol folder di chat AI untuk membuat/mengecek folder secara manual beserta status izin.

## 1.4.1 (6) — 2026-11-30

- Output AI (gambar, video, PDF, teks/kode, dan dokumen Office) kini punya kartu pratinjau langsung di bubble chat.
- File hasil otomatis disalin ke folder **Download/Server Saku** sehingga terlihat di file manager perangkat.
- Pratinjau video memakai thumbnail frame pertama; PDF memakai thumbnail halaman pertama; dokumen lain menampilkan kartu info.
- Tombol Buka meluncurkan file ke aplikasi lain lewat FileProvider, tombol Unduh/Simpan menyalin ulang ke folder output.

## 1.4.0 (5) — 2026-11-30

- AI: banner kesehatan model dengan Retry / Mulai ulang OpenCode.
- AI: aksi per pesan — salin, bacakan (TTS), buat ulang, edit & kirim ulang, hapus.
- AI: ekspor percakapan ke Markdown dan pencarian di riwayat chat.
- AI: estimasi token + bilah konteks, tabel Markdown, blok kode berlabel bahasa dengan highlight ringan dan tombol salin.
- AI: preset gaya jawaban (Default, Sysadmin, Jawab singkat, Step-by-step) yang tersimpan per percakapan.
- AI: waktu respons per jawaban dan pratinjau gambar hasil di dalam chat.
- Setelan: bagian berkelompok dengan pencarian sticky.
- Setelan: halaman Notifikasi (kanal alert + jam tenang), Widget (pratinjau + interval + pilih server), PIN, Server (nama/grup/warna/model/host key/lupakan), dan Diagnostik (latensi, OpenCode, storage, log terredaksi).
- Setelan: jadwal backup harian dapat diubah (default 02:30) dan tampil di widget.
- Splash: maskot kucing tidak lagi terpotong; progress bar lebih tegas.
- Cek update kini membedakan "sudah versi terbaru" dan "ada versi baru", serta membuka halaman rilis di browser.
- TTS memakai mesin TextToSpeech Android bawaan tanpa plugin tambahan.

## 1.3.0 (4) — 2026-11-30

- Splash screen baru dengan progress bar bawah dan animasi kucing berlari.
- Widget: indikator "Data lama" saat metrik basi, pilih server untuk widget, refresh otomatis tiap 2 menit.
- AI: markdown ringan (heading, bullet, tebal, kode), tombol Salin, dan Stop yang benar-benar memutus polling.
- File manager: trash + Urungkan, mode pilih banyak untuk hapus massal.
- Cek update otomatis dari GitHub Releases + menu Cek update di Setelan.
- PIN lock (hash PBKDF2 di SecureStorage) — kunci aplikasi saat dibuka.
- CI GitHub Actions untuk analyze, test, dan build debug APK.

## 1.2.0 (3) — 2026-11-29

- Dock neobrutalis 5 tab dengan tombol aksi cepat (Terminal, Backup, Restart) dan Setelan terpisah.
- Ikon launcher dan splash baru menampilkan maskot kucing ServerSaku.
- Kartu "Server tersimpan" yang lebih rapi dengan badge aktif, grup, dan hapus profil.
- Widget home screen: status server, metrik terakhir, dan hitung mundur backup.
- AI: streaming, sesi tersimpan, lampiran file, dan filter file hasil berdasarkan waktu prompt.
- SFTP: pencarian seluruh VPS, pratinjau, rename, chmod, multi-upload, hapus; client dipakai ulang.
- Multi-server dashboard dengan riwayat kesehatan dan grup.
- Lokalisasi ID/EN, Material You, ekspor/impor konfigurasi terenkripsi.
- Paket rilis Play Store: APK/AAB signed, metadata, feature graphic, dan screenshot.

## 1.1.0

- Foreground service untuk monitoring latar belakang dan riwayat notifikasi.
- Terminal SSH dengan dukungan perintah interaktif.

## 1.0.0

- Rilis awal: login SSH, discovery layanan/web app, dashboard, file manager, dan AI via OpenCode.
