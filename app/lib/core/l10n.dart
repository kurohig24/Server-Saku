import 'package:flutter/material.dart';

enum AppLanguage { id, en }

/// Terjemahan ringan tanpa generator. Cukup panggil `L10n.t('key')` di widget;
/// AppState memanggil notifyListeners saat bahasa berubah sehingga UI ikut
/// dibangun ulang.
abstract final class L10n {
  static AppLanguage current = AppLanguage.id;

  static Locale get locale =>
      Locale(current == AppLanguage.id ? 'id' : 'en');

  static List<Locale> get supportedLocales => const [
        Locale('id'),
        Locale('en'),
      ];

  static String get languageName =>
      current == AppLanguage.id ? 'Bahasa Indonesia' : 'English';

  static String t(String key, [Map<String, String>? vars]) {
    final entry = _values[key];
    var text = entry == null
        ? key
        : (current == AppLanguage.id ? entry.$1 : entry.$2);
    if (vars != null) {
      for (final item in vars.entries) {
        text = text.replaceAll('{${item.key}}', item.value);
      }
    }
    return text;
  }

  /// (Indonesia, English)
  static const Map<String, (String, String)> _values = {
    // Navigasi & umum
    'nav.dashboard': ('Dashboard', 'Dashboard'),
    'nav.services': ('Layanan', 'Services'),
    'nav.web': ('Web', 'Web'),
    'nav.files': ('File', 'Files'),
    'nav.ai': ('AI', 'AI'),
    'nav.settings': ('Setelan', 'Settings'),
    'common.cancel': ('Batal', 'Cancel'),
    'common.save': ('Simpan', 'Save'),
    'common.delete': ('Hapus', 'Delete'),
    'common.active': ('Aktif', 'Active'),
    'common.copy': ('Salin', 'Copy'),
    'common.copied': ('Disalin ke clipboard', 'Copied to clipboard'),
    'common.close': ('Tutup', 'Close'),
    'file.select': ('Pilih beberapa', 'Select multiple'),
    'file.selected': ('dipilih', 'selected'),
    'file.undo': ('Urungkan', 'Undo'),
    'file.trashed': ('dipindah ke sampah', 'moved to trash'),
    'file.deleteSelected': ('Hapus yang dipilih', 'Delete selected'),
    'file.exitSelection': ('Selesai memilih', 'Done selecting'),
    'common.download': ('Unduh', 'Download'),
    'common.upload': ('Unggah', 'Upload'),
    'common.search': ('Cari', 'Search'),
    'common.rename': ('Ganti nama', 'Rename'),
    'common.chmod': ('Ubah izin', 'Change permissions'),
    'common.open': ('Buka', 'Open'),
    'common.view': ('Lihat', 'View'),
    'common.refresh': ('Muat ulang', 'Refresh'),
    'common.retry': ('Coba lagi', 'Retry'),
    'common.connected': ('terhubung', 'connected'),
    'common.disconnected': ('terputus', 'disconnected'),
    'common.online': ('Online', 'Online'),
    'common.offline': ('Offline', 'Offline'),
    'common.loading': ('Memuat…', 'Loading…'),
    'common.empty': ('Belum ada data.', 'No data yet.'),
    'common.failed': ('Gagal: {error}', 'Failed: {error}'),
    'common.saved': ('Tersimpan.', 'Saved.'),
    'common.yes': ('Ya', 'Yes'),
    'common.no': ('Tidak', 'No'),
    'common.add': ('Tambah', 'Add'),
    'common.run': ('Jalankan', 'Run'),
    'common.back': ('Kembali', 'Back'),

    // Login
    'login.title': ('VPS di saku kamu.', 'Your VPS in your pocket.'),
    'login.subtitle': (
      'Cukup masukkan IP dan password SSH. Semua layanan, web app, dan terminal server kamu jadi satu di sini.',
      'Just enter the IP and SSH password. Every service, web app and terminal lives in one place.'
    ),
    'login.savedServers': ('Server tersimpan', 'Saved servers'),
    'login.savedServersSub': ('Ketuk untuk mengisi form lalu terhubung',
        'Tap to fill the form and reconnect'),
    'login.active': ('Aktif', 'Active'),
    'login.name': ('Nama server', 'Server name'),
    'login.group': ('Grup (mis. Produksi)', 'Group (e.g. Production)'),
    'login.host': ('IP address atau hostname', 'IP address or hostname'),
    'login.username': ('Username', 'Username'),
    'login.port': ('Port', 'Port'),
    'login.password': ('Password SSH', 'SSH password'),
    'login.useKey': ('Gunakan SSH key', 'Use SSH key'),
    'login.newKey': ('Key baru', 'New key'),
    'login.createKey': ('Buat key', 'Create key'),
    'login.connect': ('Hubungkan', 'Connect'),
    'login.connecting': ('Menghubungkan…', 'Connecting…'),
    'login.secure': ('Kredensial tersimpan aman di perangkat',
        'Credentials are stored securely on this device'),
    'login.newDevice': ('Perangkat baru', 'New device'),
    'login.newDeviceBody': (
      'Server ini belum pernah dikenal. Pastikan sidik jari berikut cocok dengan SSH server kamu sebelum melanjutkan.',
      'This server has not been seen before. Make sure the fingerprint below matches your SSH server before continuing.'
    ),
    'login.trust': ('Percayai & simpan', 'Trust & save'),

    // Dashboard
    'dash.hello': ('Halo, {name} 👋', 'Hi, {name} 👋'),
    'dash.health': ('Kesehatan server', 'Server health'),
    'dash.healthSub': ('Diperbarui otomatis saat kamu membuka halaman',
        'Refreshed automatically when you open this page'),
    'dash.cpu': ('CPU', 'CPU'),
    'dash.memory': ('Memori', 'Memory'),
    'dash.storage': ('Penyimpanan', 'Storage'),
    'dash.uptime': ('Uptime', 'Uptime'),
    'dash.used': ('terpakai', 'used'),
    'dash.darkMode': ('Mode gelap', 'Dark mode'),
    'dash.lightMode': ('Mode terang', 'Light mode'),
    'dash.quickActions': ('Aksi cepat', 'Quick actions'),
    'dash.quickSub': ('Jalankan perintah langsung di server',
        'Run commands directly on the server'),
    'dash.terminal': ('Terminal', 'Terminal'),
    'dash.restart': ('Restart', 'Restart'),
    'dash.backup': ('Backup database', 'Backup database'),
    'dash.backupSub': ('Jalankan script backup-db.sh sekarang',
        'Run the backup-db.sh script now'),
    'dash.services': ('Layanan', 'Services'),
    'dash.servicesSub': ('Status singkat dari systemd', 'Quick systemd status'),
    'dash.allServers': ('Semua VPS', 'All servers'),
    'dash.allServersSub': ('Ringkasan semua server tersimpan',
        'Overview of every saved server'),
    'dash.nextBackup': ('Backup berikutnya', 'Next backup'),
    'dash.restartTitle': ('Restart server?', 'Restart server?'),
    'dash.restartBody': (
      'Server akan reboot dan koneksi SSH terputus. Simpan dulu pekerjaan penting kamu.',
      'The server will reboot and the SSH connection will drop. Save your important work first.'
    ),
    'dash.restartConfirm': ('Ya, restart', 'Yes, restart'),
    'dash.backupTitle': ('Jalankan backup DB?', 'Run database backup?'),
    'dash.backupBody': (
      'Menjalankan /root/scripts/backup-db.sh sekarang. Hasilnya tersimpan di folder /root/backups di VPS.',
      'Runs /root/scripts/backup-db.sh now. The result is stored in /root/backups on the VPS.'
    ),
    'dash.backupDone': ('Backup selesai.', 'Backup finished.'),

    // Setelan
    'settings.title': ('Pengaturan', 'Settings'),
    'pin.title': ('ServerSaku terkunci', 'ServerSaku is locked'),
    'pin.subtitle': ('Masukkan PIN untuk membuka aplikasi',
        'Enter your PIN to open the app'),
    'pin.enter': ('PIN', 'PIN'),
    'pin.unlock': ('Buka', 'Unlock'),
    'pin.checking': ('Memeriksa…', 'Checking…'),
    'pin.hint': ('PIN minimal 4 angka', 'PIN must be at least 4 digits'),
    'pin.wrong': ('PIN salah', 'Wrong PIN'),
    'settings.pinLock': ('Kunci aplikasi (PIN)', 'App lock (PIN)'),
    'settings.pinLockSub': ('Minta PIN saat aplikasi dibuka',
        'Require a PIN when the app opens'),
    'pin.setTitle': ('Buat PIN baru', 'Create a new PIN'),
    'pin.confirm': ('Ulangi PIN', 'Confirm PIN'),
    'pin.mismatch': ('PIN tidak sama', 'PINs do not match'),
    'pin.disableTitle': ('Nonaktifkan PIN', 'Disable PIN'),
    'pin.current': ('PIN saat ini', 'Current PIN'),
    'pin.saved': ('PIN tersimpan', 'PIN saved'),
    'pin.disabled': ('PIN dinonaktifkan', 'PIN disabled'),
    'update.title': ('Update tersedia', 'Update available'),
    'update.check': ('Cek update', 'Check for updates'),
    'update.checkSub': ('Cek rilis terbaru di GitHub',
        'Check the latest release on GitHub'),
    'update.none': ('Sudah versi terbaru', 'You are up to date'),
    'update.open': ('Buka rilis', 'Open release'),
    'update.later': ('Nanti', 'Later'),
    'update.failed': ('Gagal memeriksa update', 'Could not check for updates'),
    'settings.widgetServer': ('Server untuk widget', 'Widget server'),
    'settings.widgetServerSub': ('Pilih profil yang ditampilkan di widget',
        'Choose which profile the widget shows'),
    'settings.activeServer': ('Server aktif', 'Active server'),
    'settings.dark': ('Mode gelap', 'Dark mode'),
    'settings.dynamicColor': ('Warna dinamis (Material You)',
        'Dynamic color (Material You)'),
    'settings.dynamicColorSub': ('Ikuti warna wallpaper Android 12+',
        'Follow the Android 12+ wallpaper colors'),
    'settings.language': ('Bahasa', 'Language'),
    'settings.notifications': ('Riwayat notifikasi', 'Notification history'),
    'settings.about': ('Tentang & Donasi', 'About & Donation'),
    'settings.disconnect': ('Putuskan & ganti server', 'Disconnect & switch server'),
    'settings.update': ('Update sistem', 'System update'),
    'settings.updateSub': ('apt-get update && upgrade', 'apt-get update && upgrade'),
    'settings.password': ('Ganti password SSH', 'Change SSH password'),
    'settings.passwordSub': ('Simpan password baru di perangkat',
        'Save the new password on this device'),
    'settings.rediscover': ('Deteksi ulang server', 'Rediscover server'),
    'settings.rediscoverSub': ('Scan layanan & web app dari awal',
        'Rescan services & web apps from scratch'),
    'settings.sshKey': ('SSH Key (Ed25519)', 'SSH Key (Ed25519)'),
    'settings.sshKeyOn': ('Tersimpan di perangkat', 'Stored on this device'),
    'settings.sshKeyOff': ('Belum dibuat', 'Not created yet'),
    'settings.installKey': ('Pasang ke VPS ini', 'Install on this VPS'),
    'settings.installKeySub': ('Tambah ke ~/.ssh/authorized_keys',
        'Append to ~/.ssh/authorized_keys'),
    'settings.copyKey': ('Salin public key', 'Copy public key'),
    'settings.export': ('Ekspor konfigurasi', 'Export configuration'),
    'settings.exportSub': ('File terenkripsi dengan password pilihanmu',
        'Encrypted file protected by your passphrase'),
    'settings.import': ('Impor konfigurasi', 'Import configuration'),
    'settings.importSub': ('Pulihkan profil, layanan, dan web app',
        'Restore profiles, services and web apps'),
    'settings.group': ('Grup', 'Group'),
    'settings.footer': (
      'ServerSaku {version} — kredensial SSH disimpan di Android Keystore. Pastikan hanya kamu yang memegang perangkat ini.',
      'ServerSaku {version} — SSH credentials are stored in the Android Keystore. Keep this device to yourself.'
    ),

    // Terminal
    'term.title': ('Terminal SSH', 'SSH Terminal'),
    'term.ctrlC': ('Kirim Ctrl+C', 'Send Ctrl+C'),
    'term.disconnect': ('Putuskan shell', 'Close shell'),
    'term.hint': ('Ketik perintah (alternatif keyboard)…',
        'Type a command (keyboard fallback)…'),

    // File
    'file.title': ('File Server', 'Server Files'),
    'file.upload': ('Unggah dari HP', 'Upload from phone'),
    'file.multiUpload': ('Unggah beberapa file', 'Upload multiple files'),
    'file.grid': ('Tampilan grid', 'Grid view'),
    'file.list': ('Tampilan list', 'List view'),
    'file.searchHint': ('Cari nama file di folder ini…',
        'Search file names in this folder…'),
    'file.searchRemote': ('Cari di seluruh VPS', 'Search the whole VPS'),
    'file.renameTitle': ('Ganti nama', 'Rename'),
    'file.chmodTitle': ('Ubah izin (chmod)', 'Change permissions (chmod)'),
    'file.newName': ('Nama baru', 'New name'),
    'file.mode': ('Mode (mis. 644 atau 755)', 'Mode (e.g. 644 or 755)'),
    'file.deleteTitle': ('Hapus {type}?', 'Delete {type}?'),
    'file.deleteBody': ('{path} akan dihapus permanen dari VPS.',
        '{path} will be permanently deleted from the VPS.'),
    'file.uploading': ('Mengunggah…', 'Uploading…'),
    'file.uploaded': ('File berhasil diunggah.', 'File uploaded.'),
    'file.renamed': ('Nama berhasil diubah.', 'Renamed.'),
    'file.chmodDone': ('Izin diubah ke {mode}.', 'Permissions changed to {mode}.'),
    'file.previewTooBig': ('File terlalu besar untuk pratinjau. Unduh saja.',
        'File is too large to preview. Download it instead.'),
    'file.previewUnsupported': ('Pratinjau tidak tersedia untuk tipe file ini.',
        'Preview is not available for this file type.'),

    // AI
    'ai.title': ('AI Assistant', 'AI Assistant'),
    'ai.newChat': ('Chat baru', 'New chat'),
    'ai.history': ('Riwayat chat', 'Chat history'),
    'ai.clear': ('Bersihkan chat', 'Clear chat'),
    'ai.model': ('Model: {model}', 'Model: {model}'),
    'ai.loadingModels': ('Memuat model…', 'Loading models…'),
    'ai.noModel': ('tidak ada', 'none'),
    'ai.hint': ('Tanya apa saja…', 'Ask anything…'),
    'ai.attach': ('Lampirkan file', 'Attach a file'),
    'ai.send': ('Kirim', 'Send'),
    'ai.stop': ('Hentikan', 'Stop'),
    'ai.you': ('Kamu', 'You'),
    'ai.welcome': (
      'Halo! Model aktif: {model}. Ketik pertanyaan atau lampirkan file dari HP.',
      'Hi! Active model: {model}. Ask a question or attach a file from your phone.'
    ),
    'ai.noModels': ('Terhubung, tapi tidak ada model tersedia.',
        'Connected, but no model is available.'),
    'ai.connecting': ('Menghubungkan ke OpenCode di VPS…',
        'Connecting to OpenCode on the VPS…'),
    'ai.connectFailed': ('Gagal terhubung ke OpenCode: {error}',
        'Failed to connect to OpenCode: {error}'),
    'ai.stopping': ('Menghentikan…', 'Stopping…'),
    'ai.outputs': ('File hasil', 'Output files'),
    'ai.preview': ('Pratinjau', 'Preview'),
    'ai.emptyHistory': ('Belum ada percakapan tersimpan.',
        'No saved conversations yet.'),
    'ai.deleteSession': ('Hapus percakapan', 'Delete conversation'),

    // Multi server
    'multi.title': ('Semua VPS', 'All Servers'),
    'multi.subtitle': (
      'Ringkasan semua profil tersimpan. Data diambil langsung lewat SSH.',
      'Overview of every saved profile, fetched live over SSH.'
    ),
    'multi.totalCpu': ('CPU rata-rata', 'Average CPU'),
    'multi.totalMem': ('Memori terpakai', 'Memory used'),
    'multi.totalDisk': ('Disk terpakai', 'Disk used'),
    'multi.scan': ('Pindai semua', 'Scan all'),
    'multi.scanning': ('Memindai…', 'Scanning…'),
    'multi.noProfiles': ('Belum ada profil VPS tersimpan.',
        'No saved VPS profiles yet.'),
    'multi.history': ('Riwayat kesehatan', 'Health history'),
    'multi.group': ('Grup {name}', 'Group {name}'),
    'multi.never': ('Belum pernah terhubung', 'Never connected'),

    // Notifikasi
    'notif.title': ('Riwayat notifikasi', 'Notification history'),
    'notif.empty': ('Belum ada notifikasi.', 'No notifications yet.'),
    'notif.clear': ('Bersihkan riwayat', 'Clear history'),
    'notif.cleared': ('Riwayat dibersihkan.', 'History cleared.'),

    // Tentang
    'about.title': ('Tentang & Donasi', 'About & Donation'),
  };
}
