# 🔐 Kebijakan Privasi

Terakhir diperbarui: 19 Desember 2026

ServerSaku adalah alat pengelola VPS yang berjalan sepenuhnya di perangkat Anda.
Kami tidak mengoperasikan server backend untuk aplikasi ini.

## Data yang disimpan

Seluruh kredensial SSH (alamat host, port, username, password/key), sidik jari host key,
daftar layanan, riwayat metrik, alert, dan konfigurasi disimpan **lokal di perangkat**
(Android Keystore + penyimpanan aplikasi). Kami tidak mengunggahnya.

Saat Anda memakai fitur AI, prompt dan lampiran file dikirim melalui koneksi SSH ke server
yang Anda konfigurasi sendiri (OpenCode / Hermes / MCP). Kami tidak menerima atau menyimpan
percakapan tersebut.

File konfigurasi hasil ekspor dienkripsi di perangkat dengan passphrase yang Anda masukkan.

## Izin

| Izin | Kegunaan |
|---|---|
| `INTERNET`, `ACCESS_NETWORK_STATE` | Koneksi SSH ke VPS dan tunnel lokal |
| `POST_NOTIFICATIONS` | Notifikasi alert layanan, metrik, dan SSL |
| `FOREGROUND_SERVICE`, `FOREGROUND_SERVICE_DATA_SYNC` | Menjaga monitoring tetap berjalan di latar belakang |
| `READ/WRITE_EXTERNAL_STORAGE` (≤ Android 10) | Menyimpan hasil unduhan/transfer |

## Penghapusan data

Profil server bisa dihapus kapan saja dari layar login atau Setelan. Menu Setelan juga menyediakan
"Putuskan & ganti server", "Ganti password SSH", serta ekspor/impor konfigurasi terenkripsi.
Menghapus aplikasi menghapus seluruh data lokalnya.
