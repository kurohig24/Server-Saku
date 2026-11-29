# Arsitektur

## Ringkasan

ServerSaku adalah aplikasi Flutter Android yang berbicara langsung ke VPS lewat SSH. Tidak ada server milik pengembang.

```
UI (Flutter)
 ├─ screens/        Dashboard, Services, WebApps, FileBrowser, AiChat, Settings, Servers, Terminal
 ├─ core/           Tema neobrutalis, widget bersama, dock navigasi, lokalisasi statis (L10n)
 ├─ state/          AppState (Provider): profil, koneksi, metrik, alert, widget, pengaturan
 └─ services/
     ├─ ssh_service.dart        Koneksi dartssh2, retry, tunnel lokal, host-key pinning
     ├─ remote_file_service.dart SFTP (client dipakai ulang), upload/download, search, chmod
     ├─ opencode_api.dart       HTTP ke tunnel 127.0.0.1 + SSH exec untuk `opencode api`
     ├─ platform_service.dart   MethodChannel ke Kotlin (foreground service, widget, accent)
     └─ config_transfer.dart    AES-256-GCM + PBKDF2 untuk ekspor/impor
```

## Alur koneksi

1. `ConnectScreen` mengirim `ServerProfile` ke `AppState.connect`.
2. `SshService.connect` membuka `SSHSocket`, memverifikasi pin pada `known_hosts`, lalu autentikasi.
3. `DiscoveryService` menjalankan perintah ringan di server untuk mendeteksi layanan systemd dan web app Nginx.
4. `AppState` mulai timer alert + foreground service, lalu `refreshWidget()`.
5. Jika koneksi putus, `_retry` memanggil `AppState.reconnect` yang diserialisasi (satu reconnect aktif).

## Host-key pinning

Sidik jari SSH disimpan sebagai `host:port SHA256:...` di SharedPreferences. Dialog konfirmasi hanya muncul
untuk host baru; setiap koneksi berikutnya membandingkan sidik jari dan menolak perubahan.

## SFTP

Satu `SftpClient` disimpan dan dipakai ulang per `SSHClient`. Client dibuang saat reconnect atau saat error
`SSHChannelOpenError`, mencegah kebocoran channel saat banyak operasi file berturut-turut.

## AI

`opencode api` dijalankan di server melalui SSH, lalu bind ke port lokal. Aplikasi memanggil REST API tunnel
melangkah `127.0.0.1:<port>`. Jawaban di-polling dengan filter waktu agar pesan lama tidak terbaca ulang;
file hasil difilter berdasarkan waktu mulai prompt.

## Native Android (Kotlin)

- `MainActivity`: MethodChannel `id.apps.serversaku/platform` — start/stop foreground service, update widget, baca warna aksen sistem.
- `ServerSakuService`: foreground service `dataSync` untuk menjaga timer monitoring.
- `ServerSakuWidget`: `AppWidgetProvider` + `RemoteViews`; countdown memakai `SystemClock.elapsedRealtime()`.

## Lokalisasi

`lib/core/l10n.dart` berisi peta statis `kunci → (ID, EN)`. Mengganti bahasa memperbarui `L10n.current` dan
`MaterialApp.locale`; shell dock melihat `AppState` agar label ikut berubah.

## Dependensi utama

`dartssh2`, `provider`, `flutter_secure_storage`, `shared_preferences`, `google_fonts`, `file_picker`,
`http`, `cryptography`, `flutter_local_notifications` (via channel native), `flutter_launcher_icons`.
