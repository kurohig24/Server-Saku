# Kebijakan Keamanan

## Model keamanan

- Kredensial SSH disimpan lokal di perangkat (Flutter SecureStorage / Keystore saat tersedia).
- Host key di-pin: setelah pertama kali dipercayai, koneksi berikutnya menolak perubahan sidik jari.
- Tidak ada backend milik pengembang. Traffic langsung dari perangkat ke server yang kamu masukkan.
- Konfigurasi yang diekspor dienkripsi dengan AES-256-GCM; kunci turunan memakai PBKDF2-HMAC-SHA256 (150.000 iterasi).
- `android:allowBackup="false"` mencegah kredensial masuk ke cadangan cloud.

## Batasan yang perlu diketahui

- Cleartext traffic diizinkan karena tunnel OpenCode lokal (`127.0.0.1`) dan web app yang URL-nya ditentukan pengguna.
- Aplikasi tidak menyediakan autentikasi tambahan; siapa pun yang membuka ponsel dan aplikasi bisa melihat profil tersimpan.
- Izinkan akses root SSH hanya untuk server yang kamu miliki.

## Melaporkan kerentanan

Jangan buka issue publik untuk kerentanan. Hubungi maintainer lewat email yang tercantum di profil GitHub
atau halaman Tentang aplikasi, sertakan langkah reproduksi dan dampaknya. Kami akan merespons secepatnya
dan merilis perbaikan sebelum detail dipublikasikan.
