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
    'common.busy': ('Masih ada proses yang berjalan.', 'A process is still running.'),
    'common.add': ('Tambah', 'Add'),
    'common.run': ('Jalankan', 'Run'),
    'common.back': ('Kembali', 'Back'),
    'common.more': ('Aksi lain', 'More actions'),
    'common.enabled': ('Aktif', 'On'),
    'common.disabled': ('Nonaktif', 'Off'),
    'common.minutes': ('{value} menit', '{value} minutes'),
    'common.notSet': ('Belum diatur', 'Not set'),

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
    'update.body': (
      'Versi baru ServerSaku sudah tersedia di GitHub Releases. Buka halaman rilis untuk mengunduh APK terbaru.',
      'A new ServerSaku version is available on GitHub Releases. Open the release page to download the latest APK.'),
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
    'settings.searchHint': ('Cari setelan…', 'Search settings…'),
    'settings.noResults': ('Tidak ada setelan yang cocok.', 'No matching settings.'),
    'settings.group.server': ('Server', 'Server'),
    'settings.group.appearance': ('Tampilan', 'Appearance'),
    'settings.group.security': ('Keamanan', 'Security'),
    'settings.group.data': ('Data & notifikasi', 'Data & notifications'),
    'settings.group.content': ('Layanan & web app', 'Services & web apps'),
    'settings.group.maintenance': ('Pemeliharaan', 'Maintenance'),
    'settings.group.about': ('Tentang', 'About'),
    'settings.serverSettings': ('Setelan server ini', 'This server settings'),
    'settings.serverSettingsSub': ('Nama, grup, warna, dan model AI default',
        'Name, group, color, and default AI model'),
    'settings.widget': ('Widget layar utama', 'Home screen widget'),
    'settings.widgetSub': ('Pratinjau dan interval pembaruan',
        'Preview and refresh interval'),
    'settings.notificationsSub': ('Kanal alert dan jam tenang', 'Alert channels and quiet hours'),
    'settings.pinSub': ('Ganti atau nonaktifkan PIN', 'Change or disable the PIN'),
    'widgetSettings.variants': ('Widget yang tersedia', 'Available widgets'),
    'widgetSettings.variantsSub': (
      'Status • Aksi Cepat • Teman Kucing. Tambah dari widget launcher, lalu pilih ServerSaku.',
      'Status • Quick Actions • Cat Companion. Add from the launcher widget picker, then choose ServerSaku.',
    ),
    'settings.serverNote': ('Catatan konteks AI', 'AI context note'),
    'settings.serverNoteSub': ('Dijadikan konteks saat chat AI',
        'Used as context in AI chat'),
    'settings.outputFolder': ('Folder file hasil AI', 'AI output folder'),
    'settings.backupSchedule': ('Jadwal backup', 'Backup schedule'),
    'settings.backupScheduleSub': ('Waktu backup harian di widget',
        'Daily backup time shown in the widget'),
    'settings.diagnostics': ('Diagnostik', 'Diagnostics'),
    'settings.diagnosticsSub': ('Latensi, OpenCode, penyimpanan, log terredaksi',
        'Latency, OpenCode, storage, redacted log'),
    'settings.footerVersion': ('ServerSaku {version}', 'ServerSaku {version}'),

    // Setelan notifikasi
    'notifSettings.title': ('Notifikasi', 'Notifications'),
    'notifSettings.service': ('Layanan berhenti', 'Service stopped'),
    'notifSettings.serviceSub': ('Kirim alert saat layanan aktif berhenti',
        'Alert when an active service stops'),
    'notifSettings.cpu': ('CPU tinggi (≥85%)', 'High CPU (≥85%)'),
    'notifSettings.disk': ('Disk hampir penuh (≥85%)', 'Disk almost full (≥85%)'),
    'notifSettings.memory': ('Memori hampir penuh (≥90%)', 'Memory almost full (≥90%)'),
    'notifSettings.quiet': ('Jam tenang', 'Quiet hours'),
    'notifSettings.quietSub': ('Tidak ada notifikasi pada rentang ini',
        'No notifications during this range'),
    'notifSettings.from': ('Mulai', 'From'),
    'notifSettings.to': ('Sampai', 'To'),
    'notifSettings.history': ('Buka riwayat notifikasi', 'Open notification history'),

    // Setelan widget
    'widgetSettings.title': ('Widget layar utama', 'Home screen widget'),
    'widgetSettings.preview': ('Pratinjau', 'Preview'),
    'widgetSettings.server': ('Server yang ditampilkan', 'Server shown'),
    'widgetSettings.interval': ('Interval pembaruan', 'Refresh interval'),
    'widgetSettings.intervalSub': ('Seberapa sering widget menyegarkan data saat aplikasi aktif',
        'How often the widget refreshes while the app is active'),
    'widgetSettings.hint': (
      'Widget tetap memakai data terakhir saat aplikasi tertutup. Launcher dapat menunda pembaruan untuk menghemat baterai.',
      'The widget keeps the last data while the app is closed. Launchers may delay updates to save battery.'),
    'widgetSettings.cpu': ('CPU', 'CPU'),
    'widgetSettings.mem': ('Memori', 'Memory'),
    'widgetSettings.disk': ('Disk', 'Disk'),

    // Setelan PIN
    'pinSettings.title': ('Kunci aplikasi', 'App lock'),
    'pinSettings.on': ('PIN aktif', 'PIN is active'),
    'pinSettings.off': ('PIN nonaktif', 'PIN is off'),
    'pinSettings.set': ('Buat PIN', 'Create PIN'),
    'pinSettings.change': ('Ganti PIN', 'Change PIN'),
    'pinSettings.disable': ('Nonaktifkan PIN', 'Disable PIN'),
    'pinSettings.recovery': (
      'PIN tidak bisa dipulihkan. Kalau kamu lupa PIN, hapus data aplikasi dari Setelan Android; konfigurasi server akan hilang.',
      'The PIN cannot be recovered. If you forget it, clear the app data from Android Settings; server configuration will be lost.'),
    'pinSettings.saved': ('PIN berhasil disimpan.', 'PIN saved.'),
    'pinSettings.wrongCurrent': ('PIN saat ini salah.', 'Current PIN is wrong.'),

    // Setelan server
    'serverSettings.title': ('Setelan server', 'Server settings'),
    'serverSettings.name': ('Nama server', 'Server name'),
    'serverSettings.group': ('Grup', 'Group'),
    'serverSettings.color': ('Warna label', 'Label color'),
    'serverSettings.model': ('Model AI default', 'Default AI model'),
    'serverSettings.modelHint': ('provider/model — kosongkan untuk otomatis',
        'provider/model — leave empty for automatic'),
    'serverSettings.hostKey': ('Host key SSH', 'SSH host key'),
    'serverSettings.hostKeySub': ('Sidik jari yang dipin untuk server ini',
        'Fingerprint pinned for this server'),
    'serverSettings.forget': ('Lupakan server', 'Forget server'),
    'serverSettings.forgetSub': ('Hapus profil dan host key dari perangkat',
        'Remove the profile and host key from this device'),
    'serverSettings.forgetTitle': ('Lupakan server ini?', 'Forget this server?'),
    'serverSettings.forgetBody': (
      'Profil, kredensial, dan host key akan dihapus dari perangkat. Data di VPS tidak berubah.',
      'The profile, credentials, and host key will be removed from this device. Data on the VPS is untouched.'),
    'serverSettings.saved': ('Setelan server disimpan.', 'Server settings saved.'),
    'serverSettings.color.tangerine': ('Oranye', 'Orange'),
    'serverSettings.color.pine': ('Hijau', 'Green'),
    'serverSettings.color.blue': ('Biru', 'Blue'),
    'serverSettings.color.pink': ('Pink', 'Pink'),
    'serverSettings.color.yellow': ('Kuning', 'Yellow'),

    // Diagnostik
    'diag.title': ('Diagnostik', 'Diagnostics'),
    'diag.run': ('Jalankan pemeriksaan', 'Run diagnostics'),
    'diag.running': ('Memeriksa…', 'Checking…'),
    'diag.latency': ('Latensi SSH', 'SSH latency'),
    'diag.connectedSince': ('Terhubung sejak', 'Connected since'),
    'diag.opencode': ('OpenCode', 'OpenCode'),
    'diag.storage': ('Penyimpanan VPS', 'VPS storage'),
    'diag.device': ('Perangkat', 'Device'),
    'diag.export': ('Ekspor log terredaksi', 'Export redacted log'),
    'diag.exportDone': ('Log diagnostik diekspor.', 'Diagnostics log exported.'),
    'diag.never': ('Belum pernah', 'Never'),
    'diag.running_': ('Berjalan', 'Running'),
    'diag.stopped': ('Tidak berjalan', 'Not running'),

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
    'ai.analyzingFile': ('📎 Membaca dan mengekstrak isi file…',
        '📎 Reading and extracting file contents…'),
    'ai.preview': ('Pratinjau', 'Preview'),
    'ai.outputFolder': ('Download/Server Saku', 'Download/Server Saku'),
    'ai.outputDownload': ('Unduh', 'Download'),
    'ai.outputDownloads': ('Unduh semua', 'Download all'),
    'ai.outputSaved': ('Tersimpan', 'Saved'),
    'ai.outputSave': ('Simpan ke perangkat', 'Save to device'),
    'ai.outputOpen': ('Buka', 'Open'),
    'ai.outputSavedTo': ('Tersimpan di {path}', 'Saved to {path}'),
    'ai.outputFolderReady': ('Folder Server Saku siap di Download.',
        'Server Saku folder is ready in Downloads.'),
    'ai.outputSaveFailed': ('Gagal menyimpan file ke perangkat.',
        'Could not save the file to the device.'),
    'ai.outputKind.image': ('Gambar', 'Image'),
    'ai.outputKind.video': ('Video', 'Video'),
    'ai.outputKind.pdf': ('Dokumen PDF', 'PDF document'),
    'ai.outputKind.text': ('Teks / kode', 'Text / code'),
    'ai.outputKind.doc': ('Dokumen', 'Document'),
    'ai.outputNoPreview': (
      'Pratinjau tidak tersedia untuk tipe ini. Ketuk Buka untuk membuka dengan aplikasi lain.',
      'No inline preview for this type. Tap Open to use another app.'),
    'ai.emptyHistory': ('Belum ada percakapan tersimpan.',
        'No saved conversations yet.'),
    'ai.deleteSession': ('Hapus percakapan', 'Delete conversation'),
    'ai.code': ('kode', 'code'),
    'ai.export': ('Ekspor chat', 'Export chat'),
    'ai.exportDone': ('Chat diekspor sebagai Markdown.', 'Chat exported as Markdown.'),
    'ai.searchHistory': ('Cari judul atau isi pesan…', 'Search titles or messages…'),
    'ai.noResults': ('Tidak ada percakapan yang cocok.', 'No matching conversations.'),
    'ai.messages': ('pesan', 'messages'),
    'ai.tokens': ('token', 'tokens'),
    'ai.preset': ('Preset', 'Preset'),
    'ai.presetTitle': ('Pilih gaya jawaban', 'Choose a reply style'),
    'ai.preset.default': ('Default', 'Default'),
    'ai.preset.sysadmin': ('Sysadmin', 'Sysadmin'),
    'ai.preset.short': ('Jawab singkat', 'Short answers'),
    'ai.preset.steps': ('Step-by-step', 'Step-by-step'),
    'ai.presetHint.default': ('Gaya bebas dari model', 'Let the model decide'),
    'ai.presetHint.sysadmin': ('Fokus Linux, perintah aman, dan verifikasi',
        'Linux focused, safe commands, and verification'),
    'ai.presetHint.short': ('Maksimal 3 kalimat, tanpa basa-basi',
        'At most 3 sentences, no small talk'),
    'ai.presetHint.steps': ('Langkah bernomor yang bisa langsung dijalankan',
        'Numbered, runnable steps'),
    'ai.presetPrompt.sysadmin': (
      'Kamu adalah sysadmin Linux berpengalaman. Berikan perintah yang aman, sebutkan risikonya, dan jelaskan cara memverifikasi hasilnya.',
      'You are an experienced Linux sysadmin. Give safe commands, mention risks, and explain how to verify the result.'),
    'ai.presetPrompt.short': (
      'Jawab sesingkat mungkin, maksimal 3 kalimat, tanpa basa-basi.',
      'Answer as briefly as possible, at most 3 sentences, no small talk.'),
    'ai.presetPrompt.steps': (
      'Jawab sebagai langkah bernomor yang ringkas dan bisa langsung dijalankan.',
      'Answer as short, numbered steps that can be run directly.'),
    // AI Command Copilot + effort + catatan server
    'ai.copilot': ('Copilot', 'Copilot'),
    'ai.copilotOn': ('Copilot aktif', 'Copilot on'),
    'ai.copilotOff': ('Copilot nonaktif', 'Copilot off'),
    'ai.copilotTitle': ('AI Command Copilot', 'AI Command Copilot'),
    'ai.copilotHint': (
      'AI akan mengusulkan perintah SSH. Kamu yang memutuskan untuk menjalankannya.',
      'The AI suggests SSH commands. You decide whether to run them.'),
    'ai.copilotPrompt': (
      'Kamu berada dalam mode AI Command Copilot. Untuk setiap perintah yang '
      'di usulkan, tampilkan blok kode dengan bahasa serversaku-command dan '
      'isi JSON satu baris: {"command":"...", "risk":"low|medium|high", '
      '"note":"penjelasan singkat"}. Jangan pernah menyuruh user menjalankan '
      'perintah destruktif tanpa peringatan. Utamakan perintah read-only dan '
      'jelaskan cara memverifikasi hasilnya.',
      'You are in AI Command Copilot mode. For every proposed command, output '
      'a fenced block with language serversaku-command containing one JSON '
      'line: {"command":"...", "risk":"low|medium|high", '
      '"note":"short explanation"}. Never suggest destructive commands '
      'without a warning. Prefer read-only commands and explain how to verify.'),
    'ai.commandRun': ('Jalankan', 'Run'),
    'ai.commandConfirm': ('Jalankan perintah ini?', 'Run this command?'),
    'ai.commandConfirmBody': (
      'Perintah akan dijalankan di VPS sebagai root. Pastikan kamu memahami '
      'risikonya sebelum melanjutkan.\n\n{command}',
      'This command will run on the VPS as root. Make sure you understand the '
      'risk before continuing.\n\n{command}'),
    'ai.commandConfirmSafe': (
      'Jalankan perintah read-only ini di VPS?\n\n{command}',
      'Run this read-only command on the VPS?\n\n{command}'),
    'ai.commandRisk.low': ('Aman', 'Safe'),
    'ai.commandRisk.medium': ('Hati-hati', 'Caution'),
    'ai.commandRisk.high': ('Berisiko', 'Risky'),
    'ai.commandRunning': ('Menjalankan perintah…', 'Running command…'),
    'ai.commandDone': ('Perintah selesai.', 'Command finished.'),
    'ai.commandFailed': ('Gagal menjalankan: {error}', 'Could not run: {error}'),
    'ai.commandBlocked': (
      'Perintah ini terlalu berisiko dan diblokir.',
      'This command is too risky and was blocked.'),
    'ai.effort': ('Effort', 'Effort'),
    'ai.effortTitle': ('Tingkat effort AI', 'AI effort level'),
    'ai.effort.low': ('Rendah • cepat', 'Low • fast'),
    'ai.effort.medium': ('Sedang • seimbang', 'Medium • balanced'),
    'ai.effort.high': ('Tinggi • mendalam', 'High • thorough'),
    'ai.effortHint.low': ('Jawab cepat dengan penalaran minimal.',
        'Answer quickly with minimal reasoning.'),
    'ai.effortHint.medium': ('Keseimbangan kecepatan dan ketelitian.',
        'Balance between speed and accuracy.'),
    'ai.effortHint.high': (
      'Pikirkan mendalam, cek edge case, dan verifikasi jawaban.',
      'Reason deeply, check edge cases, and verify the answer.'),
    'ai.effortPrompt.low': (
      'Gunakan effort rendah: jawab cepat dan ringkas, tanpa analisis panjang.',
      'Use low effort: answer quickly and concisely, without long analysis.'),
    'ai.effortPrompt.medium': (
      'Gunakan effort sedang: seimbangkan kecepatan dan ketelitian.',
      'Use medium effort: balance speed and accuracy.'),
    'ai.effortPrompt.high': (
      'Gunakan effort tinggi: pikirkan langkah demi langkah, pertimbangkan '
      'edge case, dan verifikasi jawaban sebelum mengirim.',
      'Use high effort: think step by step, consider edge cases, and verify '
      'the answer before replying.'),
    'ai.note': ('Catatan server', 'Server note'),
    'ai.noteTitle': ('Catatan konteks server', 'Server context note'),
    'ai.noteHint': (
      'Catatan ini disisipkan ke setiap prompt AI untuk server ini. '
      'Misal: "VPS produksi, jangan restart nginx tanpa konfirmasi".',
      'This note is added to every AI prompt for this server. '
      'E.g. "Production VPS, never restart nginx without confirmation".'),
    'ai.noteSaved': ('Catatan server disimpan.', 'Server note saved.'),
    'ai.notePrompt': (
      'Konteks server ini: {note}. Utamakan instruksi khusus server ini di atas petunjuk umum.',
      'Context for this server: {note}. Above all, follow these server-specific instructions.'),
    'ai.noteActive': ('Ada catatan', 'Note set'),
    'ai.healthTitle': ('Model AI belum siap', 'AI model is not ready'),
    'ai.noModelsHint': (
      'OpenCode berjalan tetapi tidak mengembalikan model. Coba lagi atau mulai ulang layanan di VPS.',
      'OpenCode is running but returned no models. Retry or restart the service on the VPS.'),
    'ai.restartOpenCode': ('Mulai ulang OpenCode', 'Restart OpenCode'),
    'ai.restartDone': ('OpenCode dimulai ulang.', 'OpenCode restarted.'),
    'ai.restartFailed': ('Gagal memulai ulang: {error}', 'Restart failed: {error}'),
    'ai.notReady': ('Model AI belum siap. Coba lagi dari banner di atas.',
        'The AI model is not ready. Retry from the banner above.'),
    'ai.emptyChat': ('Chat kosong. Tulis pertanyaan baru.',
        'Empty chat. Ask a new question.'),
    'ai.speak': ('Bacakan', 'Read aloud'),
    'ai.speaking': ('Membacakan jawaban…', 'Reading the answer aloud…'),
    'ai.regenerate': ('Buat ulang jawaban', 'Regenerate answer'),
    'ai.editSend': ('Edit & kirim ulang', 'Edit & resend'),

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
