# Kebijakan Privasi

Terakhir diperbarui: 29 November 2026

ServerSaku adalah alat pengelola VPS yang berjalan sepenuhnya di perangkat Anda. Kami tidak mengoperasikan
server backend untuk aplikasi ini.

## Data yang disimpan

Seluruh kredensial SSH (alamat host, port, username, password), sidik jari host key, daftar layanan,
riwayat metrik, alert, dan konfigurasi disimpan secara lokal di perangkat. Kami tidak mengunggahnya.

Saat Anda memakai fitur AI, prompt dan lampiran file dikirim melalui koneksi SSH ke server yang Anda
konfigurasi sendiri (OpenCode). Kami tidak menerima atau menyimpan percakapan tersebut.

File konfigurasi hasil ekspor dienkripsi di perangkat dengan passphrase yang Anda masukkan.

## Izin

| Izin | Kegunaan |
|---|---|
| `INTERNET`, `ACCESS_NETWORK_STATE` | Koneksi SSH ke VPS dan tunnel lokal OpenCode |
| `POST_NOTIFICATIONS` | Notifikasi alert layanan dan metrik |
| `FOREGROUND_SERVICE`, `FOREGROUND_SERVICE_DATA_SYNC` | Menjaga monitoring tetap berjalan di latar belakang |

## Penghapusan data

Profil server bisa dihapus kapan saja dari layar login atau Setelan. Menu Setelan juga menyediakan
"Putuskan & ganti server", "Ganti password SSH", serta ekspor/impor konfigurasi terenkripsi.
Menghapus aplikasi menghapus seluruh data lokalnya.

## Pihak ketiga

Tidak ada SDK iklan, analitik, atau crash reporting. Tidak ada login akun pihak ketiga.

## Kontak

Untuk pertanyaan privasi, hubungi maintainer melalui profil GitHub atau email yang tercantum di
halaman Tentang aplikasi.
