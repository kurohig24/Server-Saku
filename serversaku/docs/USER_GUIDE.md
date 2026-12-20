# 📘 Panduan Pengguna ServerSaku

Panduan ini menjelaskan cara memakai tiap fitur utama. Semua data tersimpan di perangkatmu
(Android Keystore + penyimpanan lokal) — tidak ada akun atau backend.

---

## 0. Orientasi pertama kali

Saat aplikasi baru dipasang dan belum ada server tersimpan, muncul tur singkat
3 halaman: apa itu ServerSaku, fitur utama, dan janji keamanan (Keystore,
data lokal, MIT). Bisa **dilewati** kapan saja dan **dibuka lagi** lewat
**Setelan → Bantuan → Panduan & tur aplikasi**.

Di halaman fitur ada tombol **Lihat contoh peta**: Peta Arsitektur diisi data
fiktif (banner *Mode contoh · data fiktif*) sehingga pan/zoom, detail node,
Audit Keandalan, dan ekspor bisa dicoba tanpa VPS. Aksi yang butuh koneksi
(refresh, blueprint, paritas, AI) dinonaktifkan di mode ini.

## 1. Menghubungkan VPS

1. Buka ServerSaku. Isi **Nama server**, **Grup** (opsional), **IP/hostname**, **Username**, **Port** (default 22), dan **Password SSH**.
   - Alternatif aman: pilih mode **SSH Key** lalu tempel/generate key. Pasang public key ke `~/.ssh/authorized_keys` di VPS.
2. Tekan **Hubungkan**.
3. Pada koneksi pertama, aplikasi menampilkan **sidik jari host key**. Cocokkan dengan sidik jari servermu
   (`ssh-keygen -lf /etc/ssh/ssh_host_ed25519_key.pub`), lalu tekan **Percayai & simpan**.
   Perubahan sidik jari di kemudian hari akan membatalkan koneksi (perlindungan MITM).
4. Profil tersimpan muncul di **Server tersimpan** dan bisa dipakai lagi dengan sekali ketuk.

Jika gagal: cek IP, port, kredensial, dan koneksi internet perangkat.

## 2. Dashboard

- Kartu **CPU**, **Memori**, **Penyimpanan**, **Uptime**, **Load**, dan **Latensi probe** diperbarui berkala selama tab aktif.
- **Aksi cepat**: Terminal, Restart server (memutus SSH), Backup database, Log.
- Baris **Layanan** menampilkan status tiap unit; ketuk untuk detail/restart.
- Notifikasi update aplikasi muncul otomatis jika ada rilis baru.

## 3. Dock bawah / rail samping

| Tombol | Fungsi |
|---|---|
| Dashboard | Metrik dan aksi server |
| Layanan | Start/stop/restart unit systemd atau proses non-systemd |
| Web | Web app terdeteksi dari Nginx + WebView tunnel SSH |
| File | File manager SFTP |
| AI | Asisten OpenCode / Hermes |
| ⚙️ | Setelan, notifikasi, ekspor/impor, kunci PIN, bahasa, tema |

Di tablet/foldable, dock berubah menjadi rail samping dan daftar memakai master-detail.
Dock tersembunyi otomatis saat keyboard muncul. Pintasan: `Ctrl/Cmd+1..5`, `F1` / `Shift+/`, `Esc`.

## 4. Layanan

- Daftar unit diambil otomatis dari VPS (juga proses non-systemd seperti `opencode serve`).
- Tombol **start / stop / restart**, lihat **log**, dan tambah layanan custom lewat `+`.
- Panel log mendukung auto-refresh, pencarian, dan tingkat log.

## 5. Web Apps

- Aplikasi memindai konfigurasi Nginx dan menyusun daftar web app otomatis per server.
- Ketuk kartu → WebView dibuka lewat tunnel SSH lokal (tidak membuka port ke internet).
- Tambahkan manual: URL publik atau port lokal VPS (mis. `3000`).

## 6. File manager

- Ketuk 🔍 untuk cari di folder aktif; ikon globe untuk cari di seluruh VPS.
- Ketuk file teks untuk pratinjau / edit (dengan deteksi konflik).
- Menu **Aksi**: Lihat, Unduh, Ganti nama, chmod, Rincian file, Hapus.
- Hapus memindahkan file ke folder sampah `/root/.serversaku_trash` (bisa diurungkan);
  di folder itu tombol berubah menjadi **Hapus permanen**.
- Unggah mendukung beberapa file sekaligus; unduhan masuk ke `Documents/serversaku/downloads`.
- **Arkiv**: ketuk file arsip untuk lihat isi → ekstrak, atau kompres pilihan ke TAR.GZ/ZIP.

## 7. Antrean transfer

Buka dari file manager / Setelan → **Transfers**. Setiap transfer punya progres, jeda,
lanjutkan dari offset, retry, dan batal.

## 8. Terminal

- Multi-tab, warna ANSI, snippet perintah tersimpan, tombol ekstra (Ctrl/Alt/panah/Home/End).
- Ukuran font diingat; ada salin/paste, clear, reconnect, dan sesi `tmux` sekali ketuk.

## 9. AI (OpenCode / Hermes)

- Tombol AI membuka popup pilih agen; model dipilih di banner model.
- Kirim prompt → jawaban streaming. **Effort** (Low/Medium/High) bisa diubah per percakapan.
- **Copilot**: AI mengusulkan perintah SSH dalam kartu aksi berisiko rendah/sedang/tinggi;
  perintah katastropik diblokir. Eksekusi butuh persetujuanmu.
- **Catatan**: isi konteks server dari Setelan → Server → Catatan konteks AI.
- **Lampirkan file** dari HP (diunggah via SFTP sebelum prompt dikirim).
- **Chat baru / Riwayat** per server; hasil file AI muncul di panel file hasil.
- Pustaka prompt pribadi mendukung variabel `{{server}}` dan `{{unit}}`.

## 10. AI Ops

Menu **Ops → AI Ops**: MCP manager/client, agent supervision, skills, tasks, dan usage.
Gunakan untuk menyambungkan sumber data MCP, memantau agen, dan melihat pemakaian token.

## 11. Ops hub

Satu tempat untuk: Log viewer, Docker, Processes, Playbooks, Disk Rescue, VPS Doctor,
SSL monitor, SSL otomatis, Backup Center, Keamanan, Audit log, dan Transfers.

- **Playbooks**: susun langkah (shell, restart, cek exit code, tunggu, approval), simpan sebagai runbook,
  jalankan dengan pratinjau. Berhenti otomatis saat ada langkah gagal.
- **Disk Rescue**: pindai kandidat ruang disk, lihat estimasi & pratinjau perintah, konfirmasi PIN,
  lalu lihat hasil before/after. Tidak ada penghapusan otomatis.
- **VPS Doctor**: satu tombol → temuan + skor 0–100.
- **Backup Center**: restic terenkripsi, snapshot, restore, retensi, jadwal cron.

## 12. App Store & App Control

- **App Store**: cari paket (Nginx, MySQL, Redis, Uptime Kuma, …), filter terpasang/update,
  lihat versi & detail, install/uninstall lewat apt/dnf dengan cek konflik.
- **App Control Center**: tiap aplikasi terpasang punya tombol **Kelola** → status service,
  start/stop/reload/autostart, log, port, dan aksi cepat (tes Nginx, ping DB, Fail2ban, SMART, …).

## 13. Database & WordPress

- **Database**: kelola MySQL/MariaDB/PostgreSQL (daftar DB + ukuran, user, buat/hapus, query SQL).
- **WP Toolkit**: deteksi instalasi WordPress, update core/plugin/tema + skema DB sekali ketuk.

## 14. Multi-server

Buka **Semua VPS** dari dashboard:
- Ringkasan rata-rata CPU/memori/disk dan jumlah server online.
- Kartu per server dikelompokkan menurut **Grup**, lengkap metrik + grafik riwayat.
- Ekspor/impor konfigurasi terenkripsi dari Setelan untuk pindah perangkat.

## 15. Monitoring & notifikasi

Setelan → **Monitoring latar belakang**:
- Interval cek 1–60 menit, ambang CPU/disk/memori, alert SSL, jam tenang, bisukan layanan,
  snooze per alert.
- **Kirim notifikasi uji** untuk memastikan izin notifikasi aktif.
- Push eksternal: ntfy, Telegram, atau webhook (Setelan → Notifikasi).

## 16. Widget & Quick Settings

Setelan → **Widget**: status server di layar utama dan tile Quick Settings (Android 13+).

## 17. Setelan

- Mode gelap, warna dinamis Material You, preset tema (12 tema), bahasa (ID/EN).
- Riwayat notifikasi, Tentang & Donasi (Saweria / QRIS), putuskan & ganti server.
- Update sistem VPS, ganti password SSH, deteksi ulang server, catatan konteks AI per server.
- Kunci aplikasi PIN, ekspor/impor konfigurasi terenkripsi.

## 18. Peta Arsitektur

Ops → **Peta Arsitektur** memetakan alur Internet → Domain → Nginx → Situs →
Upstream/Container → Database langsung dari server.

- **Web stack / Semua layanan** — mode kedua menambah seluruh port listening
  dari `ss`, menandai port sensitif (MySQL, PostgreSQL, Redis, …) yang terbuka
  ke publik, dan menghubungkannya ke container/database terkait.
- **Audit Keandalan** — temuan kritis/peringatan/info: proxy tunggal, database
  dipakai banyak app, container mati, target proxy tanpa listener. Ketuk temuan
  untuk menyorot node terkait.
- **Blueprint vs Realita** — tentukan arsitektur yang diharapkan (template atau
  ambil dari peta), lalu bandingkan: node hilang ditampilkan sebagai ghost,
  node tak terduga ditandai.
- **Paritas** — bandingkan peta server ini dengan server lain (produksi vs
  staging) untuk melihat node yang sama, berubah, atau hanya ada di satu sisi.
- **Ekspor PNG / HTML interaktif** — HTML satu file bisa dibuka offline dan
  dibagikan ke klien; detail teknis dan alamat server disembunyikan secara
  default.
- **Tanya AI** — kirim ringkasan peta (atau node tertentu) ke AI Copilot;
  pertanyaan sudah terisi dan tinggal dikirim.

## 19. Donasi

Kalau ServerSaku membantumu: **Saweria** ([saweria.co/serversaku](https://saweria.co/serversaku))
atau scan QRIS di layar **Tentang**. Terima kasih! 💛

## Pemecahan masalah

| Masalah | Solusi |
|---|---|
| Koneksi ditolak | Pastikan `sshd` aktif, port benar, user & password/key valid |
| Host key berubah | Bisa jadi VPS di-reinstall; hapus profil lama lalu hubungkan lagi dan setujui sidik jari baru |
| Layanan tidak terdeteksi | Tekan **Deteksi ulang** di Setelan |
| AI tidak jalan | Pastikan OpenCode/Hermes terpasang di VPS (Setelan → AI Agents) dan model/API key diatur |
| Notifikasi tidak muncul | Izinkan notifikasi aplikasi + matikan optimasi baterai untuk ServerSaku |
| Web app kosong | Pastikan ada konfigurasi Nginx, lalu refresh tab Web |
