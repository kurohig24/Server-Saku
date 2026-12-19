# 🏗 Arsitektur ServerSaku

## Ringkasan

ServerSaku adalah aplikasi Flutter (Android) yang berbicara langsung ke VPS lewat SSH.
Tidak ada server milik pengembang; semua data tersimpan di perangkat.

```
UI (Flutter)
 ├─ main.dart        MaterialApp, rute, splash, MainShell (dock/rail, lazy tabs)
 ├─ screens/        Dashboard, Services, WebApps, FileBrowser, AiChat, Terminal, Ops, Settings, ...
 ├─ core/           Glass UI, tema, L10n statis, dock, responsive, tab_scope, widgets
 ├─ data/           Model (ServerProfile, ServiceDef, WebAppDef, ops models) + AppStore
 ├─ state/          AppState (Provider): profil, koneksi, metrik, alert, widget, preferensi
 └─ services/       SSH, probe, discovery, SFTP, AI, MCP, deploy, DNS, backup, SSL, ...
```

## Lapisan utama

| Lapisan | Tanggung jawab |
|---|---|
| `screens/` | Tampilan per fitur; sebagian besar adalah `StatefulWidget` dengan data dari `AppState` |
| `core/` | Design system: `GlassPanel`, `SoftCard`, `Palette`, tema, lokalisasi, dock, `TabScope` |
| `state/` | `AppState extends ChangeNotifier` — sumber kebenaran tunggal untuk sesi & preferensi |
| `services/` | I/O: SSH/SFTP, probe metrik, AI API, MCP, Docker, DNS, restic, dsb. |
| `data/` | Model imutabel + penyimpanan persisten (`AppStore` di atas SharedPreferences & Keystore) |

## Alur koneksi

1. `ConnectScreen` membentuk `ServerProfile` dan memanggil `AppState.connect`.
2. `SshService.connect` membuka socket SSH, memverifikasi host key yang di-pin, lalu autentikasi.
3. `DiscoveryService` menjalankan perintah ringan untuk mendeteksi unit systemd, proses, dan web app Nginx.
4. `AppState` memulai timer alert dan foreground service monitoring, lalu memperbarui widget.
5. Koneksi putus → `AppState.reconnect` diserialisasi supaya hanya satu percobaan berjalan.

## Host-key pinning

Sidik jari disimpan sebagai `host:port SHA256:...` di SharedPreferences. Dialog konfirmasi hanya
muncul untuk host baru; koneksi berikutnya membandingkan sidik jari dan menolak perubahan.

## SFTP

Satu `SftpClient` dipakai ulang per `SSHClient` dan dibuang saat reconnect atau saat
`SSHChannelOpenError`, mencegah kebocoran channel saat banyak operasi file berturut-turut.

## AI

Agen (OpenCode / Hermes) dijalankan di VPS melalui SSH dan diekspos lewat tunnel lokal.
Aplikasi memanggil API-nya via `127.0.0.1:<port>` di dalam kanal SSH; tidak ada port publik yang dibuka.
Kartu usulan perintah diklasifikasi risikonya sebelum eksekusi dan setiap aksi berisiko masuk audit log.

## Performa UI

- **Lazy tab**: `MainShell` hanya membangun tab yang pernah dibuka, lalu menyimpannya di `IndexedStack`.
- **Scoped rebuild**: layar memakai `context.select<AppState, T>` untuk field yang dipakai saja,
  sehingga notifikasi state lain tidak membangun ulang seluruh pohon widget.
- **TabScope**: `Timer.periodic` tidak dipengaruhi `TickerMode`, jadi timer layar nonaktif
  berhenti bekerja saat tabnya tidak aktif.
- **RepaintBoundary** pada kartu & panel kaca; blur `BackdropFilter` diminimalkan.
- `flutter build apk --split-per-abi` memangkas APK dari ~76 MB menjadi ~27–30 MB per ABI.

## Keamanan

- Kredensial & API key disimpan di Android Keystore melalui `flutter_secure_storage`.
- Export/import konfigurasi: AES-256-GCM dengan kunci PBKDF2 dari passphrase pengguna.
- Aksi destruktif (restart, hapus, kill, reboot) meminta PIN bila diaktifkan, dan dicatat di audit log.
