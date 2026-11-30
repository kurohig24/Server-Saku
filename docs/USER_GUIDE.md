# Panduan pengguna

## 1. Menghubungkan VPS

1. Buka ServerSaku. Isi **Nama server**, **Grup** (opsional), **IP/hostname**, **Username**, **Port**, dan **Password SSH**.
2. Tekan **Hubungkan**.
3. Pada koneksi pertama, aplikasi menampilkan sidik jari host key. Cocokkan dengan sidik jari server kamu, lalu tekan **Percayai & simpan**.
4. Setelah profil tersimpan, kartu di bagian **Server tersimpan** bisa langsung dipakai untuk mengisi form lagi.

Jika koneksi gagal, periksa: IP benar, port 22 terbuka, kredensial valid, dan perangkat memiliki akses internet.

## 2. Dashboard

- Kartu **CPU**, **Memori**, **Penyimpanan**, dan **Uptime** diperbarui saat halaman dibuka atau tombol muat ulang ditekan.
- Riwayat kesehatan disimpan lokal dan divisualisasikan di halaman **Semua VPS**.
- **Aksi cepat** menyediakan Terminal, Restart server, dan Backup database. Restart akan memutus koneksi SSH.

## 3. Dock bawah

| Tombol | Fungsi |
|---|---|
| Petir | Aksi cepat: Terminal, Backup database, Restart |
| Dashboard | Metrik dan aksi server |
| Layanan | Start/stop/restart unit systemd |
| Web | Web app yang terdeteksi dari konfigurasi Nginx |
| File | File manager SFTP |
| AI | Asisten OpenCode |
| Gear | Setelan, notifikasi, update sistem, kunci SSH, ekspor/impor |

Dock otomatis tersembunyi saat keyboard muncul.

## 4. File manager

- Ketuk search untuk mencari di folder aktif; tombol globe mencari di seluruh VPS.
- Ketuk file teks untuk pratinjau; tombol unduh menyimpan ke perangkat.
- Menu `Aksi`: Lihat, Unduh, Ganti nama, Ubah izin (chmod), **Rincian file**, Hapus.
- **Rincian file** menampilkan jenis, path lengkap, ukuran, mode izin (oktal + `rwx`), UID/GID, serta waktu diubah dan diakses dari metadata SFTP. Path bisa disalin langsung.
- Hapus di luar folder sampah memindahkan file ke sampah dan bisa diurungkan. Jika kamu membuka `/root/.serversaku_trash`, tombol Hapus menjadi **Hapus permanen**; tersedia juga **Kosongkan sampah** di header.
- Tombol unggah mendukung beberapa file sekaligus.

## 5. Asisten AI

- Pilih model dari banner model. Kirim prompt; jawaban streaming langsung tampil.
- Chip **Effort** di banner memilih Low/Medium/High. Pilihan mengikuti percakapan dan ikut diekspor ke Markdown.
- Chip **Copilot** membuat AI mengusulkan perintah SSH dalam kartu aksi. Kartu menampilkan risiko dan tombol **Jalankan**; konfirmasi diminta, dan perintah katastropik diblokir.
- Chip **Catatan** memuat catatan konteks server. Isi dari **Setelan → Server → Catatan konteks AI** disisipkan otomatis ke prompt server terkait.
- **Chat baru** mengosongkan sesi; **Riwayat chat** memuat sesi tersimpan. Pesan berikutnya melanjutkan sesi yang sama.
- **Lampirkan file** mengunggah file ke `/root/serversaku_uploads/` sebelum prompt dikirim.
- **File hasil** menampilkan file yang dibuat AI di `/root/serversaku_outputs/` sejak prompt terakhir.

## 6. Multi-server

Buka **Semua VPS** dari dashboard. Aplikasi menampilkan ringkasan CPU/memori/disk rata-rata, jumlah server online,
serta kartu per server yang dikelompokkan berdasarkan **Grup** yang kamu isi.

## 7. Setelan

- **Mode gelap**, **Warna dinamis Material You**, dan **Bahasa** (Indonesia/Inggris).
- **Riwayat notifikasi**, **Tentang & Donasi**, **Putuskan & ganti server**.
- **Update sistem**, **Ganti password SSH**, **Deteksi ulang server**, **Catatan konteks AI per server**.
- **SSH Key (Ed25519)**: buat, pasang ke `~/.ssh/authorized_keys`, atau salin public key.
- **Ekspor/impor konfigurasi**: file `.enc` terenkripsi dengan passphrase pilihanmu.

## 8. Widget

Tambahkan widget ServerSaku dari menu Widget launcher. Widget menampilkan nama/host server, status online,
CPU/RAM/disk terakhir, waktu update, dan hitung mundur backup harian pukul **02:30 waktu perangkat**.
Data widget diperbarui saat aplikasi aktif dan oleh foreground service.
