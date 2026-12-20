# ServerSaku — Backlog Fitur

Status: **selesai dieksekusi pada ServerSaku v1.5.0 (1 Desember 2026).**
Baseline sebelumnya: v1.4.5. Semua tujuh fitur di bawah sudah masuk kode, lolos
`flutter analyze` tanpa error, dan release APK/AAB berhasil dibangun.

Legenda effort: **S** ≤ 1 hari, **M** 2–4 hari, **L** ≥ 1 minggu (perkiraan kasar, 1 developer).

---

## Ringkasan

| # | Fitur | Prioritas | Effort | Status |
|---|-------|-----------|--------|--------|
| 1 | Log viewer | Tinggi | M | **Selesai** |
| 2 | Panel Docker | Tinggi | M | **Selesai** |
| 3 | Process manager | Sedang | S–M | **Selesai** |
| 4 | SFTP lebih lengkap | Tinggi | M | **Selesai** |
| 5 | Terminal (tmux, extra keys, font) | Tinggi | M | **Selesai** |
| 6 | Widget & Quick Settings tile | Sedang | M | **Selesai** |
| 7 | AI Copilot (streaming, approval, history) | Tinggi | L | **Selesai** |

Urutan pengerjaan yang disarankan: **4 → 5 → 1 → 2 → 7 → 3 → 6**.
Alasannya: SFTP dan Terminal memperkuat alur kerja harian yang sudah ada, Log viewer dan
Docker membuka kemampuan operasional baru, AI Copilot butuh fondasi streaming + approval,
Process manager cepat, Widget/Tile terakhir karena butuh background refresh yang stabil.

---

## Status implementasi v1.5.0

Catatan singkat apa yang benar-benar dikirim, termasuk bagian yang sengaja
disederhanakan dari scope awal:

1. **Log viewer** — `lib/screens/logs_screen.dart` + `lib/services/ops_service.dart`.
   Sumber systemd/journal, file kustom, snapshot 500 baris, live tail lewat channel
   SSH, filter level, pencarian, pause, salin, dan export `.log`. Ring buffer dibatasi
   2.000 baris; stream ditutup saat layar ditinggalkan.
2. **Panel Docker** — `lib/screens/docker_screen.dart`. Deteksi `docker`, daftar
   container/image/compose, start/stop/restart/pause/remove dengan konfirmasi,
   log + stats polling, prune, dan shell masuk container lewat terminal.
3. **Process manager** — `lib/screens/processes_screen.dart`. Snapshot `ps`, cari,
   sortir CPU/RAM/PID, auto-refresh 2 detik, SIGTERM/SIGKILL dengan konfirmasi,
   detail proses, dan proteksi PID kritis/sesi SSH.
4. **SFTP** — `lib/screens/file_browser_screen.dart` + `file_editor_screen.dart`.
   Editor teks remote dengan deteksi konflik mtime+size, buat folder/file, chown,
   copy/move single dan batch, download batch, pilih semua, dan highlight seleksi.
   Ekstrak arsip serta antrean upload berprogress belum masuk v1.5.0.
5. **Terminal** — `lib/screens/terminal_screen.dart` + `assets/web/terminal.html`.
   Tombol Ctrl/Alt/panah/Home/End/simbol, Ctrl+C nyata, font yang diingat, salin
   pilihan, paste, clear, reconnect, `initialCommand` untuk `docker exec`, dan
   tombol tmux `new -A -s`. Multi-tab tetap seperti sebelumnya.
6. **Widget & Quick Settings tile** — AppWidget yang ada dimodernkan, ditambah
   `ServerSakuTileService.kt` native: status CPU/online, buka `/ops` sekali ketuk,
   dan tombol “Pasang tile sekarang” memakai `requestAddTileService` (Android 13+).
7. **AI Copilot** — `lib/screens/ai_chat_screen.dart`. Streaming token, stop,
   kartu usulan perintah dengan klasifikasi risiko, blokir perintah destruktif,
   dialog approval, salin perintah, output yang bisa disalin, riwayat per server
   (cari/hapus/export), catatan server, serta quick prompts. Mode edit perintah
   sebelum eksekusi belum ada; user bisa menyalin lalu mengubahnya manual.

Perubahan UI: palet hangat dipertahankan tetapi neobrutalisme diganti kartu
lembut (radius 16–28 px), shadow halus, gradien, Plus Jakarta Sans + Baloo 2,
dock mengambang, dan hub **Server Tools** di dashboard.

---

## 1. Log viewer

**Tujuan:** membaca log layanan dan sistem tanpa membuka terminal penuh.

**Scope**
- Pilih sumber: unit systemd (`journalctl -u <unit>`), proses non-systemd (mis. OpenCode via PID),
  atau seluruh system log.
- Mode snapshot (`-n 500`) dan live tail (streaming channel SSH).
- Filter level (error/warn/info), pencarian teks, filter waktu (sejak 15 m / 1 j / 24 j).
- Pause/resume auto-scroll, ring buffer maksimum ~2.000 baris agar RAM aman.
- Salin, share, dan export `.log`/`.txt`.
- Highlight baris error/warning; tampilkan timestamp relatif.

**Catatan teknis**
- Jalankan perintah lewat kanal SSH yang sudah ada; jangan interpolasi input user ke shell.
  Nama unit divalidasi terhadap daftar layanan yang sudah dipindai.
- Reuse layanan SSH di `lib/services/`; tambah screen baru di `lib/screens/`.
- Sanitasi ANSI dan karakter kontrol sebelum render.
- Live tail harus berhenti saat tab tidak aktif / app background.

**Out of scope (v1)**
- Query Elasticsearch/Loki, alerting dari log, parsing format log kustom.

**Acceptance**
- Log 3 sumber tampil < 2 s pada koneksi normal.
- Live tail berhenti bersih tanpa membocorkan channel SSH.
- Tidak ada perintah shell yang bisa disisipi dari input UI.

---

## 2. Panel Docker

**Tujuan:** mengelola container dan compose project dari HP.

**Scope**
- Deteksi otomatis `docker` saat login; jika tidak ada, menu disembunyikan dengan pesan jelas.
- Daftar container: nama, image, status, uptime, port; filter running/all.
- Aksi: start, stop, restart, pause/unpause, hapus container (konfirmasi ganda).
- Logs container (tail + live), stats ringkas (`docker stats --no-stream`).
- Daftar image + ukuran, prune image/volume dengan konfirmasi.
- Compose: daftar project, `up -d`, `down`, `restart`, lihat config; **tanpa** editor YAML di v1.
- Shell masuk container (`docker exec -it ... sh`) lewat viewer terminal yang sudah ada.

**Catatan teknis**
- Format output JSON (`docker ps --format '{{json .}}'`) agar parsing stabil.
- Perhatikan izin: user non-root biasanya butuh grup `docker` atau sudo; tampilkan error yang bisa
  ditindaklanjuti, jangan diam-diam fallback ke root.
- Semua aksi destruktif memakai dialog konfirmasi dengan nama container yang harus disebut ulang.

**Out of scope (v1)**
- Docker Swarm/Kubernetes, registry push/pull dengan kredensial, editor compose.

**Acceptance**
- Tidak crash saat Docker tidak terpasang atau daemon mati.
- Aksi stop/restart memberi umpan balik status dalam < 3 s.

---

## 3. Process manager

**Tujuan:** melihat dan menghentikan proses bermasalah tanpa terminal.

**Scope**
- Snapshot `ps` berisi PID, PPID, user, CPU%, RAM%, RSS, uptime proses, command.
- Sortir CPU/RAM/umur, pencarian nama/command, filter user.
- Kill dengan pilihan `SIGTERM` (default) lalu `SIGKILL` bila perlu; konfirmasi eksplisit.
- Tandai proses berisiko: PID 1, proses milik sesi SSH aktif, proses sistem kritis.
- Refresh manual + auto-refresh 2 s saat layar aktif; berhenti saat background.

**Catatan teknis**
- `ps -eo pid,ppid,user,pcpu,pmem,rss,etime,comm,args --sort=-pcpu`.
- Lindungi sesi sendiri: kirim PID sesi SSH saat ini ke UI dan blokir kill.
- Jangan simpan daftar proses ke storage.

**Out of scope (v1)**
- Nice/renice, cgroup limit, kill by port (bisa menyusul).

**Acceptance**
- Kill berhasil dan daftar ter-refresh otomatis.
- Proses kritis tidak bisa dibunuh lewat UI tanpa peringatan tambahan.

---

## 4. SFTP lebih lengkap

**Tujuan:** file manager yang cukup untuk kerja harian, bukan hanya lihat/upload/download.

**Scope**
- **Edit & simpan file teks** (UTF-8, batas ~1 MB) dengan indikator perubahan dan konfirmasi simpan.
- Deteksi konflik: bandingkan `mtime` + `size` sebelum overwrite; tawarkan reload/overwrite.
- chmod dan chown (input tervalidasi), rename, buat folder, hapus dengan konfirmasi.
- Multi-select: copy, move, delete, download batch.
- Extract arsip `.zip`, `.tar.gz`, `.tgz` ke folder tujuan; progress + error per file.
- Toggle file tersembunyi, sorting, breadcrumb, dan ukuran folder.
- Upload/download: progress, retry, dan antrean; batalkan operasi.

**Catatan teknis**
- Reuse layanan SFTP yang sudah ada; jangan buka koneksi baru per operasi.
- Operasi batch dijalankan berurutan dengan laporan hasil per item.
- Edit file harus menulis ke file sementara lalu rename atomik bila memungkinkan.
- Sanitasi path untuk mencegah traversal di luar direktori yang dipilih.

**Out of scope (v1)**
- Sinkronisasi dua arah, editor kode dengan syntax highlighting penuh, preview gambar besar.

**Acceptance**
- Edit–simpan–reload konsisten; konflik tidak menimpa perubahan diam-diam.
- Batch delete tidak pernah menghapus di luar path yang dikonfirmasi.

---

## 5. Terminal

**Tujuan:** terminal yang nyaman dipakai di layar HP dan tahan koneksi putus.

**Scope**
- Sesi persisten lewat `tmux`/`screen`: buat, attach, detach, pilih sesi; reconnect otomatis.
- Baris tombol ekstra: `Ctrl`, `Alt`, `Esc`, `Tab`, panah, `|`, `~`, `/`, `-`, `:`, `*`.
- Ukuran font (kecil/normal/besar), scrollback search, dan copy mode.
- Multi-tab yang sudah ada: tambah nama tab, duplikat tab, dan indikator sesi mati.
- Tangani keyboard overlay agar prompt tidak tertutup; resize PTY mengikuti ukuran layar.
- Paste multi-baris dengan konfirmasi bila mengandung perintah berisiko.

**Catatan teknis**
- Cek `command -v tmux` / `screen`; jika tidak ada, tetap sediakan shell biasa dengan peringatan.
- Reconnect memakai kredensial Keystore yang sama; jangan simpan sesi tmux name di plain text.
- Pastikan Ctrl+C pada UI benar-benar mengirim `\x03`, bukan menutup app.

**Out of scope (v1)**
- Sinkronisasi clipboard dua arah, mouse mode penuh, terminal tema kustom.

**Acceptance**
- Putus koneksi 10–30 s lalu reconnect: isi sesi tmux tetap ada.
- Semua tombol ekstra mengirim kode kontrol yang benar.

---

## 6. Widget & Quick Settings tile

**Tujuan:** akses status dan aksi cepat tanpa membuka app.

**Scope**
- **Widget status server** (Android AppWidget): hostname, CPU/RAM/disk, status layanan kunci,
  timestamp terakhir diperbarui, tombol refresh.
- **Widget aksi cepat**: buka terminal server default, restart satu layanan favorit,
  atau jalankan snippet aman yang sudah disimpan.
- **Quick Settings tile**: buka server default / jalankan aksi cepat; status tile
  (aktif/nonaktif) sesuai koneksi.
- Konfigurasi widget per server; dukung beberapa instance widget.
- Tampilkan data "stale" dengan jelas bila refresh gagal.

**Catatan teknis**
- Gunakan `home_widget` untuk AppWidget; `TileService` native Android untuk Quick Settings.
- Refresh background lewat WorkManager minimal ~15 menit; refresh manual saat widget disentuh.
- Kredensial tetap di Keystore dan hanya dibaca oleh proses app; widget tidak menyimpan password.
- Jika update background tidak memungkinkan, tampilkan data terakhir + label waktu.

**Out of scope (v1)**
- Widget interaktif penuh (scroll list), iOS (app saat ini Android), watch.

**Acceptance**
- Widget tidak menampilkan data tanpa label waktu.
- Tile tidak menyebabkan app crash bila server belum dikonfigurasi.

---

## 7. AI Copilot

**Tujuan:** asisten yang aman dan transparan untuk mengubah bahasa natural menjadi perintah server.

**Scope**
- **Streaming output** token demi token; tombol stop/cancel.
- **Preview & approval**: perintah yang diusulkan ditampilkan sebagai diff/kartu sebelum dijalankan;
  user harus menyetujui, dengan opsi edit atau tolak.
- **Klasifikasi risiko**: read-only, mengubah konfigurasi, destruktif; perintah destruktif
  butuh konfirmasi tambahan dan alasan.
- **Explain command**: jelaskan perintah yang dipilih di terminal atau yang diusulkan AI.
- Riwayat percakapan per server: cari, pin, hapus, export markdown.
- Manfaatkan konteks server + lampiran file yang sudah ada; tambah ringkasan metadata server
  (OS, service, port) ke prompt secara otomatis.
- Setelah eksekusi: tampilkan exit code, ringkasan output, dan saran rollback (tanpa auto-rollback).

**Catatan teknis**
- Streaming dari `opencode run` perlu parsing output inkremental; jangan buffer seluruh respons.
- Approval gate harus di sisi app, bukan hanya prompt ke model.
- Simpan riwayat terenkripsi lokal; jangan kirim kredensial ke prompt.
- Batasi panjang konteks dan tampilkan perkiraan token/biaya bila memungkinkan.

**Out of scope (v1)**
- Auto-rollback otomatis, multi-agent, eksekusi tanpa persetujuan, fine-tuning model.

**Acceptance**
- Tidak ada perintah yang dieksekusi tanpa approval eksplisit.
- Streaming bisa dibatalkan dan channel SSH dibersihkan.
- Perintah destruktif selalu mendapat label risiko + konfirmasi tambahan.

---

## Catatan lintas fitur

- **Pengujian perangkat:** Widget, Quick Settings tile, dan terminal persisten wajib diuji di
  perangkat Android fisik; emulator tidak cukup untuk perilaku background dan keyboard.
- **Keamanan:** semua input yang masuk ke shell harus divalidasi/di-escape; jangan pernah
  membangun perintah dengan concat string mentah.
- **Konsistensi UI:** ikuti tema cream–tangerine yang sudah dimodernkan (kartu lembut, gradien, radius besar).
- **Tanpa backend baru:** seluruh fitur di atas tetap local-first; tidak ada server tambahan.
- **Rilis:** setiap fitur masuk changelog, screenshot baru, dan (bila perlu) update README.

## Status implementasi v1.17.0 — peta arsitektur, responsif tablet, donasi Saweria

Semua fitur local-first dan tetap gratis/open source. Diverifikasi
`flutter analyze` (tanpa error/warning) dan `flutter test` (180 tes lulus),
lalu dibangun sebagai release APK/AAB.

1. **Peta Arsitektur otomatis** — layar peta berlapis dari `NginxService`,
   `DiscoveryService`, `DockerService`, dan daftar layanan; node domain, vhost,
   upstream/PHP-FPM, port tunnel, container, database; zoom/pan, detail & aksi
   node, muat ulang, serta ekspor PNG lewat `RepaintBoundary`.
2. **Fondasi responsif** — breakpoint compact `<600`, medium `600–839`,
   expanded `≥840`; `AppSideRail` menggantikan dock bawah di layar lebar;
   master-detail daftar server (metrik + grafik riwayat) dan layanan
   (aksi + panel log) di tablet/foldable.
3. **Pintasan papan ketik & aksesibilitas** — `Ctrl/Cmd+1..5` pindah tab,
   `F1`/`Shift+/` membuka daftar pintasan, `Esc` menutup fokus; semantics
   tombol/kartu terpilih dan target sentuh 48dp.
4. **Donasi Saweria** — kartu tombol di layar Tentang membuka
   `https://saweria.co/serversaku` di browser; QRIS tetap tersedia.
5. **Verifikasi** — 11 tes baru untuk breakpoint/rail/master-detail, penyusun
   graf & layout peta, serta tombol Saweria (total 180 tes).

## Status implementasi v1.16.0 — wizard situs, deploy, DNS, pengingat + splash

Semua fitur local-first, diverifikasi `flutter analyze` (tanpa error/warning) dan
`flutter test` (169 tes lulus), lalu dibangun sebagai release APK.

1. **Website Wizard Nginx** — tiga jenis situs (reverse proxy, statis, PHP-FPM),
   deteksi socket PHP-FPM, pembuatan document root + halaman awal, SSL Let's
   Encrypt sekali ketuk, dan log akses/error per situs. Path socket divalidasi
   dan `fastcgi_pass` memakai prefix `unix:`.
2. **Deploy App Sekali Ketuk** — katalog 12 aplikasi Docker Compose, cek
   Docker/Compose, saran port bebas, sandi acak, folder data writable,
   reverse proxy + SSL opsional, daftar app terpasang dengan start/stop/restart/
   log/hapus, dan ringkasan akses + kredensial.
3. **Cek Domain & DNS (tanpa SSH)** — DoH Cloudflare/Google/AdGuard untuk
   A/AAAA/CNAME dan propagasi, TXT/MX, SPF/DKIM/DMARC, RDAP untuk kedaluwarsa
   domain + registrar, serta parser DER X.509 untuk masa berlaku sertifikat TLS.
4. **Pengingat Perpanjangan** — item VPS/domain/SSL dengan tanggal jatuh tempo,
   opsi pengingat 3/7/14/30 hari, notifikasi sekali sehari per item, dedupe
   harian, jam tenang, dan aksi notifikasi untuk membuka daftar pengingat.
5. **Splash lebih cepat** — bootstrap paralel dengan timeout, progress ditahan
   di 92% sampai data siap, batas keras 6 detik, dan tugas latar belakang
   dijalankan setelah UI siap.
6. **UI glassmorphism hangat** — font Bricolage Grotesque + DM Sans, palet kaca
   terang/gelap, ikon/widget diperbarui, serta halaman pratinjau untuk QA visual.

## Status implementasi v1.15.0 — 10 fitur Chat AI

Semua fitur local-first, tanpa backend baru, dan diverifikasi dengan
`flutter analyze` + `flutter test`.

1. **Konteks server otomatis + redaksi rahasia** — `ai_context_service.dart`
   menyusun ringkasan profil, metrik terakhir, layanan, domain, alert, ambang,
   dan catatan server; `AiRedactor` menyamarkan password/token, bearer, private
   key, SSH key, dan kredensial URL sebelum prompt dikirim.
2. **Verifikasi otomatis** — setelah perintah dijalankan dari Copilot atau
   rencana, `AiCommandGuard.verificationCommand` memilih cek yang relevan
   (`systemctl is-active`, `nginx -t`, `docker inspect`, `test -d`, `ufw status`,
   `command -v`) dan hasilnya ditandai berhasil/perlu dicek.
3. **Guardrail lokal** — pola wajib (`rm -rf /`, `mkfs`, `dd if=`, fork bomb,
   …) plus pola tambahan pengguna. Setiap blokir dicatat ke audit log; pola
   bisa diubah dari chip **Guardrail**.
4. **Rencana multi-langkah** — blok `serversaku-plan` dirender sebagai kartu
   dengan progres per langkah, konfirmasi tiap langkah, PIN untuk risiko tinggi,
   berhenti di kegagalan pertama, dan tombol hentikan.
5. **Kartu aksi terstruktur** — blok `serversaku-action` membuka Playbooks,
   Cron, Logs (dengan unit), Disk Rescue, Layanan, File, Terminal, atau Web.
6. **Kompaksi sesi** — sesi panjang diringkas otomatis; ringkasan disimpan di
   `ChatSession.summary` dan dipakai sebagai konteks awal saat sesi remote baru.
7. **Tanya lintas server** — chip **Semua VPS** mengirim ringkasan metrik lokal
   semua profil tersimpan untuk perbandingan, tanpa membuka SSH tambahan.
8. **Handoff agen** — tombol ganti agen mengirim ringkasan percakapan; Hermes
   punya tombol balik ke OpenCode dengan konteks yang sama.
9. **Pustaka prompt pribadi** — simpan/ubah/hapus prompt, dukung variabel
   `{{server}}`, `{{unit}}`, `{{path}}`; variabel diisi saat dipakai.
10. **Panel artefak** — blok `serversaku-diff` menampilkan diff berwarna dengan
    label "pratinjau saja", sedangkan `serversaku-table` menampilkan tabel yang
    bisa diurutkan per kolom.

Prioritas berikutnya tetap: playbook terjadwal, resiliensi SSH, snapshot +
rollback, dan "Jelaskan output ini".

## Status implementasi v1.19.0 — Peta Arsitektur v2

Semua fitur local-first dan tetap gratis/open source. Peta bersifat read-only ke
server: tidak ada konfigurasi VPS yang diubah otomatis. Diverifikasi
`flutter analyze` (tanpa error/warning) dan `flutter test` (209 tes lulus), lalu
dibangun sebagai release APK universal v1.19.0+41 (V2-signed CN=ServerSaku).

1. **Fondasi topologi** — ID node stabil (situs tidak lagi ber-index), serialisasi
   graf untuk cache lokal per server, peringatan sumber data yang gagal dimuat,
   penggabungan label edge, serta helper jalur dan dampak hilir.
2. **Mode Semua Layanan** — parser `ss -tulpn` bersama (`PortListener`), seluruh
   port listening ditampilkan dan dihubungkan ke container/database, port sensitif
   yang terbuka ke publik ditandai, host selalu ada sebagai akar listener loopback.
3. **Audit Keandalan** — temuan kritis/peringatan/info: proxy tunggal, database
   bersama, container mati/unhealthy, port sensitif publik, target proxy tanpa
   listener, upstream tanpa konsumen; ketuk temuan untuk menyorot node.
4. **Blueprint vs Realita** — model blueprint per server, template siap pakai,
   editor node/relasi, matcher dengan status cocok/hilang/beda jenis/tak terduga,
   relasi dicek sebagai jalur antar node, dan ghost node di peta.
5. **Paritas Prod vs Staging** — bandingkan dua profil server (koneksi sementara +
   fallback cache), diff field per node (status, image, port, proxy, root, socket,
   dll), filter per status, dan tukar sisi.
6. **Ekspor HTML interaktif** — satu file mandiri tanpa CDN: pan/zoom, cari node,
   panel detail, legenda, mode gelap, CSS cetak; detail teknis dan alamat server
   disembunyikan secara default, ID dianonimkan saat alamat disembunyikan.
7. **Tanya AI tentang peta** — ringkasan graf (dipotong aman) + fokus node/audit/
   blueprint dikirim sebagai konteks; prompt terisi otomatis tanpa langsung kirim.
8. **Verifikasi** — 14 tes baru untuk fondasi, semua-layanan, audit, blueprint,
   paritas, ekspor HTML, dan konteks AI (total 209 tes).

## Status implementasi v1.20.0 — orientasi & contoh peta

Tetap local-first dan gratis/open source. Diverifikasi `flutter analyze`
(tanpa error/warning) dan `flutter test` (223 tes lulus), lalu dibangun sebagai
release APK v1.20.0+42.

1. **Flag orientasi berversi** — `onboarding_v1_done` di SharedPreferences,
   dimuat di bootstrap `AppState`; key berversi agar tur "yang baru" bisa
   ditambah tanpa bentrok.
2. **Gate splash** — keputusan rute diekstrak ke fungsi murni `splashTarget`:
   PIN → orientasi (hanya bila belum selesai dan belum punya profil) →
   connect/home. Gate yang sama dipakai setelah PIN dibuka.
3. **Layar orientasi 3 halaman** — kartu status server, grid fitur, janji
   keamanan; tombol Lewati, indikator halaman, parallax ringan yang menghormati
   reduce-motion, responsif sampai tablet, teks ID/EN.
4. **Bisa dibuka lagi** — Setelan → Bantuan → Panduan & tur aplikasi (mode
   ulang tanpa menulis flag), plus hint di halaman terakhir.
5. **Contoh peta** — graf demo statis dengan temuan audit nyata (port MySQL
   publik, database bersama, proxy tunggal); mode demo menonaktifkan aksi yang
   butuh SSH tetapi audit, pan/zoom, detail node, dan ekspor tetap jalan,
   dengan banner "Mode contoh · data fiktif".
6. **Titik masuk** — orientasi, halaman terakhir tur, dan layar connect saat
   belum ada server tersimpan.
7. **Verifikasi** — 10 tes baru (`test/onboarding_demo_test.dart`) untuk rute,
   flag, graf demo, audit, dan widget orientasi; pratinjau UI light/dark untuk
   ketiga halaman dan peta contoh.

## Usulan lanjutan (dicatat 2026-12-09, setelah v1.14.0)

Tiga kandidat dengan dampak terbesar. Belum dieksekusi; diprioritaskan dalam urutan ini.

1. **Playbook terjadwal + notifikasi hasil** — jadwalkan playbook (cron di server atau
   WorkManager di perangkat), kirim ringkasan sukses/gagal lewat `NotificationService`,
   dan simpan hasil ke audit log. Memakai fondasi yang sudah ada: `PlaybookRunner`,
   layar Cron, notifikasi, dan daftar server. **Acceptance:** jadwal bisa dijeda/dihapus,
   hasil tidak membocorkan password, dan eksekusi tetap lokal-first tanpa backend baru.
2. **Resiliensi SSH: auto-reconnect + lanjut operasi panjang** — `ssh_service.dart`
   sudah retry untuk perintah pendek, tetapi playbook, unggah SFTP, dan live tail bisa
   putus saat jaringan pindah. Simpan checkpoint per langkah, sambung ulang otomatis, dan
   tampilkan status "disambungkan kembali" tanpa mengulang aksi yang sudah berhasil.
   **Acceptance:** tidak ada langkah yang dijalankan dua kali, output lama tetap terbaca.
3. **Snapshot + rollback otomatis sebelum aksi berisiko** — sebelum playbook/restart/
   pembersihan, simpan file atau konfigurasi yang terdampak, lalu rollback otomatis bila
   langkah gagal atau timeout. Melengkapi dry-run, konfirmasi, dan PIN yang sudah ada.
   **Acceptance:** snapshot terenkripsi di perangkat, daftar file yang disentuh ditampilkan
   sebelum eksekusi, rollback bisa dibatalkan oleh pengguna, dan semua langkah diaudit.

### Dicatat terpisah (di luar tiga prioritas)

- **"Jelaskan output ini"** — terjemahkan hasil perintah, status layanan, dan metrik
  menjadi bahasa manusia, lengkap dengan saran langkah berikutnya. Copilot hari ini
  menyarankan *perintah*; kebalikannya (menjelaskan *hasil*) belum ada dan membantu
  pengguna pemula. Bisa dimulai dari aturan lokal untuk pola umum (`systemctl
  is-system-running`, `df`, `journalctl`), lalu opsional memakai agen AI yang sudah
  terhubung. **Acceptance:** penjelasan tidak mengirim kredensial/host tanpa izin,
  bisa disalin, dan menampilkan sumber aturan/AI yang dipakai.

Catatan: semua usulan tetap local-first, tanpa backend tambahan, diverifikasi dengan
`flutter analyze` + `flutter test` + build release (tanpa emulator QA).

## Ditunda / belum dipilih

SSH key auth, monitoring background, jump host, batch action, audit log, cron manager,
backup manager, firewall/fail2ban, storage analyzer, import `~/.ssh/config`, QR share profil,
biometric unlock, crash reporting. Bisa diangkat kembali kapan saja.
