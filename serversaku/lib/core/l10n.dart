import 'package:flutter/material.dart';

enum AppLanguage { id, en }

/// Terjemahan ringan tanpa generator. Cukup panggil `L10n.t('key')` di widget;
/// AppState memanggil notifyListeners saat bahasa berubah sehingga UI ikut
/// dibangun ulang.
abstract final class L10n {
  static AppLanguage current = AppLanguage.id;

  static Locale get locale => Locale(current == AppLanguage.id ? 'id' : 'en');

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
    // Orientasi pertama kali
    'onboarding.skip': ('Lewati', 'Skip'),
    'onboarding.next': ('Lanjut', 'Next'),
    'onboarding.done': ('Selesai', 'Done'),
    'onboarding.connect': ('Hubungkan server', 'Connect a server'),
    'onboarding.eyebrow': ('Panduan singkat', 'Quick tour'),
    'onboarding.title1': (
      'Kelola VPS dari HP',
      'Manage your VPS from your phone',
    ),
    'onboarding.body1': (
      'SSH, Docker, Nginx, dan file manager dalam satu aplikasi. Tanpa laptop, '
          'tanpa langganan.',
      'SSH, Docker, Nginx and a file manager in one app. No laptop, '
          'no subscription.',
    ),
    'onboarding.title2': ('Yang bisa kamu lakukan', 'What you can do'),
    'onboarding.body2': (
      'Semua fitur berjalan dari perangkatmu, terhubung ke server lewat SSH.',
      'Everything runs from your device, connected to your server over SSH.',
    ),
    'onboarding.title3': ('Aman, lokal, gratis', 'Safe, local, free'),
    'onboarding.body3': (
      'Kredensial dan data tetap di perangkatmu, bukan di server kami.',
      'Credentials and data stay on your device, not on our servers.',
    ),
    'onboarding.trust1': ('Kredensial aman', 'Credentials stay safe'),
    'onboarding.trust1Sub': (
      'Password & key di Android Keystore',
      'Passwords & keys in Android Keystore',
    ),
    'onboarding.trust2': ('Data di perangkat', 'Data on your device'),
    'onboarding.trust2Sub': (
      'Tersimpan lokal, bukan di cloud',
      'Stored locally, not in the cloud',
    ),
    'onboarding.trust3': ('Gratis & open source', 'Free & open source'),
    'onboarding.trust3Sub': (
      'Lisensi MIT, tanpa paywall',
      'MIT licensed, no paywall',
    ),
    'onboarding.demoMap': ('Lihat contoh peta', 'See a sample map'),
    'onboarding.replayHint': (
      'Panduan ini bisa dibuka lagi di Setelan → Bantuan.',
      'You can reopen this guide in Settings → Help.',
    ),
    'onboarding.replay': ('Panduan & tur aplikasi', 'Guide & app tour'),
    'onboarding.replaySub': (
      'Lihat lagi orientasi singkat dan contoh peta.',
      'Replay the quick tour and sample map.',
    ),
    'settings.group.help': ('Bantuan', 'Help'),
    'demo.banner': ('Mode contoh · data fiktif', 'Demo mode · fictional data'),
    'demo.connect': ('Hubungkan server', 'Connect server'),
    // Web apps realtime
    'webapps.title': ('Web Apps', 'Web Apps'),
    'webapps.subtitle': (
      'Domain & aplikasi web terdeteksi dari VPS ini. Daftar diperbarui '
          'otomatis; aplikasi ber-port lokal dibuka lewat tunnel SSH.',
      'Domains & web apps detected from this VPS. The list refreshes '
          'automatically; local-port apps open over an SSH tunnel.',
    ),
    'webapps.live': ('Realtime', 'Live'),
    'webapps.auto': ('otomatis tiap {seconds} dtk', 'auto every {seconds}s'),
    'webapps.count': ('{count} web app', '{count} web apps'),
    'webapps.scanning': ('Memindai…', 'Scanning…'),
    'webapps.refresh': ('Pindai ulang', 'Rescan'),
    'webapps.empty': (
      'Belum ada web app atau domain terdeteksi di VPS ini.',
      'No web apps or domains detected on this VPS yet.',
    ),
    'webapps.tunnel': ('Tunnel • {host}:{port}', 'Tunnel • {host}:{port}'),
    'webapps.source.nginx': ('Nginx', 'Nginx'),
    'webapps.source.apache': ('Apache', 'Apache'),
    'webapps.source.litespeed': (
      'LiteSpeed / CyberPanel',
      'LiteSpeed / CyberPanel',
    ),
    'webapps.source.cloudflared': ('Cloudflare Tunnel', 'Cloudflare Tunnel'),
    'webapps.source.caddy': ('Caddy', 'Caddy'),
    'webapps.source.certbot': (
      "Sertifikat Let's Encrypt",
      "Let's Encrypt certificate",
    ),
    'webapps.source.port': (
      'Port lokal • tunnel SSH',
      'Local port • SSH tunnel',
    ),
    'webapps.source.server': ('Konfigurasi web server', 'Web server config'),
    'webapps.detected': ('Terdeteksi dari {source}', 'Detected from {source}'),
    'common.cancel': ('Batal', 'Cancel'),
    'common.discard': ('Buang perubahan', 'Discard changes'),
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
    'common.busy': (
      'Masih ada proses yang berjalan.',
      'A process is still running.',
    ),
    'common.add': ('Tambah', 'Add'),
    'common.run': ('Jalankan', 'Run'),
    'common.back': ('Kembali', 'Back'),
    'common.more': ('Aksi lain', 'More actions'),
    'common.enabled': ('Aktif', 'On'),
    'common.disabled': ('Nonaktif', 'Off'),
    'common.minutes': ('{value} menit', '{value} minutes'),
    'common.notSet': ('Belum diatur', 'Not set'),
    'app.exitHint': (
      'Tekan kembali sekali lagi untuk keluar aplikasi',
      'Press back once more to exit the app',
    ),

    // Login
    'login.title': ('VPS di saku kamu.', 'Your VPS in your pocket.'),
    'login.titlePre': ('VPS di ', 'Your VPS in your '),
    'login.titleHl': ('saku', 'pocket'),
    'login.titlePost': (' kamu.', '.'),
    'login.subtitle': (
      'Hubungkan lewat SSH langsung dari ponsel. Kredensial tetap di perangkat, bukan di server kami.',
      'Connect over SSH straight from your phone. Credentials stay on the device, never on our servers.',
    ),
    'login.savedServers': ('Server tersimpan', 'Saved servers'),
    'login.savedServersSub': (
      'Ketuk untuk mengisi form lalu terhubung',
      'Tap to fill the form and reconnect',
    ),
    'login.active': ('Aktif', 'Active'),
    'login.name': ('Nama server', 'Server name'),
    'login.group': ('Grup', 'Group'),
    'login.host': ('IP address atau hostname', 'IP address or hostname'),
    'login.hostShort': ('Host / IP', 'Host / IP'),
    'login.username': ('Username', 'Username'),
    'login.userShort': ('Username', 'Username'),
    'login.manage': ('Kelola', 'Manage'),
    'login.newServer': ('+ Baru', '+ New'),
    'login.optional': ('Opsional', 'Optional'),
    'login.hostRequired': ('Wajib diisi', 'Required'),
    'login.passwordRequired': ('Wajib diisi', 'Required'),
    'login.privacyHeading': ('Privasi dulu', 'Privacy first'),
    'login.privacy1Title': (
      'Kunci SSH tidak pernah dikirim',
      'SSH keys are never sent',
    ),
    'login.privacy1Body': (
      'Private key disimpan di keystore perangkat, bukan di cloud.',
      'The private key lives in the device keystore, not the cloud.',
    ),
    'login.privacy2Title': (
      'Tanpa akun, tanpa perantara',
      'No account, no middleman',
    ),
    'login.privacy2Body': (
      'Tidak ada server kami di tengah — HP bicara langsung ke VPS.',
      'No server of ours in between — your phone talks straight to the VPS.',
    ),
    'login.privacy3Title': (
      'Sesi dienkripsi SSH',
      'Sessions use SSH encryption',
    ),
    'login.privacy3Body': (
      'Semua perintah lewat kanal terenkripsi, port default 22.',
      'Every command runs over an encrypted channel, default port 22.',
    ),
    'login.port': ('Port', 'Port'),
    'login.password': ('Password SSH', 'SSH password'),
    'login.useKey': ('Gunakan SSH key', 'Use SSH key'),
    'login.newKey': ('Key baru', 'New key'),
    'login.createKey': ('Buat key', 'Create key'),
    'login.connect': ('Hubungkan', 'Connect'),
    'login.connecting': ('Menghubungkan…', 'Connecting…'),
    'login.secure': (
      'Kredensial tersimpan aman di perangkat',
      'Credentials are stored securely on this device',
    ),
    'login.newDevice': ('Perangkat baru', 'New device'),
    'login.newDeviceBody': (
      'Server ini belum pernah dikenal. Pastikan sidik jari berikut cocok dengan SSH server kamu sebelum melanjutkan.',
      'This server has not been seen before. Make sure the fingerprint below matches your SSH server before continuing.',
    ),
    'login.trust': ('Percayai & simpan', 'Trust & save'),

    // Dashboard
    'splash.tagline': (
      'MANAJEMEN VPS DARI SAKU',
      'VPS MANAGEMENT IN YOUR POCKET',
    ),
    'splash.preparing': (
      'Menyiapkan sesi aman…',
      'Preparing a secure session…',
    ),

    'dash.hello': ('Halo, {name} 👋', 'Hi, {name} 👋'),
    'dash.health': ('Kesehatan server', 'Server health'),
    'dash.healthSub': (
      'Diperbarui otomatis saat kamu membuka halaman',
      'Refreshed automatically when you open this page',
    ),
    'dash.cpu': ('CPU', 'CPU'),
    'dash.memory': ('Memori', 'Memory'),
    'dash.storage': ('Disk', 'Disk'),
    'dash.uptime': ('Uptime', 'Uptime'),
    'dash.used': ('terpakai', 'used'),
    'dash.darkMode': ('Mode gelap', 'Dark mode'),
    'dash.lightMode': ('Mode terang', 'Light mode'),
    'dash.quickActions': ('Aksi cepat', 'Quick actions'),
    'dash.quickSub': (
      'Jalankan perintah langsung di server',
      'Run commands directly on the server',
    ),
    'dash.terminal': ('Terminal', 'Terminal'),
    'dash.restart': ('Restart', 'Restart'),
    'dash.backup': ('Backup database', 'Backup database'),
    'dash.backupSub': (
      'Jalankan script backup-db.sh sekarang',
      'Run the backup-db.sh script now',
    ),
    'dash.services': ('Layanan', 'Services'),
    'dash.servicesSub': ('Status singkat dari systemd', 'Quick systemd status'),
    'dash.allServers': ('Semua VPS', 'All servers'),
    'dash.allServersSub': (
      'Ringkasan semua server tersimpan',
      'Overview of every saved server',
    ),
    'dash.nextBackup': ('Backup berikutnya', 'Next backup'),
    'dash.restartTitle': ('Restart server?', 'Restart server?'),
    'dash.restartBody': (
      'Server akan reboot dan koneksi SSH terputus. Simpan dulu pekerjaan penting kamu.',
      'The server will reboot and the SSH connection will drop. Save your important work first.',
    ),
    'dash.restartConfirm': ('Ya, restart', 'Yes, restart'),
    'dash.backupTitle': ('Jalankan backup DB?', 'Run database backup?'),
    'dash.backupBody': (
      'Menjalankan /root/scripts/backup-db.sh sekarang. Hasilnya tersimpan di folder /root/backups di VPS.',
      'Runs /root/scripts/backup-db.sh now. The result is stored in /root/backups on the VPS.',
    ),
    'dash.backupDone': ('Backup selesai.', 'Backup finished.'),
    'dash.healthLabel': ('Kesehatan server', 'Server health'),
    'dash.normal': (
      'Semua sistem berjalan normal',
      'All systems running normally',
    ),
    'dash.attention': ('{n} layanan berhenti', '{n} services stopped'),
    'dash.serviceDown': ('{name} tidak aktif', '{name} is not running'),
    'dash.probe': ('Latensi', 'Latency'),
    'dash.backupShort': ('Backup', 'Backup'),
    'dash.tools': ('Alat', 'Tools'),
    'dash.all': ('Semua', 'All'),
    'dash.activeCount': ('{a} dari {b} aktif', '{a} of {b} active'),
    'dash.noServices': (
      'Belum ada layanan. Tambahkan di menu Layanan.',
      'No services yet. Add them from the Services tab.',
    ),
    'dash.on': ('AKTIF', 'ACTIVE'),
    'dash.off': ('BERHENTI', 'STOPPED'),
    'common.connectedLabel': ('Terhubung', 'Connected'),
    'common.disconnectedLabel': ('Terputus', 'Disconnected'),
    'svc.restartTitle': ('Restart {name}?', 'Restart {name}?'),
    'svc.restartBody': (
      'Menjalankan systemctl restart {unit} di server.',
      'Runs systemctl restart {unit} on the server.',
    ),
    'svc.restartDone': ('Layanan direstart.', 'Service restarted.'),
    'svc.restartFailed': ('Restart gagal', 'Restart failed'),
    'svc.add': ('Tambah layanan', 'Add service'),
    'svc.subtitle': (
      'Kontrol service systemd di server kamu. Tambah atau hapus layanan dari daftar ini.',
      'Control systemd services on your server. Add or remove services from this list.',
    ),
    'svc.empty': (
      'Belum ada layanan. Tekan + untuk menambah.',
      'No services yet. Tap + to add one.',
    ),
    'svc.name': ('Nama layanan', 'Service name'),
    'svc.unit': ('Unit systemd', 'systemd unit'),
    'svc.unitHint': ('contoh: nginx.service', 'e.g. nginx.service'),
    'svc.description': ('Deskripsi (opsional)', 'Description (optional)'),
    'svc.icon': ('Ikon', 'Icon'),
    'svc.icon.server': ('Server', 'Server'),
    'svc.icon.globe': ('Web', 'Web'),
    'svc.icon.database': ('Database', 'Database'),
    'svc.icon.terminal': ('Terminal', 'Terminal'),
    'svc.icon.bot': ('Bot', 'Bot'),
    'svc.required': (
      'Nama dan unit wajib diisi.',
      'Name and unit are required.',
    ),
    'svc.exists': (
      'Layanan dengan unit {unit} sudah ada.',
      'A service with unit {unit} already exists.',
    ),
    'svc.added': ('{name} ditambahkan.', '{name} added.'),
    'svc.deleteTitle': ('Hapus {name}?', 'Delete {name}?'),
    'svc.deleteBody': (
      'Hapus {name} ({unit}) dari daftar layanan? Layanan di server tetap berjalan.',
      'Remove {name} ({unit}) from the service list? The service on the server keeps running.',
    ),
    'svc.deleted': (
      '{name} dihapus dari daftar.',
      '{name} removed from the list.',
    ),

    // Setelan
    'settings.title': ('Pengaturan', 'Settings'),
    'pin.title': ('ServerSaku terkunci', 'ServerSaku is locked'),
    'pin.subtitle': (
      'Masukkan PIN untuk membuka aplikasi',
      'Enter your PIN to open the app',
    ),
    'pin.enter': ('PIN', 'PIN'),
    'pin.unlock': ('Buka', 'Unlock'),
    'pin.checking': ('Memeriksa…', 'Checking…'),
    'pin.hint': ('PIN minimal 4 angka', 'PIN must be at least 4 digits'),
    'pin.wrong': ('PIN salah', 'Wrong PIN'),
    'pin.lockedOut': (
      'Terlalu banyak percobaan. Coba lagi {seconds} detik.',
      'Too many attempts. Try again in {seconds}s.',
    ),
    'settings.pinLock': ('Kunci aplikasi (PIN)', 'App lock (PIN)'),
    'settings.pinLockSub': (
      'Minta PIN saat aplikasi dibuka',
      'Require a PIN when the app opens',
    ),
    'pin.setTitle': ('Buat PIN baru', 'Create a new PIN'),
    'pin.confirm': ('Ulangi PIN', 'Confirm PIN'),
    'pin.mismatch': ('PIN tidak sama', 'PINs do not match'),
    'pin.disableTitle': ('Nonaktifkan PIN', 'Disable PIN'),
    'pin.current': ('PIN saat ini', 'Current PIN'),
    'pin.saved': ('PIN tersimpan', 'PIN saved'),
    'pin.disabled': ('PIN dinonaktifkan', 'PIN disabled'),
    'panel.control': ('Control Panel', 'Control Panel'),
    'panel.permissions': ('Permission / Role', 'Permission / Role'),
    'panel.roleRoot': ('Root', 'Root'),
    'panel.roleRootOn': ('Aktif: user root', 'Active: root user'),
    'panel.roleRootOff': ('Bukan root', 'Not root'),
    'panel.roleSudo': ('Sudo', 'Sudo'),
    'panel.roleSudoOn': ('Bisa sudo', 'Can sudo'),
    'panel.roleSudoOff': ('Tidak bisa sudo', 'Cannot sudo'),
    'panel.pinLockout': ('Rate limit PIN', 'PIN rate limit'),
    'panel.pinLockoutSub': (
      'Lockout setelah {n} PIN salah',
      'Lockout after {n} wrong PINs',
    ),
    'panel.importLockout': ('Rate limit impor', 'Import rate limit'),
    'panel.importLockoutSub': (
      'Lockout setelah {n} passphrase salah',
      'Lockout after {n} wrong passphrases',
    ),
    'panel.audit': ('Audit log', 'Audit log'),
    'panel.auditSub': (
      'Riwayat aksi berisiko lokal',
      'Local risky-action history',
    ),
    'update.title': ('Update tersedia', 'Update available'),
    'update.check': ('Cek update', 'Check for updates'),
    'update.checkSub': (
      'Cek rilis terbaru di GitHub',
      'Check the latest release on GitHub',
    ),
    'update.none': ('Sudah versi terbaru', 'You are up to date'),
    'update.open': ('Buka rilis', 'Open release'),
    'update.later': ('Nanti', 'Later'),
    'update.failed': ('Gagal memeriksa update', 'Could not check for updates'),
    'update.body': (
      'Versi baru ServerSaku sudah tersedia di GitHub Releases. Buka halaman rilis untuk mengunduh APK terbaru.',
      'A new ServerSaku version is available on GitHub Releases. Open the release page to download the latest APK.',
    ),
    // Firewall
    'firewall.title': ('Firewall', 'Firewall'),
    'opencode.install': ('Install OpenCode', 'Install OpenCode'),
    'opencode.installing': (
      'Memasang & menghubungkan…',
      'Installing & connecting…',
    ),
    'opencode.installSub': (
      'Pasang otomatis di VPS & hubungkan chatbot',
      'Auto-install on VPS and connect the chatbot',
    ),
    'firewall.subtitle': (
      'Kelola aturan firewall server',
      'Manage server firewall rules',
    ),
    'firewall.backendUfw': ('UFW', 'UFW'),
    'firewall.backendFirewalld': ('Firewalld', 'Firewalld'),
    'firewall.backendMissing': ('Tidak terpasang', 'Not installed'),
    'firewall.installed': ('Terpasang', 'Installed'),
    'firewall.missing': ('Tidak terpasang', 'Not installed'),
    'firewall.active': ('Aktif', 'Active'),
    'firewall.inactive': ('Tidak aktif', 'Inactive'),
    'firewall.disabled': ('Dinonaktifkan', 'Disabled'),
    'firewall.rules': ('Daftar aturan', 'Rules list'),
    'firewall.empty': ('Belum ada aturan firewall.', 'No firewall rules yet.'),
    'firewall.allow': ('Izinkan port', 'Allow port'),
    'firewall.deny': ('Tolak port', 'Deny port'),
    'firewall.add': ('Tambah aturan', 'Add rule'),
    'firewall.addSub': (
      'Atur aksi untuk port tertentu.',
      'Set action for a specific port.',
    ),
    'firewall.enable': ('Aktifkan firewall', 'Enable firewall'),
    'firewall.disable': ('Nonaktifkan firewall', 'Disable firewall'),
    'firewall.disableShort': ('Nonaktifkan', 'Disable'),
    'firewall.disableConfirm': (
      'Nonaktifkan firewall? Port terbuka akan bisa diakses langsung.',
      'Disable firewall? Open ports will be reachable directly.',
    ),
    'firewall.sshGuardTitle': ('Pengaman SSH', 'SSH guard'),
    'firewall.sshGuardBody': (
      'Menolak port 22 bisa membuat kamu keluar dari akses SSH. Lanjutkan?',
      'Denying port 22 can cut your SSH access. Continue?',
    ),
    'firewall.presets': ('Preset aman', 'Safe presets'),
    'firewall.presetsSub': (
      'Selalu sertakan izin SSH.',
      'Always includes SSH allow.',
    ),
    'firewall.presetApplyTitle': ('Terapkan preset?', 'Apply preset?'),
    'firewall.presetSshOnly': ('SSH saja', 'SSH only'),
    'firewall.presetWeb': ('Web server', 'Web server'),
    'firewall.presetWebSmtp': ('Web + SMTP', 'Web + SMTP'),
    'firewall.filter': ('Cari aturan…', 'Filter rules…'),
    'firewall.rulesCount': (
      '{n} aturan • {shown} ditampilkan',
      '{n} rules • {shown} shown',
    ),
    'firewall.enableShort': ('Aktifkan', 'Enable'),
    'firewall.reset': ('Reset firewall', 'Reset firewall'),
    'firewall.resetConfirm': (
      'Reset semua aturan UFW? Semua allow/deny akan dihapus.',
      'Reset all UFW rules? All allow/deny rules will be removed.',
    ),
    'firewall.invalid': (
      'Port tidak valid. Gunakan angka 1–65535.',
      'Invalid port. Use a number between 1 and 65535.',
    ),
    'firewall.applyFailed': (
      'Gagal menerapkan aturan: {error}',
      'Failed to apply rule: {error}',
    ),
    'firewall.done': ('Selesai.', 'Done.'),
    'firewall.checking': ('Memeriksa firewall…', 'Checking firewall…'),
    'firewall.required': (
      'Port 22 wajib dibuka untuk akses SSH.',
      'Port 22 must stay open for SSH access.',
    ),
    'settings.widgetServer': ('Server untuk widget', 'Widget server'),
    'settings.widgetServerSub': (
      'Pilih profil yang ditampilkan di widget',
      'Choose which profile the widget shows',
    ),
    'settings.activeServer': ('Server aktif', 'Active server'),
    'settings.dark': ('Mode gelap', 'Dark mode'),
    'settings.theme': ('Tema warna', 'Color theme'),
    'settings.themeSub': (
      'Pilih palet warna aplikasi',
      'Choose the app color palette',
    ),
    'theme.pickTitle': ('Pilih tema', 'Choose a theme'),
    'theme.pickHint': (
      'Tema berlaku untuk mode terang dan gelap. Warna dinamis Material You tetap dipakai jika aktif.',
      'Theme applies to light and dark mode. Material You dynamic color still applies when enabled.',
    ),
    'theme.saku': ('Saku · oranye hangat', 'Saku · warm orange'),
    'theme.ios': ('iOS · biru sistem', 'iOS · system blue'),
    'theme.oneui': ('One UI · biru Samsung', 'One UI · Samsung blue'),
    'theme.hyperos': ('HyperOS · oranye dinamis', 'HyperOS · vivid orange'),
    'theme.style.glass': (
      'Kaca hangat khas ServerSaku',
      'ServerSaku warm glass',
    ),
    'theme.style.ios': (
      'Sudut halus, latar netral, aksen biru sistem',
      'Soft corners, neutral surfaces, system blue accent',
    ),
    'theme.style.oneui': (
      'Radius besar, kartu lapang, biru khas Samsung',
      'Large radius, spacious cards, Samsung blue',
    ),
    'theme.style.hyperos': (
      'Kontras lembut dengan aksen oranye dinamis',
      'Soft contrast with vivid orange accent',
    ),
    'theme.ocean': ('Samudra · biru', 'Ocean · blue'),
    'theme.forest': ('Hutan · hijau', 'Forest · green'),
    'theme.sunset': ('Senja · koral', 'Sunset · coral'),
    'theme.lavender': ('Lavender · ungu', 'Lavender · purple'),
    'theme.midnight': ('Tengah malam · biru gelap', 'Midnight · deep blue'),
    'theme.kali': ('Kali Linux · biru baja', 'Kali Linux · steel blue'),
    'theme.aapanel': ('AA Panel · hijau', 'AA Panel · green'),
    'theme.naruto': ('Naruto · oranye & navy', 'Naruto · orange & navy'),
    'theme.onepiece': ('One Piece · merah & emas', 'One Piece · red & gold'),
    'theme.blackclover': (
      'Black Clover · hijau zamrud',
      'Black Clover · emerald',
    ),
    'theme.waifu': ('Waifu · pink pastel', 'Waifu · pastel pink'),
    'settings.dynamicColor': (
      'Warna dinamis (Material You)',
      'Dynamic color (Material You)',
    ),
    'settings.dynamicColorSub': (
      'Ikuti warna wallpaper Android 12+',
      'Follow the Android 12+ wallpaper colors',
    ),
    'settings.language': ('Bahasa', 'Language'),
    'settings.notifications': ('Riwayat notifikasi', 'Notification history'),
    'settings.about': ('Tentang & Donasi', 'About & Donation'),
    'settings.disconnect': (
      'Putuskan & ganti server',
      'Disconnect & switch server',
    ),
    'settings.update': ('Update sistem', 'System update'),
    'settings.updateSub': (
      'apt-get update && upgrade',
      'apt-get update && upgrade',
    ),
    'settings.password': ('Ganti password SSH', 'Change SSH password'),
    'settings.passwordSub': (
      'Simpan password baru di perangkat',
      'Save the new password on this device',
    ),
    'settings.rediscover': ('Deteksi ulang server', 'Rediscover server'),
    'settings.rediscoverSub': (
      'Scan layanan & web app dari awal',
      'Rescan services & web apps from scratch',
    ),
    'settings.sshKey': ('SSH Key (Ed25519)', 'SSH Key (Ed25519)'),
    'settings.sshKeyOn': ('Tersimpan di perangkat', 'Stored on this device'),
    'settings.sshKeyOff': ('Belum dibuat', 'Not created yet'),
    'settings.installKey': ('Pasang ke VPS ini', 'Install on this VPS'),
    'settings.installKeySub': (
      'Tambah ke ~/.ssh/authorized_keys',
      'Append to ~/.ssh/authorized_keys',
    ),
    'settings.copyKey': ('Salin public key', 'Copy public key'),
    'settings.export': ('Ekspor konfigurasi', 'Export configuration'),
    'settings.exportSub': (
      'File terenkripsi dengan password pilihanmu',
      'Encrypted file protected by your passphrase',
    ),
    'settings.import': ('Impor konfigurasi', 'Import configuration'),
    'settings.importSub': (
      'Pulihkan profil, layanan, dan web app',
      'Restore profiles, services and web apps',
    ),
    'settings.group': ('Grup', 'Group'),
    'settings.footer': (
      'ServerSaku {version} — kredensial SSH disimpan di Android Keystore. Pastikan hanya kamu yang memegang perangkat ini.',
      'ServerSaku {version} — SSH credentials are stored in the Android Keystore. Keep this device to yourself.',
    ),
    'settings.searchHint': ('Cari setelan…', 'Search settings…'),
    'settings.noResults': (
      'Tidak ada setelan yang cocok.',
      'No matching settings.',
    ),
    'settings.group.server': ('Server', 'Server'),
    'settings.group.appearance': ('Tampilan', 'Appearance'),
    'settings.group.security': ('Keamanan', 'Security'),
    'settings.group.data': ('Data & notifikasi', 'Data & notifications'),
    'settings.group.content': ('Layanan & web app', 'Services & web apps'),
    'settings.group.maintenance': ('Pemeliharaan', 'Maintenance'),
    'settings.group.about': ('Tentang', 'About'),
    'settings.serverSettings': ('Setelan server ini', 'This server settings'),
    'settings.serverSettingsSub': (
      'Nama, grup, warna, dan model AI default',
      'Name, group, color, and default AI model',
    ),
    'settings.widget': ('Widget layar utama', 'Home screen widget'),
    'settings.widgetSub': (
      'Pratinjau dan interval pembaruan',
      'Preview and refresh interval',
    ),
    'settings.notificationsSub': (
      'Kanal alert dan jam tenang',
      'Alert channels and quiet hours',
    ),
    'settings.pinSub': (
      'Ganti atau nonaktifkan PIN',
      'Change or disable the PIN',
    ),
    'widgetSettings.variants': ('Widget yang tersedia', 'Available widgets'),
    'widgetSettings.variantsSub': (
      'Status • Aksi Cepat • Teman Kucing. Tambah dari widget launcher, lalu pilih ServerSaku.',
      'Status • Quick Actions • Cat Companion. Add from the launcher widget picker, then choose ServerSaku.',
    ),
    'settings.serverNote': ('Catatan konteks AI', 'AI context note'),
    'settings.serverNoteSub': (
      'Dijadikan konteks saat chat AI',
      'Used as context in AI chat',
    ),
    'settings.outputFolder': ('Folder file hasil AI', 'AI output folder'),
    'settings.backupSchedule': ('Jadwal backup', 'Backup schedule'),
    'settings.backupScheduleSub': (
      'Waktu backup harian di widget',
      'Daily backup time shown in the widget',
    ),
    'settings.diagnostics': ('Diagnostik', 'Diagnostics'),
    'settings.diagnosticsSub': (
      'Latensi, OpenCode, penyimpanan, log terredaksi',
      'Latency, OpenCode, storage, redacted log',
    ),
    'settings.footerVersion': ('ServerSaku {version}', 'ServerSaku {version}'),

    // Setelan notifikasi
    'notifSettings.title': ('Notifikasi', 'Notifications'),
    'notifSettings.service': ('Layanan berhenti', 'Service stopped'),
    'notifSettings.serviceSub': (
      'Kirim alert saat layanan aktif berhenti',
      'Alert when an active service stops',
    ),
    'notifSettings.cpu': ('CPU tinggi (≥85%)', 'High CPU (≥85%)'),
    'notifSettings.disk': (
      'Disk hampir penuh (≥85%)',
      'Disk almost full (≥85%)',
    ),
    'notifSettings.memory': (
      'Memori hampir penuh (≥90%)',
      'Memory almost full (≥90%)',
    ),
    'notifSettings.quiet': ('Jam tenang', 'Quiet hours'),
    'notifSettings.quietSub': (
      'Tidak ada notifikasi pada rentang ini',
      'No notifications during this range',
    ),
    'notifSettings.from': ('Mulai', 'From'),
    'notifSettings.to': ('Sampai', 'To'),
    'notifSettings.history': (
      'Buka riwayat notifikasi',
      'Open notification history',
    ),

    // Setelan widget
    'widgetSettings.title': ('Widget layar utama', 'Home screen widget'),
    'widgetSettings.preview': ('Pratinjau', 'Preview'),
    'widgetSettings.server': ('Server yang ditampilkan', 'Server shown'),
    'widgetSettings.interval': ('Interval pembaruan', 'Refresh interval'),
    'widgetSettings.intervalSub': (
      'Seberapa sering widget menyegarkan data saat aplikasi aktif',
      'How often the widget refreshes while the app is active',
    ),
    'widgetSettings.hint': (
      'Widget tetap memakai data terakhir saat aplikasi tertutup. Launcher dapat menunda pembaruan untuk menghemat baterai.',
      'The widget keeps the last data while the app is closed. Launchers may delay updates to save battery.',
    ),
    'widgetSettings.cpu': ('CPU', 'CPU'),
    'widgetSettings.mem': ('Memori', 'Memory'),
    'widgetSettings.disk': ('Disk', 'Disk'),
    'widgetSettings.uptime': ('Uptime', 'Uptime'),
    'widgetSettings.updatedNow': ('Diperbarui sekarang', 'Updated now'),
    'widgetSettings.backupAt': ('Backup {time}', 'Backup {time}'),

    // Setelan PIN
    'pinSettings.title': ('Kunci aplikasi', 'App lock'),
    'pinSettings.on': ('PIN aktif', 'PIN is active'),
    'pinSettings.off': ('PIN nonaktif', 'PIN is off'),
    'pinSettings.set': ('Buat PIN', 'Create PIN'),
    'pinSettings.change': ('Ganti PIN', 'Change PIN'),
    'pinSettings.disable': ('Nonaktifkan PIN', 'Disable PIN'),
    'pinSettings.recovery': (
      'PIN tidak bisa dipulihkan. Kalau kamu lupa PIN, hapus data aplikasi dari Setelan Android; konfigurasi server akan hilang.',
      'The PIN cannot be recovered. If you forget it, clear the app data from Android Settings; server configuration will be lost.',
    ),
    'pinSettings.saved': ('PIN berhasil disimpan.', 'PIN saved.'),
    'pinSettings.wrongCurrent': (
      'PIN saat ini salah.',
      'Current PIN is wrong.',
    ),

    // Setelan server
    'serverSettings.title': ('Setelan server', 'Server settings'),
    'serverSettings.name': ('Nama server', 'Server name'),
    'serverSettings.group': ('Grup', 'Group'),
    'serverSettings.color': ('Warna label', 'Label color'),
    'serverSettings.model': ('Model AI default', 'Default AI model'),
    'serverSettings.modelHint': (
      'provider/model — kosongkan untuk otomatis',
      'provider/model — leave empty for automatic',
    ),
    'serverSettings.hostKey': ('Host key SSH', 'SSH host key'),
    'serverSettings.hostKeySub': (
      'Sidik jari yang dipin untuk server ini',
      'Fingerprint pinned for this server',
    ),
    'serverSettings.forget': ('Lupakan server', 'Forget server'),
    'serverSettings.forgetSub': (
      'Hapus profil dan host key dari perangkat',
      'Remove the profile and host key from this device',
    ),
    'serverSettings.forgetTitle': (
      'Lupakan server ini?',
      'Forget this server?',
    ),
    'serverSettings.forgetBody': (
      'Profil, kredensial, dan host key akan dihapus dari perangkat. Data di VPS tidak berubah.',
      'The profile, credentials, and host key will be removed from this device. Data on the VPS is untouched.',
    ),
    'serverSettings.saved': (
      'Setelan server disimpan.',
      'Server settings saved.',
    ),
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
    'diag.exportDone': (
      'Log diagnostik diekspor.',
      'Diagnostics log exported.',
    ),
    'diag.never': ('Belum pernah', 'Never'),
    'diag.running_': ('Berjalan', 'Running'),
    'diag.stopped': ('Tidak berjalan', 'Not running'),

    // Terminal
    'term.title': ('Terminal SSH', 'SSH Terminal'),
    'term.ctrlC': ('Kirim Ctrl+C', 'Send Ctrl+C'),
    'term.disconnect': ('Putuskan shell', 'Close shell'),
    'term.hint': (
      'Ketik perintah (alternatif keyboard)…',
      'Type a command (keyboard fallback)…',
    ),

    // File
    'file.title': ('File Server', 'Server Files'),
    'file.eyebrow': ('sftp', 'sftp'),
    'file.subtitle': (
      'Jelajahi, unggah, dan kelola berkas VPS.',
      'Browse, upload and manage files on the VPS.',
    ),
    'file.upload': ('Unggah dari HP', 'Upload from phone'),
    'file.multiUpload': ('Unggah beberapa file', 'Upload multiple files'),
    'file.grid': ('Tampilan grid', 'Grid view'),
    'file.list': ('Tampilan list', 'List view'),
    'file.searchHint': (
      'Cari nama file di folder ini…',
      'Search file names in this folder…',
    ),
    'file.searchRemote': ('Cari di seluruh VPS', 'Search the whole VPS'),
    'file.renameTitle': ('Ganti nama', 'Rename'),
    'file.chmodTitle': ('Ubah izin (chmod)', 'Change permissions (chmod)'),
    'file.newName': ('Nama baru', 'New name'),
    'file.mode': ('Mode (mis. 644 atau 755)', 'Mode (e.g. 644 or 755)'),
    'file.deleteTitle': ('Hapus {type}?', 'Delete {type}?'),
    'file.deleteBody': (
      '{path} akan dipindah ke folder sampah.',
      '{path} will be moved to the trash folder.',
    ),
    'file.uploading': ('Mengunggah…', 'Uploading…'),
    'file.uploaded': ('File berhasil diunggah.', 'File uploaded.'),
    'file.renamed': ('Nama berhasil diubah.', 'Renamed.'),
    'file.chmodDone': (
      'Izin diubah ke {mode}.',
      'Permissions changed to {mode}.',
    ),
    'file.previewTooBig': (
      'File terlalu besar untuk pratinjau. Unduh saja.',
      'File is too large to preview. Download it instead.',
    ),
    'file.previewUnsupported': (
      'Pratinjau tidak tersedia untuk tipe file ini.',
      'Preview is not available for this file type.',
    ),
    'file.properties': ('Rincian file', 'File properties'),
    'file.propertiesTitle': ('Properti', 'Properties'),
    'file.kind.unknown': ('Lainnya', 'Other'),
    'file.kind.regularFile': ('File', 'File'),
    'file.kind.directory': ('Folder', 'Folder'),
    'file.kind.symbolicLink': ('Tautan', 'Symbolic link'),
    'file.kind.blockDevice': ('Perangkat blok', 'Block device'),
    'file.kind.characterDevice': ('Perangkat karakter', 'Character device'),
    'file.kind.pipe': ('Pipe', 'Pipe'),
    'file.kind.socket': ('Socket', 'Socket'),
    'file.kind.whiteout': ('Whiteout', 'Whiteout'),
    'file.path': ('Lokasi', 'Location'),
    'file.type': ('Jenis', 'Type'),
    'file.size': ('Ukuran', 'Size'),
    'file.owner': ('Pemilik (UID)', 'Owner (UID)'),
    'file.group': ('Grup (GID)', 'Group (GID)'),
    'file.permissions': ('Izin', 'Permissions'),
    'file.modified': ('Diubah', 'Modified'),
    'file.accessed': ('Diakses', 'Accessed'),
    'file.copyPath': ('Salin path', 'Copy path'),
    'file.deletePermanent': ('Hapus permanen', 'Delete permanently'),
    'file.deletePermanentTitle': ('Hapus permanen?', 'Delete permanently?'),
    'file.deletePermanentBody': (
      '{path} akan dihapus dari VPS dan tidak bisa dikembalikan.',
      '{path} will be deleted from the VPS and cannot be restored.',
    ),
    'file.deletedPermanent': ('Dihapus permanen.', 'Deleted permanently.'),
    'file.deleteSelectedBody': (
      '{permanent} akan dihapus permanen, {trashed} akan dipindah ke sampah.',
      '{permanent} will be deleted permanently, {trashed} will be moved to trash.',
    ),
    'file.emptyTrash': ('Kosongkan sampah', 'Empty trash'),
    'file.emptyTrashTitle': ('Kosongkan sampah?', 'Empty trash?'),
    'file.emptyTrashBody': (
      'Semua file di dalam sampah akan dihapus permanen dari VPS.',
      'All files in the trash will be permanently deleted from the VPS.',
    ),
    'file.emptyTrashDone': ('Sampah dikosongkan.', 'Trash emptied.'),
    'file.trashHint': (
      'File di folder ini dihapus permanen saat kamu menekan Hapus.',
      'Files in this folder are deleted permanently when you tap Delete.',
    ),
    'file.errNoSuch': (
      'Folder tidak ditemukan: {path}. Coba buka folder lain atau tekan panah atas.',
      'Folder not found: {path}. Try another folder or tap the up arrow.',
    ),
    'file.errPermission': (
      'Tidak punya izin membuka {path}. Coba folder home atau /tmp.',
      'No permission to open {path}. Try your home folder or /tmp.',
    ),
    'file.errChannel': (
      'Server menolak sesi SSH baru. Tutup terminal atau log live lain lalu coba lagi.',
      'The server refused a new SSH session. Close other terminal or live-log screens and try again.',
    ),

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
      'Hi! Active model: {model}. Ask a question or attach a file from your phone.',
    ),
    'ai.noModels': (
      'Terhubung, tapi tidak ada model tersedia.',
      'Connected, but no model is available.',
    ),
    'ai.connecting': (
      'Menghubungkan ke OpenCode di VPS…',
      'Connecting to OpenCode on the VPS…',
    ),
    'ai.connectFailed': (
      'Gagal terhubung ke OpenCode: {error}',
      'Failed to connect to OpenCode: {error}',
    ),
    'ai.stopping': ('Menghentikan…', 'Stopping…'),
    'ai.phase.thinking': ('Berpikir', 'Thinking'),
    'ai.phase.uploading': ('Mengunggah', 'Uploading'),
    'ai.phase.reading': ('Membaca', 'Reading'),
    'ai.phase.writing': ('Menulis', 'Writing'),
    'ai.phase.building': ('Membangun', 'Building'),
    'ai.phase.running': ('Menjalankan', 'Running'),
    'ai.phaseAction': ('Lihat log proses', 'View process log'),
    'ai.phaseLog': ('Log proses', 'Process log'),
    'ai.phaseLogHint': (
      'Ketuk ikon fase untuk melihat detail proses yang sedang dikerjakan.',
      'Tap a phase icon to see the details of what is running.',
    ),
    'ai.phaseLogEmpty': (
      'Belum ada aktivitas yang tercatat.',
      'No activity recorded yet.',
    ),
    'ai.phaseLogLive': ('berjalan • {seconds}s', 'running • {seconds}s'),
    'ai.phaseLogDone': ('selesai', 'finished'),
    'ai.outputs': ('File hasil', 'Output files'),
    'ai.analyzingFile': (
      '📎 Membaca dan mengekstrak isi file…',
      '📎 Reading and extracting file contents…',
    ),
    'ai.preview': ('Pratinjau', 'Preview'),
    'ai.outputFolder': ('Download/Server Saku', 'Download/Server Saku'),
    'ai.outputDownload': ('Unduh', 'Download'),
    'ai.outputDownloads': ('Unduh semua', 'Download all'),
    'ai.outputSaved': ('Tersimpan', 'Saved'),
    'ai.outputSave': ('Simpan ke perangkat', 'Save to device'),
    'ai.outputOpen': ('Buka', 'Open'),
    'ai.outputSavedTo': ('Tersimpan di {path}', 'Saved to {path}'),
    'ai.outputFolderReady': (
      'Folder Server Saku siap di Download.',
      'Server Saku folder is ready in Downloads.',
    ),
    'ai.outputSaveFailed': (
      'Gagal menyimpan file ke perangkat.',
      'Could not save the file to the device.',
    ),
    'ai.outputKind.image': ('Gambar', 'Image'),
    'ai.outputKind.video': ('Video', 'Video'),
    'ai.outputKind.pdf': ('Dokumen PDF', 'PDF document'),
    'ai.outputKind.text': ('Teks / kode', 'Text / code'),
    'ai.outputKind.doc': ('Dokumen', 'Document'),
    'ai.outputNoPreview': (
      'Pratinjau tidak tersedia untuk tipe ini. Ketuk Buka untuk membuka dengan aplikasi lain.',
      'No inline preview for this type. Tap Open to use another app.',
    ),
    'ai.emptyHistory': (
      'Belum ada percakapan tersimpan.',
      'No saved conversations yet.',
    ),
    'ai.deleteSession': ('Hapus percakapan', 'Delete conversation'),
    'ai.code': ('kode', 'code'),
    'ai.export': ('Ekspor chat', 'Export chat'),
    'ai.exportDone': (
      'Chat diekspor sebagai Markdown.',
      'Chat exported as Markdown.',
    ),
    'ai.searchHistory': (
      'Cari judul atau isi pesan…',
      'Search titles or messages…',
    ),
    'ai.noResults': (
      'Tidak ada percakapan yang cocok.',
      'No matching conversations.',
    ),
    'ai.messages': ('pesan', 'messages'),
    'ai.tokens': ('token', 'tokens'),
    'ai.preset': ('Preset', 'Preset'),
    'ai.presetTitle': ('Pilih gaya jawaban', 'Choose a reply style'),
    'ai.preset.default': ('Default', 'Default'),
    'ai.preset.sysadmin': ('Sysadmin', 'Sysadmin'),
    'ai.preset.short': ('Jawab singkat', 'Short answers'),
    'ai.preset.steps': ('Step-by-step', 'Step-by-step'),
    'ai.presetHint.default': ('Gaya bebas dari model', 'Let the model decide'),
    'ai.presetHint.sysadmin': (
      'Fokus Linux, perintah aman, dan verifikasi',
      'Linux focused, safe commands, and verification',
    ),
    'ai.presetHint.short': (
      'Maksimal 3 kalimat, tanpa basa-basi',
      'At most 3 sentences, no small talk',
    ),
    'ai.presetHint.steps': (
      'Langkah bernomor yang bisa langsung dijalankan',
      'Numbered, runnable steps',
    ),
    'ai.presetPrompt.sysadmin': (
      'Kamu adalah sysadmin Linux berpengalaman. Berikan perintah yang aman, sebutkan risikonya, dan jelaskan cara memverifikasi hasilnya.',
      'You are an experienced Linux sysadmin. Give safe commands, mention risks, and explain how to verify the result.',
    ),
    'ai.presetPrompt.short': (
      'Jawab sesingkat mungkin, maksimal 3 kalimat, tanpa basa-basi.',
      'Answer as briefly as possible, at most 3 sentences, no small talk.',
    ),
    'ai.presetPrompt.steps': (
      'Jawab sebagai langkah bernomor yang ringkas dan bisa langsung dijalankan.',
      'Answer as short, numbered steps that can be run directly.',
    ),
    // AI Agent mode + effort + catatan server
    'ai.copilot': ('Agent', 'Agent'),
    'ai.copilotOn': ('Agent aktif', 'Agent on'),
    'ai.copilotOff': ('Agent nonaktif', 'Agent off'),
    'ai.copilotTitle': ('Mode Agent', 'Agent mode'),
    'ai.agentProposal': (
      'Usulan perintah · butuh persetujuan',
      'Proposed command · needs approval',
    ),
    'ai.copilotHint': (
      'Mode Agent aktif: AI memakai metrik/log live dan mengusulkan perintah SSH. Perintah baru dijalankan setelah kamu menekan Jalankan.',
      'Agent mode on: the AI uses live metrics/logs and proposes SSH commands. Commands only run after you tap Run.',
    ),
    'ai.copilotPrompt': (
      'Kamu berada dalam Mode Agent dengan persetujuan manusia. Kamu boleh '
          'membaca konteks server live yang disisipkan (metrik CPU/RAM/disk, '
          'uptime, status layanan, masa berlaku SSL, log terakhir, audit) dan '
          'memakainya untuk diagnosis. Jangan mengarang data yang tidak ada. '
          'Kamu TIDAK menjalankan perintah sendiri; usulkan perintah SSH lewat '
          'blok kode serversaku-command berisi JSON satu baris: '
          '{"command":"...","risk":"low|medium|high","note":"penjelasan singkat"}. '
          'Pengguna yang menekan tombol Jalankan untuk mengeksekusi. Untuk '
          'beberapa langkah, pakai blok serversaku-plan. Jangan pernah '
          'mengusulkan perintah destruktif tanpa peringatan; utamakan perintah '
          'read-only, jelaskan risiko, dan sebutkan cara verifikasi.',
      'You are in Agent mode with human approval. You may use the injected live '
          'server context (CPU/RAM/disk metrics, uptime, service statuses, SSL '
          'expiry, recent logs, audit) for diagnosis. Never invent missing data. '
          'You do NOT execute commands yourself; propose SSH commands via a '
          'serversaku-command fenced block containing one JSON line: '
          '{"command":"...","risk":"low|medium|high","note":"short explanation"}. '
          'The user taps Run to execute. For multi-step work use a '
          'serversaku-plan block. Never suggest destructive commands without a '
          'warning; prefer read-only commands, explain risk, and state how to verify.',
    ),
    'ai.commandRun': ('Jalankan', 'Run'),
    'ai.commandConfirm': ('Jalankan perintah ini?', 'Run this command?'),
    'ai.commandConfirmBody': (
      'Perintah akan dijalankan di VPS sebagai root. Pastikan kamu memahami '
          'risikonya sebelum melanjutkan.\n\n{command}',
      'This command will run on the VPS as root. Make sure you understand the '
          'risk before continuing.\n\n{command}',
    ),
    'ai.commandConfirmSafe': (
      'Jalankan perintah read-only ini di VPS?\n\n{command}',
      'Run this read-only command on the VPS?\n\n{command}',
    ),
    'ai.commandRisk.low': ('Aman', 'Safe'),
    'ai.commandRisk.medium': ('Hati-hati', 'Caution'),
    'ai.commandRisk.high': ('Berisiko', 'Risky'),
    'ai.commandRunning': ('Menjalankan perintah…', 'Running command…'),
    'ai.commandDone': ('Perintah selesai.', 'Command finished.'),
    'ai.commandFailed': (
      'Gagal menjalankan: {error}',
      'Could not run: {error}',
    ),
    'ai.commandBlocked': (
      'Perintah ini terlalu berisiko dan diblokir.',
      'This command is too risky and was blocked.',
    ),
    'ai.commandCopy': ('Salin perintah', 'Copy command'),
    'ai.commandBlockedPattern': (
      'Diblokir guardrail: {pattern}',
      'Blocked by guardrail: {pattern}',
    ),
    'ai.commandPinTitle': ('PIN diperlukan', 'PIN required'),
    'ai.commandPinBody': (
      'Perintah berisiko tinggi. Masukkan PIN untuk melanjutkan.',
      'High-risk command. Enter your PIN to continue.',
    ),
    'ai.verifyPassed': (
      'Verifikasi otomatis: berhasil ✓',
      'Automatic verification: passed ✓',
    ),
    'ai.verifyFailed': (
      'Verifikasi otomatis: perlu dicek ⚠',
      'Automatic verification: needs a look ⚠',
    ),
    'ai.redacted': (
      '{count} rahasia disamarkan sebelum dikirim ke AI.',
      '{count} secrets redacted before sending to AI.',
    ),
    'ai.compacted': (
      'Sesi diringkas agar konteks tetap ringan.',
      'Session compacted to keep context light.',
    ),
    'ai.context': ('Konteks', 'Context'),
    'ai.contextOn': ('Konteks aktif', 'Context on'),
    'ai.contextOnHint': (
      'Konteks server disisipkan otomatis ke prompt.',
      'Server context is injected automatically into prompts.',
    ),
    'ai.contextOffHint': (
      'Konteks server tidak disisipkan.',
      'Server context is not injected.',
    ),
    'ai.guard': ('Guardrail', 'Guardrails'),
    'ai.guardTitle': ('Pola guardrail lokal', 'Local guardrail patterns'),
    'ai.guardHint': (
      'Satu pola per baris. Perintah yang mengandung pola ini selalu diblokir '
          'sebelum konfirmasi, dan setiap blokir dicatat di audit.',
      'One pattern per line. Commands containing these patterns are always '
          'blocked before confirmation, and every block is written to the audit log.',
    ),
    'ai.cross': ('Semua VPS', 'All VPS'),
    'ai.crossTitle': ('Tanya lintas server', 'Ask across servers'),
    'ai.crossHint': (
      'Pertanyaan dikirim bersama ringkasan metrik semua VPS tersimpan.',
      'Your question is sent with a summary of every saved VPS.',
    ),
    'ai.crossExample': (
      'VPS mana yang disknya paling penuh dan apa langkah amannya?',
      'Which VPS has the fullest disk and what is the safe next step?',
    ),
    'ai.crossAsk': ('Tanya', 'Ask'),
    'ai.crossEmpty': (
      'Belum ada profil VPS tersimpan.',
      'No saved VPS profiles yet.',
    ),
    'ai.planRun': ('Jalankan rencana', 'Run plan'),
    'ai.planRunning': ('Menjalankan…', 'Running…'),
    'ai.planStop': ('Hentikan', 'Stop'),
    'ai.planDone': ('Semua langkah selesai.', 'All steps finished.'),
    'ai.planStopped': (
      'Berhenti di langkah yang gagal. Periksa output sebelum lanjut.',
      'Stopped at the failed step. Check the output before continuing.',
    ),
    'ai.actionHint': ('Buka tindakan terkait', 'Open the related action'),
    'ai.actionTarget': ('Target', 'Target'),
    'ai.actionOpen': ('Buka', 'Open'),
    'ai.diffTitle': ('Pratinjau diff', 'Diff preview'),
    'ai.diffOpen': ('Buka', 'Open'),
    'ai.diffPreviewOnly': (
      'Pratinjau saja — belum diterapkan ke server.',
      'Preview only — not applied to the server.',
    ),
    'ai.tableTitle': ('Tabel hasil', 'Result table'),
    'ai.tableRows': ('baris', 'rows'),
    'ai.promptTitle': ('Prompt saya', 'My prompts'),
    'ai.promptHint': (
      'Simpan prompt favorit dan isi variabel seperti {{server}} saat dipakai.',
      'Save favourite prompts and fill variables such as {{server}} when used.',
    ),
    'ai.promptNew': ('Prompt baru', 'New prompt'),
    'ai.promptEdit': ('Ubah prompt', 'Edit prompt'),
    'ai.promptName': ('Nama', 'Name'),
    'ai.promptBody': ('Isi prompt', 'Prompt body'),
    'ai.promptVars': (
      'Variabel: {{server}}, {{unit}}, {{path}}',
      'Variables: {{server}}, {{unit}}, {{path}}',
    ),
    'ai.promptRequired': (
      'Nama dan isi prompt wajib diisi.',
      'Name and prompt body are required.',
    ),
    'ai.promptDelete': ('Hapus prompt?', 'Delete prompt?'),
    'ai.promptUse': ('Pakai prompt', 'Use prompt'),
    'ai.promptVarTitle': ('Isi variabel', 'Fill variables'),
    'ai.promptEmpty': (
      'Belum ada prompt. Tambahkan satu untuk memulai.',
      'No prompts yet. Add one to get started.',
    ),
    'ai.copilotStructured': (
      'Untuk beberapa langkah, keluarkan blok serversaku-plan berisi JSON '
          '{"title":"...","steps":[{"label":"...","command":"...","risk":"low",'
          '"note":"..."}]}. Untuk aksi non-shell, pakai blok serversaku-action '
          'berisi {"action":"playbook|cron|logs|disk|services|files|terminal",'
          '"label":"...","target":"..."}. Untuk data, pakai blok serversaku-table '
          '{"columns":[...],"rows":[[...]]}. Untuk usulan perubahan konfigurasi, '
          'pakai blok serversaku-diff {"path":"...","diff":"..."} dan jangan '
          'menyatakan sudah diterapkan.',
      'For multi-step work, emit a serversaku-plan block with JSON '
          '{"title":"...","steps":[{"label":"...","command":"...","risk":"low",'
          '"note":"..."}]}. For non-shell actions, use a serversaku-action block '
          'with {"action":"playbook|cron|logs|disk|services|files|terminal",'
          '"label":"...","target":"..."}. For data, use a serversaku-table block '
          '{"columns":[...],"rows":[[...]]}. For proposed config changes, use a '
          'serversaku-diff block {"path":"...","diff":"..."} and never claim it '
          'has been applied.',
    ),
    'ai.quickTitle': ('Coba cepat', 'Quick start'),
    'ai.quick.disk': ('Disk penuh', 'Disk full'),
    'ai.quickPrompt.disk': (
      'Disk VPS-ku hampir penuh. Tolong cek pemakaian disk, temukan folder '
          'atau file terbesar, dan beri langkah aman untuk mengosongkannya.',
      'My VPS disk is nearly full. Check disk usage, find the biggest folders '
          'or files, and give safe steps to free space.',
    ),
    'ai.quick.nginx': ('Nginx error', 'Nginx error'),
    'ai.quickPrompt.nginx': (
      'Nginx di server ini bermasalah. Tolong cek status service, konfigurasi, '
          'dan log error terakhir, lalu jelaskan penyebab paling mungkin.',
      'Nginx on this server is having problems. Check the service status, '
          'configuration, and latest error logs, then explain the likely cause.',
    ),
    'ai.quick.security': ('Audit keamanan', 'Security audit'),
    'ai.quickPrompt.security': (
      'Lakukan audit keamanan ringan: cek port terbuka, user login terakhir, '
          'update keamanan tertunda, dan file permission sensitif.',
      'Run a light security audit: open ports, recent logins, pending security '
          'updates, and permissions on sensitive files.',
    ),
    'ai.quick.docker': ('Docker lambat', 'Docker slow'),
    'ai.quickPrompt.docker': (
      'Docker di server ini terasa lambat atau makan banyak resource. Tolong '
          'cek container yang berjalan, pemakaian CPU/RAM, dan sisa disk.',
      'Docker on this server feels slow or uses too many resources. Check '
          'running containers, CPU/RAM usage, and free disk.',
    ),
    'ai.slash.button': ('Perintah cepat', 'Quick commands'),
    'ai.slash.buttonTitle': ('Perintah cepat', 'Quick commands'),
    'ai.slash.buttonHint': (
      'Jalankan perintah siap pakai tanpa menunggu AI. Ketik / di kolom pesan untuk saran.',
      'Run ready-made commands without waiting for the AI. Type / in the composer for suggestions.',
    ),
    'ai.slash.suggestionTitle': ('Perintah cepat', 'Quick commands'),
    'ai.slash.unknown': (
      'Perintah /{name} tidak dikenal.',
      'Unknown command /{name}.',
    ),
    'ai.slash.helpTitle': (
      'Perintah cepat tersedia:',
      'Available quick commands:',
    ),
    'ai.slash.title.cek-disk': ('Cek disk', 'Disk check'),
    'ai.slash.title.restart-nginx': ('Restart Nginx', 'Restart Nginx'),
    'ai.slash.title.lihat-log': ('Log layanan', 'Service log'),
    'ai.slash.title.laporan': ('Laporan server', 'Server report'),
    'ai.slash.title.bantuan': ('Bantuan', 'Help'),
    'ai.slash.desc.cek-disk': (
      'Cek pemakaian disk dan folder terbesar',
      'Check disk usage and biggest folders',
    ),
    'ai.slash.desc.restart-nginx': (
      'Usulkan restart Nginx (butuh persetujuan)',
      'Propose an Nginx restart (needs approval)',
    ),
    'ai.slash.desc.lihat-log': (
      'Lihat 80 baris log terakhir sebuah layanan',
      'Show the last 80 log lines for a service',
    ),
    'ai.slash.desc.laporan': (
      'Buat laporan kondisi server dari data live',
      'Build a server report from live data',
    ),
    'ai.slash.desc.bantuan': (
      'Tampilkan daftar perintah cepat',
      'Show the quick command list',
    ),
    'ai.slash.diskTitle': ('Pemeriksaan disk', 'Disk check'),
    'ai.slash.diskDone': (
      'Berikut pemakaian disk dan folder terbesar di VPS:',
      'Here is the disk usage and biggest folders on the VPS:',
    ),
    'ai.slash.logTitle': (
      'Log {unit} (80 baris terakhir)',
      'Logs for {unit} (last 80 lines)',
    ),
    'ai.slash.logDone': (
      'Berikut log terbaru dari layanan:',
      'Here are the latest service logs:',
    ),
    'ai.slash.logUsage': (
      'Gunakan: /lihat-log <layanan>',
      'Use: /lihat-log <service>',
    ),
    'ai.slash.restartProposal': (
      'Agen menyiapkan perintah restart Nginx. Tinjau lalu tekan Jalankan untuk mengeksekusi di VPS.',
      'The agent prepared an Nginx restart command. Review it then press Run to execute on the VPS.',
    ),
    'ai.slash.restartNote': (
      'Restart Nginx setelah konfigurasi berubah; layanan akan diverifikasi otomatis.',
      'Restart Nginx after config changes; the service is verified automatically.',
    ),
    'ai.slash.failed': ('Perintah gagal: {error}', 'Command failed: {error}'),
    'ai.effort': ('Effort', 'Effort'),
    'ai.effortTitle': ('Tingkat effort AI', 'AI effort level'),
    'ai.effort.low': ('Rendah • cepat', 'Low • fast'),
    'ai.effort.medium': ('Sedang • seimbang', 'Medium • balanced'),
    'ai.effort.high': ('Tinggi • mendalam', 'High • thorough'),
    'ai.effortHint.low': (
      'Jawab cepat dengan penalaran minimal.',
      'Answer quickly with minimal reasoning.',
    ),
    'ai.effortHint.medium': (
      'Keseimbangan kecepatan dan ketelitian.',
      'Balance between speed and accuracy.',
    ),
    'ai.effortHint.high': (
      'Pikirkan mendalam, cek edge case, dan verifikasi jawaban.',
      'Reason deeply, check edge cases, and verify the answer.',
    ),
    'ai.effortPrompt.low': (
      'Gunakan effort rendah: jawab cepat dan ringkas, tanpa analisis panjang.',
      'Use low effort: answer quickly and concisely, without long analysis.',
    ),
    'ai.effortPrompt.medium': (
      'Gunakan effort sedang: seimbangkan kecepatan dan ketelitian.',
      'Use medium effort: balance speed and accuracy.',
    ),
    'ai.effortPrompt.high': (
      'Gunakan effort tinggi: pikirkan langkah demi langkah, pertimbangkan '
          'edge case, dan verifikasi jawaban sebelum mengirim.',
      'Use high effort: think step by step, consider edge cases, and verify '
          'the answer before replying.',
    ),
    'ai.note': ('Catatan server', 'Server note'),
    'ai.noteTitle': ('Catatan konteks server', 'Server context note'),
    'ai.noteHint': (
      'Catatan ini disisipkan ke setiap prompt AI untuk server ini. '
          'Misal: "VPS produksi, jangan restart nginx tanpa konfirmasi".',
      'This note is added to every AI prompt for this server. '
          'E.g. "Production VPS, never restart nginx without confirmation".',
    ),
    'ai.noteSaved': ('Catatan server disimpan.', 'Server note saved.'),
    'ai.notePrompt': (
      'Konteks server ini: {note}. Utamakan instruksi khusus server ini di atas petunjuk umum.',
      'Context for this server: {note}. Above all, follow these server-specific instructions.',
    ),
    'ai.noteActive': ('Ada catatan', 'Note set'),
    'ai.healthTitle': ('Model AI belum siap', 'AI model is not ready'),
    'ai.noModelsHint': (
      'OpenCode berjalan tetapi tidak mengembalikan model. Coba lagi atau mulai ulang layanan di VPS.',
      'OpenCode is running but returned no models. Retry or restart the service on the VPS.',
    ),
    'ai.restartOpenCode': ('Mulai ulang OpenCode', 'Restart OpenCode'),
    'ai.restartDone': ('OpenCode dimulai ulang.', 'OpenCode restarted.'),
    'ai.restartFailed': (
      'Gagal memulai ulang: {error}',
      'Restart failed: {error}',
    ),
    'ai.notReady': (
      'Model AI belum siap. Coba lagi dari banner di atas.',
      'The AI model is not ready. Retry from the banner above.',
    ),
    'ai.emptyChat': (
      'Chat kosong. Tulis pertanyaan baru.',
      'Empty chat. Ask a new question.',
    ),
    'ai.speak': ('Bacakan', 'Read aloud'),
    'ai.speaking': ('Membacakan jawaban…', 'Reading the answer aloud…'),
    'ai.regenerate': ('Buat ulang jawaban', 'Regenerate answer'),
    'ai.editSend': ('Edit & kirim ulang', 'Edit & resend'),

    // Ops / server tools
    'ops.title': ('Alat server', 'Server tools'),
    'ops.subtitle': (
      'Log, Docker, dan proses server tanpa membuka terminal penuh.',
      'Logs, Docker, and processes without opening a full terminal.',
    ),
    'ops.logs': ('Log viewer', 'Log viewer'),
    'ops.logsSub': (
      'Baca journalctl, file log, dan live tail',
      'Read journalctl, log files, and live tail',
    ),
    'ops.docker': ('Panel Docker', 'Docker panel'),
    'ops.dockerSub': (
      'Container, image, dan compose project',
      'Containers, images, and compose projects',
    ),
    'ops.processes': ('Process manager', 'Process manager'),
    'ops.processesSub': (
      'Lihat CPU/RAM dan hentikan proses bermasalah',
      'Inspect CPU/RAM and stop runaway processes',
    ),
    'ops.open': ('Buka', 'Open'),
    'ops.unavailable': ('Tidak tersedia', 'Unavailable'),
    'ops.loading': ('Mengambil data server…', 'Fetching server data…'),
    'ops.system': ('Ringkasan sistem', 'System summary'),

    // Cron
    'cron.title': ('Penjadwal cron', 'Cron scheduler'),
    'cron.subtitle': (
      'Kelola cron job user SSH tanpa menyentuh terminal.',
      'Manage your SSH user cron jobs without a terminal.',
    ),
    'cron.userNote': (
      'Daftar ini memakai crontab user SSH. Cron sistem (root) tidak diubah.',
      'This list uses the SSH user crontab. Root system cron is untouched.',
    ),
    'cron.add': ('Tambah cron', 'Add cron'),
    'cron.saved': ('Cron job ditambahkan.', 'Cron job added.'),
    'cron.deleted': ('Cron job dihapus.', 'Cron job deleted.'),
    'cron.empty': (
      'Belum ada cron job. Tambahkan yang pertama.',
      'No cron jobs yet. Add your first one.',
    ),
    'cron.deleteTitle': ('Hapus cron job?', 'Delete cron job?'),
    'cron.deleteBody': (
      'Perintah berikut akan dihapus permanen:\n{command}',
      'This command will be removed permanently:\n{command}',
    ),
    'cron.addTitle': ('Cron job baru', 'New cron job'),
    'cron.schedule': ('Jadwal', 'Schedule'),
    'cron.expression': ('Ekspresi cron', 'Cron expression'),
    'cron.command': ('Perintah', 'Command'),
    'cron.invalid': (
      'Jadwal atau perintah belum valid.',
      'Schedule or command is not valid.',
    ),
    'cron.preset5m': ('Tiap 5 menit', 'Every 5 minutes'),
    'cron.presetHourly': ('Tiap jam', 'Hourly'),
    'cron.presetDaily': ('Tiap hari 03:00', 'Daily at 03:00'),
    'cron.presetWeekly': ('Tiap Senin 03:00', 'Mondays at 03:00'),
    'cron.presetReboot': ('Saat boot', 'On reboot'),
    'cron.presetCustom': ('Kustom…', 'Custom…'),

    // App Store
    'store.title': ('App Store', 'App Store'),
    'store.subtitle': (
      'Pasang paket server populer langsung dari ponsel.',
      'Install popular server packages right from your phone.',
    ),
    'store.search': ('Cari aplikasi…', 'Search apps…'),
    'store.all': ('Semua', 'All'),
    'store.server': ('Server', 'Server'),
    'store.tools': ('Alat', 'Tools'),
    'store.sudoNote': (
      'Pemasangan memakai sudo. Kamu akan diminta menyetujui aksi berisiko.',
      'Installs use sudo. You will be asked to approve each risky action.',
    ),
    'store.emptySearch': (
      'Tidak ada aplikasi yang cocok.',
      'No matching apps.',
    ),
    'store.install': ('Pasang', 'Install'),
    'store.installed': ('Terpasang', 'Installed'),
    'store.package': ('Paket: {pkg}', 'Package: {pkg}'),
    'store.installTitle': ('Pasang {name}?', 'Install {name}?'),
    'store.installBody': (
      'Aplikasi akan dipasang lewat package manager sistem. Proses bisa memakan waktu beberapa menit.',
      'The app will be installed via the system package manager. This can take a few minutes.',
    ),
    'store.installing': ('Memasang {name}…', 'Installing {name}…'),
    'store.installingTitle': ('Memasang paket', 'Installing packages'),
    'store.sudoWait': (
      'Jangan tutup aplikasi sampai proses selesai.',
      'Keep the app open until this finishes.',
    ),
    'store.installedOk': ('{name} berhasil dipasang.', '{name} installed.'),

    // Database
    'db.title': ('Kelola database', 'Database manager'),
    'db.subtitle': (
      'Lihat, buat, dan hapus database MySQL/MariaDB atau PostgreSQL.',
      'View, create, and drop MySQL/MariaDB or PostgreSQL databases.',
    ),
    'db.noneTitle': ('Database belum terpasang', 'No database engine found'),
    'db.noneBody': (
      'Pasang MySQL/MariaDB atau PostgreSQL dari App Store untuk mulai.',
      'Install MySQL/MariaDB or PostgreSQL from the App Store to begin.',
    ),
    'db.openStore': ('Buka App Store', 'Open App Store'),
    'db.databases': ('Database', 'Databases'),
    'db.count': ('{count} database', '{count} databases'),
    'db.empty': ('Belum ada database.', 'No databases yet.'),
    'db.users': ('User', 'Users'),
    'db.noUsers': ('Belum ada user.', 'No users yet.'),
    'db.size': ('{size} MB', '{size} MB'),
    'db.add': ('Database baru', 'New database'),
    'db.addTitle': ('Buat database', 'Create database'),
    'db.name': ('Nama database', 'Database name'),
    'db.createUser': ('Buat user database', 'Create database user'),
    'db.createUserSub': (
      'Beri user akses penuh ke database baru.',
      'Grant a user full access to the new database.',
    ),
    'db.username': ('Username', 'Username'),
    'db.password': ('Password', 'Password'),
    'db.nameInvalid': (
      'Nama database hanya huruf, angka, underscore.',
      'Database name may only contain letters, numbers, underscore.',
    ),
    'db.userInvalid': (
      'Username hanya huruf, angka, underscore.',
      'Username may only contain letters, numbers, underscore.',
    ),
    'db.passwordRequired': ('Password wajib diisi.', 'Password is required.'),
    'db.created': ('Database {name} dibuat.', 'Database {name} created.'),
    'db.dropped': ('Database {name} dihapus.', 'Database {name} deleted.'),
    'db.drop': ('Hapus', 'Drop'),
    'db.dropTitle': ('Hapus database?', 'Drop database?'),
    'db.dropBody': (
      'Semua tabel di {name} akan dihapus permanen.',
      'All tables in {name} will be permanently removed.',
    ),

    // WP Toolkit
    'wp.title': ('WP Toolkit', 'WP Toolkit'),
    'wp.subtitle': (
      'Deteksi instalasi WordPress lalu perbarui core, plugin, dan tema.',
      'Detect WordPress installs and update core, plugins, and themes.',
    ),
    'wp.empty': (
      'Tidak ada instalasi WordPress yang terdeteksi.',
      'No WordPress installations detected.',
    ),
    'wp.cliMissing': ('WP-CLI belum terpasang', 'WP-CLI is not installed'),
    'wp.cliMissingBody': (
      'Pasang WP-CLI agar update bisa dijalankan dari sini.',
      'Install WP-CLI so updates can run from here.',
    ),
    'wp.installCli': ('Pasang WP-CLI', 'Install WP-CLI'),
    'wp.installingCli': ('Memasang WP-CLI…', 'Installing WP-CLI…'),
    'wp.cliInstalled': ('WP-CLI berhasil dipasang.', 'WP-CLI installed.'),
    'wp.unknownVersion': ('versi ?', 'version ?'),
    'wp.owner': ('owner {owner}', 'owner {owner}'),
    'wp.updates': (
      '{plugins} plugin · {themes} tema perlu update',
      '{plugins} plugins · {themes} themes need updates',
    ),
    'wp.noUpdates': ('Semua up to date', 'Everything up to date'),
    'wp.needCli': ('Perintah update butuh WP-CLI.', 'Updates require WP-CLI.'),
    'wp.updateAll': ('Update semua', 'Update all'),
    'wp.updateTitle': ('Perbarui WordPress?', 'Update WordPress?'),
    'wp.updateBody': (
      'Core, plugin, tema, dan skema database di {path} akan diperbarui.',
      'Core, plugins, themes, and the database schema at {path} will be updated.',
    ),
    'wp.updating': ('Memperbarui WordPress…', 'Updating WordPress…'),
    'wp.updated': ('WordPress diperbarui.', 'WordPress updated.'),
    'wp.details': ('Plugin & tema', 'Plugins & themes'),
    'wp.plugins': ('Plugin', 'Plugins'),
    'wp.themes': ('Tema', 'Themes'),
    'wp.updateOne': ('Perbarui', 'Update'),
    'wp.upToDate': ('Terbaru', 'Up to date'),
    'wp.inactive': ('nonaktif', 'inactive'),
    'wp.maintenance': ('Mode maintenance', 'Maintenance mode'),
    'wp.maintenanceSub': (
      'Sembunyikan situs dari pengunjung saat update.',
      'Hide the site from visitors during updates.',
    ),
    'wp.maintenanceOn': ('Mode maintenance aktif.', 'Maintenance mode on.'),
    'wp.maintenanceOff': (
      'Mode maintenance nonaktif.',
      'Maintenance mode off.',
    ),
    'wp.noPlugins': ('Tidak ada plugin.', 'No plugins.'),
    'wp.noThemes': ('Tidak ada tema.', 'No themes.'),
    'wp.itemUpdated': ('{name} diperbarui.', '{name} updated.'),
    'wp.newSite': ('Situs baru', 'New site'),
    'wp.newSiteTitle': ('Buat situs WordPress', 'Create WordPress site'),
    'wp.domain': ('Domain', 'Domain'),
    'wp.path': ('Folder situs', 'Site folder'),
    'wp.dbName': ('Nama database', 'Database name'),
    'wp.dbUser': ('User database', 'Database user'),
    'wp.dbPassword': ('Password database', 'Database password'),
    'wp.siteTitle': ('Judul situs', 'Site title'),
    'wp.adminUser': ('Admin WordPress', 'WordPress admin'),
    'wp.adminPassword': ('Password admin', 'Admin password'),
    'wp.adminEmail': ('Email admin', 'Admin email'),
    'wp.createNginx': ('Buat vhost Nginx', 'Create Nginx vhost'),
    'wp.createNginxSub': (
      'Tambahkan server block HTTP dan reload Nginx.',
      'Add an HTTP server block and reload Nginx.',
    ),
    'wp.creating': ('Membuat situs WordPress…', 'Creating WordPress site…'),
    'wp.created': ('Situs {domain} dibuat.', 'Site {domain} created.'),
    'wp.createHint': (
      'Butuh WP-CLI, MySQL/MariaDB, dan akses sudo. Domain tetap perlu diarahkan ke IP VPS.',
      'Requires WP-CLI, MySQL/MariaDB, and sudo. The domain still needs to point to the VPS IP.',
    ),

    // Nginx site manager
    'nginx.title': ('Nginx sites', 'Nginx sites'),
    'nginx.subtitle': (
      'Daftar vhost, aktif/nonaktif, tambah situs static/PHP/proxy, SSL, dan log.',
      'List vhosts, toggle, add static/PHP/proxy sites, SSL, and logs.',
    ),
    'nginx.reload': ('Reload Nginx', 'Reload Nginx'),
    'nginx.reloaded': ('Nginx di-reload.', 'Nginx reloaded.'),
    'nginx.empty': ('Tidak ada vhost yang terdeteksi.', 'No vhosts detected.'),
    'nginx.add': ('Tambah situs', 'Add site'),
    'nginx.addTitle': ('Tambah situs baru', 'Add a new site'),
    'nginx.addHint': (
      'Pilih jenis situs: reverse proxy, statis, atau PHP-FPM.',
      'Choose the site type: reverse proxy, static, or PHP-FPM.',
    ),
    'nginx.domain': ('Domain', 'Domain'),
    'nginx.upstream': ('Upstream', 'Upstream'),
    'nginx.upstreamHint': ('127.0.0.1:3000', '127.0.0.1:3000'),
    'nginx.websocket': ('Dukungan WebSocket', 'WebSocket support'),
    'nginx.websocketSub': (
      'Tambahkan header Upgrade/Connection.',
      'Add Upgrade/Connection headers.',
    ),
    'nginx.created': (
      'Situs {domain} dibuat & Nginx di-reload.',
      'Site {domain} created and Nginx reloaded.',
    ),
    'nginx.enabled': ('Aktif', 'Enabled'),
    'nginx.disabled': ('Nonaktif', 'Disabled'),
    'nginx.enableTitle': ('Aktifkan situs?', 'Enable site?'),
    'nginx.disableTitle': ('Nonaktifkan situs?', 'Disable site?'),
    'nginx.toggleBody': ('{name} akan {action}.', '{name} will be {action}.'),
    'nginx.enableWord': ('diaktifkan', 'enabled'),
    'nginx.disableWord': ('dinonaktifkan', 'disabled'),
    'nginx.deleteTitle': ('Hapus situs?', 'Delete site?'),
    'nginx.deleteBody': (
      'Konfigurasi {name} akan dihapus permanen.',
      'The {name} configuration will be permanently removed.',
    ),
    'nginx.deleted': ('Situs {name} dihapus.', 'Site {name} deleted.'),
    'nginx.reloadTest': (
      'nginx -t gagal. Periksa konfigurasi:',
      'nginx -t failed. Check the configuration:',
    ),
    'nginx.invalidDomain': ('Domain tidak valid.', 'Invalid domain.'),
    'nginx.invalidUpstream': (
      'Upstream harus host:port atau URL http(s).',
      'Upstream must be host:port or an http(s) URL.',
    ),
    'nginx.managedNote': (
      'Situs panel (aaPanel/CyberPanel) sebaiknya diubah dari panelnya.',
      'Panel sites (aaPanel/CyberPanel) are best managed from their panel.',
    ),
    'nginx.proxy': ('proxy', 'proxy'),
    'nginx.static': ('static', 'static'),

    // Database lanjutan
    'db.export': ('Ekspor SQL', 'Export SQL'),
    'db.exportTitle': ('Ekspor database', 'Export database'),
    'db.exportBody': (
      'Dump {name} akan dibuat di server lalu diunduh ke folder Documents.',
      'A dump of {name} will be created on the server and downloaded to Documents.',
    ),
    'db.exported': ('Dump disimpan: {path}', 'Dump saved: {path}'),
    'db.import': ('Impor SQL', 'Import SQL'),
    'db.importTitle': ('Impor SQL', 'Import SQL'),
    'db.importBody': (
      'File .sql akan diunggah dan dijalankan pada database {engine}. Data yang ada bisa tertimpa.',
      'The .sql file will be uploaded and run against {engine}. Existing data may be overwritten.',
    ),
    'db.imported': ('Impor selesai.', 'Import finished.'),
    'db.importPick': ('Pilih file .sql', 'Pick a .sql file'),
    'db.exporting': ('Mengekspor {name}…', 'Exporting {name}…'),
    'db.importing': ('Mengimpor SQL…', 'Importing SQL…'),
    'db.query': ('Query console', 'Query console'),
    'db.queryTitle': ('Query console', 'Query console'),
    'db.queryHint': (
      'SELECT * FROM users LIMIT 10;',
      'SELECT * FROM users LIMIT 10;',
    ),
    'db.queryRun': ('Jalankan', 'Run'),
    'db.queryEmpty': ('Hasil kosong.', 'Empty result.'),
    'db.queryRows': ('{count} baris', '{count} rows'),
    'db.queryRisk': (
      'Query ini bisa mengubah data. Jalankan?',
      'This query may modify data. Run it?',
    ),
    'db.grants': ('Hak akses', 'Privileges'),
    'db.grantsTitle': ('Hak akses {user}', 'Privileges for {user}'),
    'db.grantOn': ('Beri akses ke {db}', 'Grant access to {db}'),
    'db.granted': ('Akses diberikan ke {user}.', 'Access granted to {user}.'),
    'db.revoke': ('Cabut akses', 'Revoke access'),
    'db.revoked': ('Akses dicabut dari {user}.', 'Access revoked from {user}.'),
    'db.addUser': ('Tambah user', 'Add user'),
    'db.addUserTitle': ('Buat user database', 'Create database user'),
    'db.userCreated': ('User {name} dibuat.', 'User {name} created.'),
    'db.dropUser': ('Hapus user', 'Drop user'),
    'db.dropUserTitle': ('Hapus user?', 'Drop user?'),
    'db.dropUserBody': (
      'User {name} akan dihapus. Database miliknya tidak ikut terhapus.',
      'User {name} will be removed. Their databases are kept.',
    ),
    'db.userDropped': ('User {name} dihapus.', 'User {name} removed.'),
    'db.manageUser': ('Kelola user', 'Manage user'),
    'db.chooseDb': ('Pilih database', 'Choose database'),
    'db.noDatabases': (
      'Belum ada database untuk diberi akses.',
      'No databases to grant yet.',
    ),

    // App Store lanjutan
    'store.update': ('Update', 'Update'),
    'store.updateTitle': ('Perbarui {name}?', 'Update {name}?'),
    'store.updateBody': (
      'Paket {pkg} akan diperbarui ke versi terbaru.',
      'Package {pkg} will be upgraded to the latest version.',
    ),
    'store.updatedOk': ('{name} diperbarui.', '{name} updated.'),
    'store.updatable': ('Update tersedia', 'Update available'),
    'store.uninstall': ('Copot', 'Uninstall'),
    'store.uninstallTitle': ('Copot {name}?', 'Uninstall {name}?'),
    'store.uninstallBody': (
      'Paket {pkg} akan dihapus dari server. Konfigurasi terkait mungkin tertinggal.',
      'Package {pkg} will be removed from the server. Related config may remain.',
    ),
    'store.uninstalledOk': ('{name} dicopot.', '{name} uninstalled.'),
    'store.log': ('Log instalasi', 'Install log'),
    'store.logWaiting': ('Menunggu output…', 'Waiting for output…'),
    'store.logDone': ('Selesai.', 'Finished.'),
    'store.updateAll': ('Perbarui semua', 'Update all'),
    'store.updateAllTitle': ('Perbarui paket?', 'Update packages?'),
    'store.updateAllBody': (
      '{count} paket akan diperbarui.',
      '{count} packages will be updated.',
    ),
    'store.updatedCount': (
      '{count} paket diperbarui.',
      '{count} packages updated.',
    ),
    'store.updates': ('{count} update', '{count} updates'),

    // App Store 2.0
    'store.cat.web': ('Web', 'Web'),
    'store.cat.database': ('Database', 'Database'),
    'store.cat.runtime': ('Runtime', 'Runtime'),
    'store.cat.devops': ('DevOps', 'DevOps'),
    'store.cat.security': ('Keamanan', 'Security'),
    'store.cat.monitoring': ('Monitoring', 'Monitoring'),
    'store.cat.backup': ('Backup', 'Backup'),
    'store.cat.network': ('Jaringan', 'Network'),
    'store.cat.utilities': ('Utilitas', 'Utilities'),
    'store.viewAll': ('Semua', 'All'),
    'store.viewInstalled': ('Terpasang', 'Installed'),
    'store.viewUpdates': ('Ada update', 'Updates'),
    'store.count': ('{count} aplikasi', '{count} apps'),
    'store.details': ('Detail aplikasi', 'App details'),
    'store.packageApt': ('Paket apt', 'apt package'),
    'store.packageDnf': ('Paket dnf', 'dnf package'),
    'store.packageManager': ('Package manager', 'Package manager'),
    'store.serviceActive': ('Service aktif', 'Service active'),
    'store.serviceInactive': ('Service mati', 'Service inactive'),
    'store.notAvailable': ('Tidak tersedia', 'Not available'),
    'store.notAvailableBody': (
      '{name} belum tersedia untuk package manager {manager}.',
      '{name} is not available for {manager}.',
    ),
    'store.refreshRepo': ('Segarkan repo', 'Refresh repos'),
    'store.refreshRepoTitle': (
      'Segarkan indeks paket?',
      'Refresh package index?',
    ),
    'store.refreshRepoBody': (
      'Indeks apt/dnf akan diperbarui agar status update lebih akurat.',
      'The apt/dnf index will be refreshed so update status is accurate.',
    ),
    'store.refreshingRepo': (
      'Menyegarkan indeks paket…',
      'Refreshing package index…',
    ),
    'store.repoRefreshed': (
      'Indeks paket diperbarui.',
      'Package index refreshed.',
    ),
    'store.updatingTitle': ('Memperbarui paket', 'Updating packages'),
    'store.uninstallingTitle': ('Mencopot paket', 'Uninstalling packages'),
    'store.purgingTitle': (
      'Mencopot & menghapus konfigurasi',
      'Removing package and config',
    ),
    'store.purge': ('Copot + hapus config', 'Remove + delete config'),
    'store.purgeTitle': (
      'Copot {name} dan hapus konfigurasi?',
      'Remove {name} and delete config?',
    ),
    'store.purgeBody': (
      'Paket {pkg} beserta file konfigurasinya akan dihapus. Data aplikasi bisa ikut hilang.',
      'Package {pkg} and its configuration files will be removed. App data may be lost.',
    ),
    'store.purgedOk': (
      '{name} dicopot dan konfigurasinya dihapus.',
      '{name} removed and config deleted.',
    ),
    'store.docs': ('Dokumentasi', 'Documentation'),
    'store.updateCustom': ('Perbarui tool', 'Update tool'),
    'store.conflictTitle': ('Konflik aplikasi', 'App conflict'),
    'store.conflictBody': (
      '{name} biasanya tidak berjalan bersama {conflicts}. Copot atau hentikan dulu aplikasi tersebut.',
      '{name} usually does not run alongside {conflicts}. Remove or stop it first.',
    ),
    'store.available': ('Tersedia', 'Available'),
    'store.versionValue': ('Versi {version}', 'Version {version}'),

    // Tema lanjutan
    'settings.accent': ('Warna aksen', 'Accent color'),
    'settings.accentSub': (
      'Timpa warna aksen preset tema.',
      'Override the theme accent color.',
    ),
    'settings.font': ('Pasangan font', 'Font pairing'),
    'settings.fontSub': ('Font judul dan teks isi.', 'Display and body fonts.'),
    'theme.followPreset': ('Ikuti tema', 'Follow theme'),
    'theme.preview': ('Pratinjau tema', 'Theme preview'),
    'theme.previewHint': (
      'Contoh tampilan dengan warna dan font ini.',
      'Sample UI with this color and font.',
    ),
    'theme.apply': ('Pakai tema ini', 'Use this theme'),
    'theme.applied': ('Tema {name} dipakai.', 'Theme {name} applied.'),
    'theme.current': ('Sedang dipakai', 'Currently active'),
    'font.saku': ('Baloo 2 · Plus Jakarta Sans', 'Baloo 2 · Plus Jakarta Sans'),
    'font.modern': ('Outfit · Inter', 'Outfit · Inter'),
    'font.tech': ('Space Grotesk · Inter', 'Space Grotesk · Inter'),
    'font.soft': ('Nunito · Nunito', 'Nunito · Nunito'),
    'font.editorial': ('Playfair Display · Lora', 'Playfair Display · Lora'),
    'font.rounded': ('Rubik · Rubik', 'Rubik · Rubik'),

    // Log viewer
    'logs.title': ('Log viewer', 'Log viewer'),
    'logs.source': ('Sumber log', 'Log source'),
    'logs.live': ('Live tail', 'Live tail'),
    'logs.snapshot': ('Muat ulang', 'Reload'),
    'logs.pause': ('Jeda', 'Pause'),
    'logs.resume': ('Lanjutkan', 'Resume'),
    'logs.all': ('Semua', 'All'),
    'logs.search': ('Cari di log…', 'Search logs…'),
    'logs.empty': ('Tidak ada baris log yang cocok.', 'No matching log lines.'),
    'logs.lines': ('{count} baris', '{count} lines'),
    'logs.copied': ('Log disalin.', 'Log copied.'),
    'logs.export': ('Ekspor log', 'Export log'),
    'logs.exported': ('Log disimpan ke {path}', 'Log saved to {path}'),
    'logs.followStarted': ('Live tail aktif.', 'Live tail started.'),
    'logs.followStopped': ('Live tail berhenti.', 'Live tail stopped.'),
    'logs.custom': ('File log lain…', 'Another log file…'),
    'logs.customHint': (
      'Path absolut, mis. /var/log/nginx/error.log',
      'Absolute path, e.g. /var/log/nginx/error.log',
    ),
    'logs.errorLevel': ('Error', 'Error'),
    'logs.warningLevel': ('Warning', 'Warning'),
    'logs.infoLevel': ('Info', 'Info'),

    // Docker
    'docker.title': ('Panel Docker', 'Docker panel'),
    'docker.containers': ('Container', 'Containers'),
    'docker.images': ('Image', 'Images'),
    'docker.compose': ('Compose project', 'Compose projects'),
    'docker.running': ('Berjalan', 'Running'),
    'docker.all': ('Semua', 'All'),
    'docker.onlyRunning': ('Hanya berjalan', 'Running only'),
    'docker.start': ('Start', 'Start'),
    'docker.stop': ('Stop', 'Stop'),
    'docker.restart': ('Restart', 'Restart'),
    'docker.pause': ('Pause', 'Pause'),
    'docker.unpause': ('Lanjutkan', 'Resume'),
    'docker.remove': ('Hapus container', 'Remove container'),
    'docker.logs': ('Log', 'Logs'),
    'docker.stats': ('Statistik', 'Stats'),
    'docker.shell': ('Masuk shell', 'Open shell'),
    'docker.ports': ('Port', 'Ports'),
    'docker.image': ('Image', 'Image'),
    'docker.status': ('Status', 'Status'),
    'docker.actions': ('Aksi', 'Actions'),
    'docker.pruneImages': ('Bersihkan image', 'Prune images'),
    'docker.pruneVolumes': ('Bersihkan volume', 'Prune volumes'),
    'docker.pruneImagesBody': (
      'Semua image tanpa container akan dihapus permanen. Lanjutkan?',
      'Every image without a container will be permanently removed. Continue?',
    ),
    'docker.pruneVolumesBody': (
      'Semua volume tanpa container akan dihapus. Data di dalamnya hilang permanen.',
      'Every unused volume will be removed. Data inside is permanently lost.',
    ),
    'docker.confirmRemove': (
      'Hapus container {name}? Tindakan ini permanen.',
      'Remove container {name}? This cannot be undone.',
    ),
    'docker.empty': ('Tidak ada container.', 'No containers.'),
    'docker.noImages': ('Tidak ada image.', 'No images.'),
    'docker.noCompose': ('Tidak ada compose project.', 'No compose projects.'),
    'docker.composeUp': ('Up', 'Up'),
    'docker.composeDown': ('Down', 'Down'),
    'docker.composeRestart': ('Restart', 'Restart'),
    'docker.notInstalled': (
      'Docker tidak terpasang di server ini.',
      'Docker is not installed on this server.',
    ),
    'docker.daemonDown': (
      'Daemon Docker tidak merespons.',
      'The Docker daemon is not responding.',
    ),
    'docker.missing': ('Docker tidak tersedia', 'Docker unavailable'),
    'docker.statsHint': (
      'Statistik real-time saat tab dibuka',
      'Live stats while this tab is open',
    ),
    'docker.cpu': ('CPU', 'CPU'),
    'docker.memory': ('Memori', 'Memory'),

    // Process manager
    'proc.title': ('Process manager', 'Process manager'),
    'proc.search': ('Cari proses atau command…', 'Search process or command…'),
    'proc.sortCpu': ('CPU', 'CPU'),
    'proc.sortMem': ('RAM', 'RAM'),
    'proc.sortPid': ('PID', 'PID'),
    'proc.kill': ('Hentikan proses', 'Stop process'),
    'proc.killTitle': ('Hentikan PID {pid}?', 'Stop PID {pid}?'),
    'proc.killBody': (
      '{name} akan menerima SIGTERM. Kalau tetap berjalan, kamu bisa memakai SIGKILL.',
      '{name} will receive SIGTERM. If it keeps running, you can use SIGKILL.',
    ),
    'proc.forceKill': ('Paksa SIGKILL', 'Force SIGKILL'),
    'proc.protected': ('Dilindungi', 'Protected'),
    'proc.protectedBody': (
      'Proses ini penting untuk server atau sesi SSH. Hentikan dari terminal kalau benar-benar perlu.',
      'This process is critical for the server or your SSH session. Stop it from a terminal only if you are sure.',
    ),
    'proc.empty': ('Tidak ada proses yang cocok.', 'No matching processes.'),
    'proc.total': ('{count} proses', '{count} processes'),
    'proc.killed': ('PID {pid} dihentikan.', 'PID {pid} stopped.'),
    'proc.critical': ('Proses kritis', 'Critical process'),
    'proc.user': ('User', 'User'),
    'proc.elapsed': ('Umur', 'Age'),
    'proc.command': ('Command', 'Command'),
    'proc.autoRefresh': ('Auto-refresh 2 dtk', 'Auto-refresh 2s'),

    // SFTP editor & batch
    'file.edit': ('Edit teks', 'Edit text'),
    'file.editHint': (
      'Ubah file langsung, lalu simpan.',
      'Edit the file directly, then save.',
    ),
    'file.save': ('Simpan', 'Save'),
    'file.saved': ('File disimpan.', 'File saved.'),
    'file.unsaved': ('Belum disimpan', 'Unsaved changes'),
    'file.unsavedBody': (
      'Perubahan belum disimpan. Keluar tanpa menyimpan?',
      'Changes are not saved. Leave without saving?',
    ),
    'file.conflictTitle': (
      'File berubah di server',
      'File changed on the server',
    ),
    'file.conflictBody': (
      'File ini sudah diubah orang lain. Muat ulang versi terbaru atau timpa dengan perubahanmu.',
      'Someone else changed this file. Reload the latest version or overwrite it with your changes.',
    ),
    'file.reload': ('Muat ulang', 'Reload'),
    'file.overwrite': ('Timpa', 'Overwrite'),
    'file.newFolder': ('Folder baru', 'New folder'),
    'file.folderName': ('Nama folder', 'Folder name'),
    'file.fileName': ('Nama file', 'File name'),
    'file.newFile': ('File baru', 'New file'),
    'file.chownTitle': ('Ubah pemilik', 'Change owner'),
    'file.chownHint': (
      'user, user:group, atau uid:gid',
      'user, user:group, or uid:gid',
    ),
    'file.copyTo': ('Salin ke…', 'Copy to…'),
    'file.moveTo': ('Pindah ke…', 'Move to…'),
    'file.destination': ('Folder tujuan', 'Destination folder'),
    'file.copied': ('Disalin ke {path}', 'Copied to {path}'),
    'file.moved': ('Dipindah ke {path}', 'Moved to {path}'),
    'file.selectAll': ('Pilih semua', 'Select all'),
    'file.downloadSelected': ('Unduh terpilih', 'Download selected'),
    'file.created': ('Berhasil dibuat.', 'Created successfully.'),

    // Terminal
    'term.font': ('Ukuran font', 'Font size'),
    'term.copy': ('Salin pilihan', 'Copy selection'),
    'term.paste': ('Tempel', 'Paste'),
    'term.keys': ('Tombol tambahan', 'Extra keys'),
    'term.tmux': ('Sesi tmux', 'tmux session'),
    'term.tmuxHint': (
      'Buat atau lanjutkan sesi tmux agar tetap hidup.',
      'Create or reattach a tmux session so it survives disconnects.',
    ),
    'term.fullscreen': ('Layar penuh', 'Fullscreen'),
    'term.clear': ('Bersihkan layar', 'Clear screen'),
    'term.copied': ('Pilihan disalin.', 'Selection copied.'),
    'term.noSelection': ('Tidak ada teks yang dipilih.', 'Nothing selected.'),
    'term.disconnected': (
      'Sesi berakhir. Ketuk untuk menyambung lagi.',
      'Session ended. Tap to reconnect.',
    ),
    'term.reconnect': ('Sambung lagi', 'Reconnect'),

    // Quick Settings tile
    'widgetSettings.tile': ('Quick Settings tile', 'Quick Settings tile'),
    'widgetSettings.tileSub': (
      'Tambahkan ServerSaku ke panel Quick Settings untuk melihat status dan membuka alat server sekali ketuk.',
      'Add ServerSaku to the Quick Settings panel to see status and open server tools in one tap.',
    ),
    'widgetSettings.tileHint': (
      'Tarik panel Quick Settings, ketuk ikon pensil, lalu tambahkan ServerSaku. Tile menampilkan CPU terakhir.',
      'Open Quick Settings, tap the pencil icon, then add ServerSaku. The tile shows the last CPU value.',
    ),
    'widgetSettings.requestTile': ('Pasang tile sekarang', 'Add tile now'),
    'widgetSettings.requestTileDone': (
      'Dialog Quick Settings dibuka.',
      'Quick Settings dialog opened.',
    ),
    'widgetSettings.requestTileUnsupported': (
      'Android ini belum mendukung penambahan tile otomatis. Tambahkan manual dari panel Quick Settings.',
      'This Android version cannot add tiles automatically. Add it manually from Quick Settings.',
    ),
    'widgetSettings.tileStatus': ('Status tile', 'Tile status'),
    'widgetSettings.tileActive': ('Aktif di panel', 'Active in panel'),
    'widgetSettings.tileInactive': ('Belum ditambahkan', 'Not added yet'),

    // Multi server
    'multi.title': ('Semua VPS', 'All Servers'),
    'multi.subtitle': (
      'Ringkasan semua profil tersimpan. Data diambil langsung lewat SSH.',
      'Overview of every saved profile, fetched live over SSH.',
    ),
    'multi.totalCpu': ('CPU rata-rata', 'Average CPU'),
    'multi.totalMem': ('Memori terpakai', 'Memory used'),
    'multi.totalDisk': ('Disk terpakai', 'Disk used'),
    'multi.scan': ('Pindai semua', 'Scan all'),
    'multi.scanning': ('Memindai…', 'Scanning…'),
    'multi.noProfiles': (
      'Belum ada profil VPS tersimpan.',
      'No saved VPS profiles yet.',
    ),
    'multi.history': ('Riwayat kesehatan', 'Health history'),
    'multi.group': ('Grup {name}', 'Group {name}'),
    'multi.never': ('Belum pernah terhubung', 'Never connected'),

    // Notifikasi
    'notif.title': ('Riwayat notifikasi', 'Notification history'),
    'notif.empty': ('Belum ada notifikasi.', 'No notifications yet.'),
    'notif.clear': ('Bersihkan riwayat', 'Clear history'),
    'notif.cleared': ('Riwayat dibersihkan.', 'History cleared.'),

    // Kelola aplikasi (App Control Center)
    'store.manage': ('Kelola', 'Manage'),
    'appctl.confirmBody': (
      'Tindakan ini mengubah layanan di VPS. Pastikan kamu tahu risikonya.',
      'This changes a service on the VPS. Make sure you know the risk.',
    ),
    'appctl.start': ('Mulai', 'Start'),
    'appctl.stop': ('Stop', 'Stop'),
    'appctl.restart': ('Restart', 'Restart'),
    'appctl.reload': ('Reload', 'Reload'),
    'appctl.enableBoot': ('Autostart', 'Autostart'),
    'appctl.disableBoot': ('Nonaktif boot', 'Disable boot'),
    'appctl.logs': ('Log', 'Logs'),
    'appctl.logsNoUnit': (
      'Aplikasi ini tidak punya service systemd.',
      'This app has no systemd service.',
    ),
    'appctl.logsHint': (
      'Ketuk Muat ulang untuk membaca journalctl service ini.',
      'Tap Refresh to read this service journalctl.',
    ),
    'appctl.quickActions': ('Aksi cepat', 'Quick actions'),
    'appctl.quickActionsSub': (
      'Perintah umum yang aman untuk aplikasi ini.',
      'Common safe commands for this app.',
    ),
    'appctl.info': ('Informasi runtime', 'Runtime info'),
    'appctl.infoSub': (
      'Diambil langsung dari VPS.',
      'Fetched live from the VPS.',
    ),
    'appctl.ports': ('Port & listener', 'Ports & listeners'),
    'appctl.portsSub': (
      'Socket yang mendengarkan di VPS.',
      'Sockets listening on the VPS.',
    ),
    'appctl.terminalPresets': ('Preset terminal', 'Terminal presets'),
    'appctl.terminalPresetsSub': (
      'Siapkan perintah di Terminal. Kamu tetap bisa mengedit sebelum Enter.',
      'Pre-fill a command in Terminal. You can still edit it before Enter.',
    ),
    'appctl.openTerminal': ('Buka Terminal', 'Open Terminal'),
    'appctl.serviceControl': ('Kontrol service', 'Service control'),
    'appctl.installed': ('Terpasang & siap', 'Installed & ready'),
    'appctl.notInstalled': ('Belum terpasang', 'Not installed'),
    'appctl.notInstalledShort': ('Belum terpasang', 'Not installed'),
    'appctl.notInstalledBody': (
      'Pasang aplikasi ini dari App Store untuk membuka kontrol service, log, '
          'dan Web UI.',
      'Install this app from the App Store to unlock service control, logs and '
          'the Web UI.',
    ),
    'appctl.openWeb': ('Buka Web UI', 'Open Web UI'),
    'appctl.selfSignedNote': (
      'Web UI ini memakai HTTPS dengan sertifikat self-signed. Terima '
          'peringatan browser bila diminta.',
      'This Web UI uses HTTPS with a self-signed certificate. Accept the '
          'browser warning if prompted.',
    ),
    'appctl.tunnelNote': (
      'Dibuka lewat tunnel SSH ke localhost VPS. Tidak ada port yang dibuka '
          'ke internet.',
      'Opened through an SSH tunnel to the VPS localhost. No port is exposed '
          'to the internet.',
    ),
    'appctl.openSsl': ('Kelola SSL', 'Manage SSL'),
    'appctl.openBackup': ('Buka Backup Center', 'Open Backup Center'),
    'appctl.openDatabase': ('Buka Database Manager', 'Open Database Manager'),

    // Pemilih agen AI
    'agent.chooseTitle': ('Pilih agen AI', 'Choose an AI agent'),
    'agent.chooseBody': (
      'OpenCode ringan dan cepat untuk chat server. Hermes lebih kuat untuk '
          'tugas multi-langkah dengan banyak tool.',
      'OpenCode is light and fast for server chat. Hermes is stronger for '
          'multi-step tasks with many tools.',
    ),
    'agent.opencode': ('OpenCode', 'OpenCode'),
    'agent.opencodeSub': (
      'Chat server, baca file, jalankan perintah, dan buat file output.',
      'Server chat, read files, run commands and create output files.',
    ),
    'agent.hermes': ('Hermes', 'Hermes'),
    'agent.hermesSub': (
      'Agen NousResearch dengan tool lengkap, memori sesi, dan instalasi '
          'lebih berat.',
      'NousResearch agent with rich tools, session memory and a heavier '
          'install.',
    ),
    'agent.switch': ('Ganti agen', 'Switch agent'),
    'agent.handoffOpencode': ('Lanjutkan di OpenCode', 'Continue in OpenCode'),
    'agent.remember': ('Ingat pilihan ini', 'Remember this choice'),
    'agent.remembered': ('Pilihan agen disimpan.', 'Agent choice saved.'),
    'agent.current': ('Agen aktif: {name}', 'Active agent: {name}'),

    // Hermes
    'hermes.welcome': (
      'Hermes siap dengan model {model}. Tanyakan apa pun tentang server ini.',
      'Hermes is ready with {model}. Ask anything about this server.',
    ),
    'hermes.needConfig': (
      'Hermes terpasang tapi model belum diatur. Ketuk banner di atas untuk '
          'memilih provider dan model.',
      'Hermes is installed but no model is configured. Tap the banner above to '
          'choose a provider and model.',
    ),
    'hermes.needConfigShort': (
      'Model belum diatur — ketuk untuk mengatur',
      'No model yet — tap to configure',
    ),
    'hermes.installing': ('Memasang Hermes…', 'Installing Hermes…'),
    'hermes.installerWaiting': (
      'Menunggu installer. Proses ini bisa 5–15 menit dan mengunduh Python, '
          'Node, ripgrep, dan FFmpeg.',
      'Waiting for the installer. This can take 5–15 minutes and downloads '
          'Python, Node, ripgrep and FFmpeg.',
    ),
    'hermes.configure': ('Atur Hermes', 'Configure Hermes'),
    'hermes.configureSub': (
      'Isi provider dan model. API key disimpan di ~/.hermes/.env dengan izin '
          '600 dan tidak pernah ditampilkan lagi.',
      'Enter a provider and model. The API key is stored in ~/.hermes/.env '
          'with 600 permissions and never shown again.',
    ),
    'hermes.provider': ('Provider', 'Provider'),
    'hermes.model': ('Model', 'Model'),
    'hermes.envKey': ('Variabel API key', 'API key variable'),
    'hermes.apiKey': ('API key (opsional)', 'API key (optional)'),
    'hermes.apiKeyHelp': (
      'Kosongkan bila sudah login lewat `hermes model` atau memakai provider '
          'OAuth.',
      'Leave empty if you already logged in via `hermes model` or use an OAuth '
          'provider.',
    ),
    'hermes.notInstalled': (
      'Hermes belum terpasang',
      'Hermes is not installed',
    ),
    'hermes.notInstalledBody': (
      'Hermes memasang Python, Node, ripgrep, dan FFmpeg. Butuh RAM ±1 GB dan '
          'disk ±2 GB. Pasang sekarang?',
      'Hermes installs Python, Node, ripgrep and FFmpeg. It needs ~1 GB RAM and '
          '~2 GB disk. Install now?',
    ),
    'hermes.install': ('Pasang Hermes', 'Install Hermes'),
    'hermes.notInstalledShort': (
      'Pasang Hermes dulu.',
      'Install Hermes first.',
    ),
    'hermes.settings': ('Setelan Hermes', 'Hermes settings'),
    'hermes.hint': ('Tanya Hermes…', 'Ask Hermes…'),
    'hermes.title': ('Hermes Agent', 'Hermes Agent'),
    'hermes.status': ('Status Hermes', 'Hermes status'),
    'hermes.version': ('Versi', 'Version'),
    'hermes.activeModel': ('Model & provider', 'Model & provider'),
    'hermes.doctor': ('Jalankan doctor', 'Run doctor'),
    'hermes.doctorDone': ('Doctor selesai.', 'Doctor finished.'),
    'hermes.reconfigure': ('Ubah model / API key', 'Change model / API key'),
    'hermes.installLog': ('Log instalasi Hermes', 'Hermes install log'),
    'hermes.yolo': (
      'Izinkan tool tanpa konfirmasi',
      'Allow tools without approval',
    ),
    'hermes.yoloSub': (
      'Mematikan persetujuan perintah. Hanya aktifkan bila kamu mempercayai '
          'prompt dan server ini.',
      'Disables command approval. Only enable if you trust the prompt and this '
          'server.',
    ),
    'hermes.yoloWarning': (
      'Mode tanpa konfirmasi membuat Hermes bisa menjalankan perintah apa pun '
          'di VPS. Lanjutkan?',
      'Approval-free mode lets Hermes run any command on the VPS. Continue?',
    ),
    'hermes.session': ('Sesi', 'Session'),
    'hermes.sessionResume': ('Melanjutkan sesi {id}', 'Resuming session {id}'),
    'hermes.reset': ('Sesi baru', 'New session'),
    'hermes.resetDone': ('Sesi Hermes direset.', 'Hermes session reset.'),

    // Setelan AI Agents
    'settings.group.ai': ('AI Agents', 'AI Agents'),
    'settings.aiOpenCode': ('OpenCode', 'OpenCode'),
    'settings.aiOpenCodeSub': (
      'Chat AI default untuk server ini. Ringan dan cepat.',
      'Default AI chat for this server. Light and fast.',
    ),
    'settings.aiHermes': ('Hermes Agent', 'Hermes Agent'),
    'settings.aiHermesSub': (
      'Agen NousResearch dengan tool lengkap. Instalasi lebih berat.',
      'NousResearch agent with rich tools. Heavier install.',
    ),
    'settings.aiHermesInstalled': (
      'Hermes terpasang • {version}',
      'Hermes installed • {version}',
    ),
    'settings.aiHermesMissing': ('Belum terpasang', 'Not installed'),
    'settings.aiHermesInstall': ('Pasang otomatis', 'Install automatically'),
    'settings.aiOpen': ('Buka', 'Open'),
    'settings.aiPicker': (
      'Tanyakan pilihan agen saat tombol AI ditekan',
      'Ask which agent when the AI button is pressed',
    ),
    'settings.aiPickerSub': (
      'Matikan untuk langsung membuka agen terakhir.',
      'Turn off to open the last agent immediately.',
    ),
    'settings.aiCurrent': ('Agen default', 'Default agent'),

    // Backup Center
    'backup.title': ('Backup Center', 'Backup Center'),
    'backup.subtitle': (
      'Backup terenkripsi dengan restic, salin ke cloud lewat rclone.',
      'Encrypted backups with restic, copied to cloud with rclone.',
    ),
    'backup.repo': ('Repositori restic', 'restic repository'),
    'backup.repoHint': (
      '/var/backups/saku atau rclone:backup/saku',
      '/var/backups/saku or rclone:backup/saku',
    ),
    'backup.paths': ('Path yang dibackup', 'Paths to back up'),
    'backup.pathsHint': (
      '/var/www /etc/nginx /home',
      '/var/www /etc/nginx /home',
    ),
    'backup.password': ('Password repositori', 'Repository password'),
    'backup.passwordHelp': (
      'Disimpan di /etc/serversaku/restic.env dengan izin 600 di VPS.',
      'Stored in /etc/serversaku/restic.env with 600 permissions on the VPS.',
    ),
    'backup.save': ('Simpan konfigurasi', 'Save configuration'),
    'backup.saved': (
      'Konfigurasi backup disimpan.',
      'Backup configuration saved.',
    ),
    'backup.init': ('Inisialisasi repo', 'Initialize repository'),
    'backup.initDone': (
      'Repositori restic siap.',
      'restic repository is ready.',
    ),
    'backup.run': ('Backup sekarang', 'Back up now'),
    'backup.running': ('Menjalankan backup…', 'Running backup…'),
    'backup.done': ('Backup selesai.', 'Backup finished.'),
    'backup.snapshots': ('Snapshot', 'Snapshots'),
    'backup.noSnapshots': ('Belum ada snapshot.', 'No snapshots yet.'),
    'backup.restore': ('Restore', 'Restore'),
    'backup.restoreTitle': ('Restore snapshot', 'Restore snapshot'),
    'backup.restoreBody': (
      'Pulihkan {id} ke folder tujuan. File yang ada bisa tertimpa.',
      'Restore {id} into a target folder. Existing files may be overwritten.',
    ),
    'backup.target': ('Folder tujuan', 'Target folder'),
    'backup.forget': ('Bersihkan snapshot lama', 'Prune old snapshots'),
    'backup.retention': (
      'Simpan 7 harian • 4 mingguan • 6 bulanan',
      'Keep 7 daily • 4 weekly • 6 monthly',
    ),
    'backup.schedule': ('Jadwal otomatis', 'Automatic schedule'),
    'backup.scheduleSub': (
      'Cron harian {time} di /etc/cron.d/serversaku-backup.',
      'Daily cron at {time} in /etc/cron.d/serversaku-backup.',
    ),
    'backup.scheduleOn': ('Aktifkan jadwal', 'Enable schedule'),
    'backup.scheduleOff': ('Matikan jadwal', 'Disable schedule'),
    'backup.scheduleSaved': (
      'Jadwal backup diperbarui.',
      'Backup schedule updated.',
    ),
    'backup.rclone': ('Remote rclone', 'rclone remote'),
    'backup.rcloneHint': ('remote:nama-folder', 'remote:folder-name'),
    'backup.copyRemote': ('Salin repo ke rclone', 'Copy repo to rclone'),
    'backup.notReady': (
      'Simpan konfigurasi backup dulu.',
      'Save the backup configuration first.',
    ),
    'backup.status': ('Status backup', 'Backup status'),
    'backup.installed': ('restic {version}', 'restic {version}'),
    'backup.missing': ('restic belum terpasang', 'restic is not installed'),
    'backup.rcloneMissing': (
      'rclone belum terpasang',
      'rclone is not installed',
    ),
    'backup.log': ('Log backup', 'Backup log'),

    // SSL otomatis
    'sslauto.title': ('SSL Otomatis', 'SSL Automation'),
    'sslauto.subtitle': (
      'Terbitkan dan perpanjang sertifikat Let\'s Encrypt lewat Certbot.',
      'Issue and renew Let\'s Encrypt certificates with Certbot.',
    ),
    'sslauto.domains': ('Domain Nginx', 'Nginx domains'),
    'sslauto.noDomains': (
      'Tidak ada server_name di konfigurasi Nginx.',
      'No server_name found in the Nginx configuration.',
    ),
    'sslauto.certified': ('HTTPS aktif', 'HTTPS active'),
    'sslauto.plain': ('Belum HTTPS', 'No HTTPS yet'),
    'sslauto.expires': ('Kedaluwarsa {date}', 'Expires {date}'),
    'sslauto.email': ('Email Let\'s Encrypt', 'Let\'s Encrypt email'),
    'sslauto.emailHelp': (
      'Dipakai untuk notifikasi kedaluwarsa. Tidak disimpan di perangkat.',
      'Used for expiry notices. Not stored on this device.',
    ),
    'sslauto.issue': ('Terbitkan sertifikat', 'Issue certificate'),
    'sslauto.issueTitle': (
      'Terbitkan SSL untuk {domain}?',
      'Issue SSL for {domain}?',
    ),
    'sslauto.issueBody': (
      'Certbot akan mengubah konfigurasi Nginx dan mengarahkan HTTP ke HTTPS.',
      'Certbot will modify the Nginx configuration and redirect HTTP to HTTPS.',
    ),
    'sslauto.issued': (
      'Sertifikat untuk {domain} siap.',
      'Certificate for {domain} is ready.',
    ),
    'sslauto.renew': ('Perpanjang semua', 'Renew all'),
    'sslauto.renewDry': ('Uji perpanjangan', 'Renewal dry run'),
    'sslauto.renewDone': ('Perpanjangan selesai.', 'Renewal finished.'),
    'sslauto.timer': ('Auto-renew timer', 'Auto-renew timer'),
    'sslauto.timerOn': ('Certbot timer aktif', 'Certbot timer active'),
    'sslauto.timerOff': ('Certbot timer tidak aktif', 'Certbot timer inactive'),
    'sslauto.certbotMissing': (
      'Certbot belum terpasang. Pasang dari App Store.',
      'Certbot is not installed. Install it from the App Store.',
    ),
    'sslauto.log': ('Log Certbot', 'Certbot log'),

    // Push alerts
    'push.title': ('Push Alert', 'Push Alerts'),
    'push.subtitle': (
      'Kirim peringatan CPU, disk, memori, dan SSL ke ntfy, Telegram, atau '
          'webhook.',
      'Send CPU, disk, memory and SSL alerts to ntfy, Telegram or a webhook.',
    ),
    'push.enabled': ('Aktifkan push alert', 'Enable push alerts'),
    'push.channel': ('Kanal', 'Channel'),
    'push.ntfy': ('ntfy', 'ntfy'),
    'push.telegram': ('Telegram', 'Telegram'),
    'push.webhook': ('Webhook', 'Webhook'),
    'push.ntfyTopic': ('Topic / URL ntfy', 'ntfy topic / URL'),
    'push.ntfyHint': (
      'https://ntfy.sh/server-saku',
      'https://ntfy.sh/server-saku',
    ),
    'push.telegramToken': ('Bot token', 'Bot token'),
    'push.telegramChat': ('Chat ID', 'Chat ID'),
    'push.webhookUrl': ('URL webhook', 'Webhook URL'),
    'push.save': ('Simpan & uji', 'Save & test'),
    'push.saved': (
      'Push alert disimpan dan diuji.',
      'Push alerts saved and tested.',
    ),
    'push.test': ('Kirim tes', 'Send test'),
    'push.testBody': (
      'Tes dari ServerSaku pada {time}.',
      'Test from ServerSaku at {time}.',
    ),
    'push.alertTitle': ('{server}: {kind}', '{server}: {kind}'),
    'push.alertBody': (
      '{value} melewati batas {limit}.',
      '{value} crossed the {limit} threshold.',
    ),
    'push.secretHelp': (
      'Token disimpan di Android Keystore, tidak pernah masuk log.',
      'Tokens are stored in the Android Keystore and never logged.',
    ),
    'push.notConfigured': (
      'Isi kanal push dulu.',
      'Configure a push channel first.',
    ),

    // Nginx wizard lanjutan
    'nginx.type': ('Jenis situs', 'Site type'),
    'nginx.typeProxy': ('Reverse proxy', 'Reverse proxy'),
    'nginx.typeStatic': ('Statis', 'Static'),
    'nginx.typePhp': ('PHP-FPM', 'PHP-FPM'),
    'nginx.phpVersion': ('Socket PHP-FPM', 'PHP-FPM socket'),
    'nginx.phpNone': (
      'Socket PHP-FPM tidak ditemukan. Pasang PHP dari App Store.',
      'No PHP-FPM socket found. Install PHP from the App Store.',
    ),
    'nginx.rootNote': (
      'Dokumen root: /var/www/{domain} (dibuat otomatis)',
      'Document root: /var/www/{domain} (created automatically)',
    ),
    'nginx.sslAuto': (
      'Pasang SSL Let\'s Encrypt otomatis',
      'Install Let\'s Encrypt SSL automatically',
    ),
    'nginx.sslAutoSub': (
      'Domain harus sudah mengarah ke IP VPS ini.',
      'The domain must already point to this VPS IP.',
    ),
    'nginx.email': (
      'Email Let\'s Encrypt (opsional)',
      'Let\'s Encrypt email (optional)',
    ),
    'nginx.sslPrompt': (
      'Pasang SSL untuk {domain}?',
      'Install SSL for {domain}?',
    ),
    'nginx.sslPromptBody': (
      'Certbot akan menerbitkan sertifikat dan mengalihkan HTTP ke HTTPS.',
      'Certbot will issue a certificate and redirect HTTP to HTTPS.',
    ),
    'nginx.sslInstall': ('Pasang SSL', 'Install SSL'),
    'nginx.sslDone': (
      'SSL untuk {domain} terpasang.',
      'SSL for {domain} is installed.',
    ),
    'nginx.sslAskEmail': (
      'Email Let\'s Encrypt (boleh kosong)',
      'Let\'s Encrypt email (optional)',
    ),
    'nginx.sslIssue': ('Terbitkan', 'Issue'),
    'nginx.sslFailed': (
      'Situs dibuat, tetapi SSL gagal: {error}',
      'Site created, but SSL failed: {error}',
    ),
    'nginx.logs': ('Lihat log situs', 'View site logs'),
    'nginx.logsTitle': ('Log {name}', 'Logs for {name}'),
    'nginx.logsEmpty': (
      'Belum ada log untuk situs ini.',
      'No logs for this site yet.',
    ),
    'nginx.logsAccess': ('Akses', 'Access'),
    'nginx.logsError': ('Error', 'Error'),
    'nginx.php': ('php', 'php'),

    // Deploy app sekali ketuk
    'deploy.title': ('Deploy App Sekali Ketuk', 'One-click App Deploy'),
    'deploy.subtitle': (
      'Pasang aplikasi siap pakai lewat Docker Compose, opsional dengan domain & SSL.',
      'Deploy ready-made apps with Docker Compose, optionally with a domain & SSL.',
    ),
    'deploy.dockerMissing': (
      'Docker belum terpasang. Pasang dari App Store lalu kembali.',
      'Docker is not installed. Install it from the App Store and come back.',
    ),
    'deploy.composeMissing': (
      'Docker Compose belum tersedia di server.',
      'Docker Compose is not available on the server.',
    ),
    'deploy.checking': ('Memeriksa Docker…', 'Checking Docker…'),
    'deploy.deploy': ('Pasang sekarang', 'Deploy now'),
    'deploy.configure': ('Konfigurasi deploy', 'Deploy configuration'),
    'deploy.domain': ('Domain (opsional)', 'Domain (optional)'),
    'deploy.domainHint': ('mis. app.domainmu.com', 'e.g. app.yourdomain.com'),
    'deploy.port': ('Port host', 'Host port'),
    'deploy.portInUse': (
      'Port tidak valid atau sedang dipakai.',
      'Invalid port or already in use.',
    ),
    'deploy.proxy': ('Reverse proxy Nginx', 'Nginx reverse proxy'),
    'deploy.proxySub': (
      'Arahkan domain ke 127.0.0.1:{port}',
      'Proxy the domain to 127.0.0.1:{port}',
    ),
    'deploy.ssl': ('Pasang SSL otomatis', 'Install SSL automatically'),
    'deploy.email': (
      'Email Let\'s Encrypt (opsional)',
      'Let\'s Encrypt email (optional)',
    ),
    'deploy.running': ('Menjalankan {name}…', 'Deploying {name}…'),
    'deploy.stepCompose': (
      'Menulis konfigurasi compose…',
      'Writing compose configuration…',
    ),
    'deploy.stepUp': (
      'Menarik image & menjalankan container…',
      'Pulling image & starting containers…',
    ),
    'deploy.stepProxy': (
      'Menambahkan reverse proxy Nginx…',
      'Adding Nginx reverse proxy…',
    ),
    'deploy.stepSsl': (
      "Menerbitkan sertifikat Let's Encrypt…",
      "Issuing Let's Encrypt certificate…",
    ),
    'deploy.done': ('{name} berhasil dipasang', '{name} deployed'),
    'deploy.access': ('Alamat akses', 'Access URL'),
    'deploy.credentials': ('Kredensial awal', 'Initial credentials'),
    'deploy.copyCred': ('Salin', 'Copy'),
    'deploy.notes': ('Catatan', 'Notes'),
    'deploy.domainRequiredProxy': (
      'Isi domain untuk memakai reverse proxy.',
      'Enter a domain to use the reverse proxy.',
    ),
    'deploy.cat.website': ('Website', 'Website'),
    'deploy.cat.tools': ('Tools', 'Tools'),
    'deploy.cat.monitoring': ('Monitoring', 'Monitoring'),
    'deploy.cat.automation': ('Otomasi', 'Automation'),
    'deploy.cat.devops': ('DevOps', 'DevOps'),
    'deploy.installedNote': (
      'Aplikasi berjalan di port localhost. Akses lewat domain Nginx atau tunnel Web Apps.',
      'The app listens on localhost. Access it via the Nginx domain or Web Apps tunnel.',
    ),
    'deploy.cat.all': ('Semua', 'All'),
    'deploy.installed': ('Terpasang', 'Installed'),
    'deploy.noInstalled': (
      'Belum ada aplikasi yang dipasang.',
      'No apps deployed yet.',
    ),
    'deploy.remove': ('Hapus aplikasi', 'Remove app'),
    'deploy.removeTitle': ('Hapus {name}?', 'Remove {name}?'),
    'deploy.removeBody': (
      'Container akan dihentikan dan file compose dihapus. Data di folder aplikasi tetap tersimpan.',
      'Containers will be stopped and the compose file removed. Data in the app folder is kept.',
    ),
    'deploy.restart': ('Restart', 'Restart'),
    'deploy.start': ('Jalankan', 'Start'),
    'deploy.logs': ('Lihat log', 'View logs'),
    'deploy.logsTitle': ('Log {name}', 'Logs for {name}'),
    'deploy.dataPath': ('Folder data & backup', 'Data & backup folder'),
    'deploy.backupNote': (
      'Folder ini bisa dicadangkan untuk backup data aplikasi.',
      'Back up this folder to save the app data.',
    ),
    'deploy.adminPassword': ('Sandi admin', 'Admin password'),
    'deploy.dbPassword': ('Sandi database', 'Database password'),
    'deploy.copied': ('Disalin.', 'Copied.'),
    'deploy.proxyFailed': (
      'Reverse proxy gagal: {error}',
      'Reverse proxy failed: {error}',
    ),
    'deploy.sslFailed': ('SSL gagal: {error}', 'SSL failed: {error}'),
    'deploy.stopped': ('Berhenti', 'Stopped'),
    'deploy.runningState': ('Berjalan', 'Running'),
    'deploy.close': ('Tutup', 'Close'),
    'deploy.redeploy': ('Deploy ulang', 'Redeploy'),

    // Cek Domain & DNS
    'dns.title': ('Cek Domain & DNS', 'Domain & DNS Check'),
    'dns.subtitle': (
      'A/AAAA/CNAME, propagasi, masa berlaku domain, SPF, DKIM, DMARC — tanpa SSH.',
      'A/AAAA/CNAME, propagation, domain expiry, SPF, DKIM, DMARC — no SSH needed.',
    ),
    'dns.domain': ('Domain', 'Domain'),
    'dns.hint': ('contoh.com', 'example.com'),
    'dns.check': ('Periksa', 'Check'),
    'dns.checking': (
      'Memeriksa DNS, RDAP, dan TLS…',
      'Checking DNS, RDAP, and TLS…',
    ),
    'dns.invalid': ('Domain tidak valid.', 'Invalid domain.'),
    'dns.records': ('Rekaman DNS', 'DNS records'),
    'dns.propagation': ('Propagasi resolver', 'Resolver propagation'),
    'dns.consistent': ('Konsisten', 'Consistent'),
    'dns.inconsistent': ('Berbeda antar resolver', 'Varies across resolvers'),
    'dns.empty': ('Tidak ada', 'None'),
    'dns.expiry': ('Masa berlaku', 'Expiry'),
    'dns.domainExpiry': ('Domain kedaluwarsa', 'Domain expiry'),
    'dns.tlsExpiry': ('Sertifikat TLS', 'TLS certificate'),
    'dns.tlsUnavailable': (
      'Tidak bisa dihubungi lewat HTTPS',
      'Could not connect over HTTPS',
    ),
    'dns.daysLeft': ('{days} hari lagi', '{days} days left'),
    'dns.expiredDays': (
      'Kedaluwarsa {days} hari lalu',
      'Expired {days} days ago',
    ),
    'dns.expiredToday': ('Kedaluwarsa hari ini', 'Expires today'),
    'dns.unknown': ('Tidak diketahui', 'Unknown'),
    'dns.registrar': ('Registrar', 'Registrar'),
    'dns.spf': ('SPF', 'SPF'),
    'dns.dkim': ('DKIM', 'DKIM'),
    'dns.dmarc': ('DMARC', 'DMARC'),
    'dns.dkimFound': ('Ditemukan: {selectors}', 'Found: {selectors}'),
    'dns.dkimNotFound': (
      'Tidak ditemukan di selector umum',
      'Not found in common selectors',
    ),
    'dns.ok': ('OK', 'OK'),
    'dns.warning': ('Perlu dicek', 'Check'),
    'dns.missing': ('Belum ada', 'Missing'),
    'dns.resolverError': ('Gagal', 'Failed'),
    'dns.latency': ('{ms} ms', '{ms} ms'),
    'dns.noSsh': (
      'Pemeriksaan berjalan langsung dari perangkat ini.',
      'This check runs directly from this device.',
    ),

    // Pengingat perpanjangan
    'renewals.title': ('Pengingat perpanjangan', 'Renewal reminders'),
    'renewals.subtitle': (
      'Catat tanggal perpanjangan VPS, domain, dan SSL. Notifikasi muncul saat mendekati jatuh tempo.',
      'Track VPS, domain, and SSL renewal dates. Get notified as due dates approach.',
    ),
    'renewals.add': ('Tambah pengingat', 'Add reminder'),
    'renewals.edit': ('Ubah pengingat', 'Edit reminder'),
    'renewals.kind': ('Jenis', 'Type'),
    'renewals.kind.vps': ('VPS', 'VPS'),
    'renewals.kind.domain': ('Domain', 'Domain'),
    'renewals.kind.ssl': ('SSL', 'SSL'),
    'renewals.name': ('Nama', 'Name'),
    'renewals.nameHint': ('mis. VPS KopiInLombok', 'e.g. KopiInLombok VPS'),
    'renewals.target': (
      'Target / catatan singkat (opsional)',
      'Target / short note (optional)',
    ),
    'renewals.targetHint': (
      'mis. kopiinlombok.my.id',
      'e.g. kopiinlombok.my.id',
    ),
    'renewals.date': ('Tanggal jatuh tempo', 'Due date'),
    'renewals.pickDate': ('Pilih tanggal', 'Choose date'),
    'renewals.remind': ('Ingatkan sebelum', 'Remind before'),
    'renewals.days': ('{days} hari', '{days} days'),
    'renewals.note': ('Catatan (opsional)', 'Note (optional)'),
    'renewals.save': ('Simpan', 'Save'),
    'renewals.deleteTitle': ('Hapus pengingat?', 'Delete reminder?'),
    'renewals.deleteBody': (
      '{name} akan dihapus dari daftar.',
      '{name} will be removed from the list.',
    ),
    'renewals.empty': (
      'Belum ada pengingat perpanjangan.',
      'No renewal reminders yet.',
    ),
    'renewals.dueToday': ('Jatuh tempo hari ini', 'Due today'),
    'renewals.expired': (
      'Kedaluwarsa {days} hari lalu',
      'Expired {days} days ago',
    ),
    'renewals.left': ('{days} hari lagi', '{days} days left'),
    'renewals.statusDue': ('Segera', 'Due soon'),
    'renewals.statusOk': ('Aman', 'OK'),
    'renewals.statusExpired': ('Kedaluwarsa', 'Expired'),
    'renewals.notifTitle': ('{name} segera jatuh tempo', '{name} is due soon'),
    'renewals.notifBody': (
      'Jatuh tempo {date}: {when}.',
      'Due {date}: {when}.',
    ),
    'renewals.notifExpiredTitle': (
      '{name} sudah kedaluwarsa',
      '{name} has expired',
    ),
    'renewals.notifExpiredBody': (
      'Berakhir {date} ({days} hari lalu).',
      'Ended {date} ({days} days ago).',
    ),
    'renewals.notifDueTodayBody': (
      'Jatuh tempo hari ini, {date}.',
      'Due today, {date}.',
    ),
    'renewals.notifHint': (
      'Notifikasi muncul sekali sehari saat masa pengingat tiba (tidak saat jam tenang).',
      'A notification is sent once a day once a reminder comes due (not during quiet hours).',
    ),

    // Setelan domain
    'settings.group.domain': ('Domain & perpanjangan', 'Domains & renewals'),
    'settings.dnsCheck': ('Cek Domain & DNS', 'Domain & DNS check'),
    'settings.dnsCheckSub': (
      'A/AAAA/CNAME, propagasi, SPF/DKIM/DMARC, domain kedaluwarsa.',
      'A/AAAA/CNAME, propagation, SPF/DKIM/DMARC, domain expiry.',
    ),
    'settings.renewals': ('Pengingat perpanjangan', 'Renewal reminders'),
    'settings.renewalsSub': (
      'VPS, domain, dan SSL — lengkap dengan notifikasi.',
      'VPS, domain, and SSL — with notifications.',
    ),
    'settings.deploy': ('Deploy App Sekali Ketuk', 'One-click App Deploy'),
    'settings.deploySub': (
      'Pasang aplikasi Docker siap pakai dengan domain & SSL.',
      'Deploy ready-made Docker apps with domain & SSL.',
    ),

    // Pintasan papan ketik & aksesibilitas
    'shortcuts.title': ('Pintasan papan ketik', 'Keyboard shortcuts'),
    'shortcuts.subtitle': (
      'Dipakai saat papan ketik eksternal terhubung.',
      'Available when an external keyboard is connected.',
    ),
    'shortcuts.help': ('Buka daftar pintasan', 'Show shortcut list'),
    'shortcuts.escape': (
      'Tutup dialog / lepas fokus',
      'Close dialog / clear focus',
    ),

    // Master-detail tablet
    'multi.selectHint': (
      'Pilih server untuk melihat metrik dan riwayatnya.',
      'Pick a server to see its metrics and history.',
    ),
    'multi.detail': ('Detail server', 'Server detail'),
    'svc.selectHint': (
      'Pilih layanan untuk melihat detail dan log.',
      'Pick a service to see details and logs.',
    ),
    'svc.logs': ('Log layanan', 'Service logs'),
    'svc.refreshLogs': ('Muat ulang log', 'Reload logs'),

    // Peta arsitektur
    'topo.title': ('Peta Arsitektur', 'Architecture Map'),
    'topo.subtitle': (
      'Alur Internet → Domain → Nginx → Situs → Upstream → Database.',
      'Flow Internet → Domain → Nginx → Site → Upstream → Database.',
    ),
    'topo.loading': ('Memetakan server dari SSH…', 'Mapping server over SSH…'),
    'topo.hint': (
      'Cubit untuk zoom, geser untuk pan, ketuk node untuk detail.',
      'Pinch to zoom, drag to pan, tap a node for details.',
    ),
    'topo.resetZoom': ('Reset zoom', 'Reset zoom'),
    'topo.export': ('Ekspor', 'Export'),
    'topo.exported': ('Peta disimpan: {path}', 'Map saved: {path}'),
    'topo.exportFailed': ('Gagal ekspor: {error}', 'Export failed: {error}'),
    'topo.errorTitle': ('Peta belum bisa dimuat', 'Map could not be loaded'),
    'topo.emptyTitle': (
      'Belum ada komponen terdeteksi',
      'No components detected yet',
    ),
    'topo.emptyBody': (
      'Sambungkan ke server lalu muat ulang untuk memetakan domain, Nginx, dan container.',
      'Connect to a server and refresh to map domains, Nginx, and containers.',
    ),
    'topo.facts': ('Detail', 'Details'),
    'topo.actions': ('Aksi cepat', 'Quick actions'),
    'topo.nodeHint': ('Ketuk untuk detail', 'Tap for details'),
    'topo.layer.internet': ('Internet', 'Internet'),
    'topo.layer.domain': ('Domain', 'Domain'),
    'topo.layer.proxy': ('Proxy', 'Proxy'),
    'topo.layer.site': ('Situs', 'Site'),
    'topo.layer.upstream': ('Upstream', 'Upstream'),
    'topo.layer.database': ('Database', 'Database'),
    'topo.status.active': ('Aktif', 'Active'),
    'topo.status.disabled': ('Nonaktif', 'Disabled'),
    'topo.status.running': ('Berjalan', 'Running'),
    'topo.status.stopped': ('Berhenti', 'Stopped'),
    'topo.action.nginx': ('Buka Nginx', 'Open Nginx'),
    'topo.action.docker': ('Buka Docker', 'Open Docker'),
    'topo.action.webApps': ('Buka Web App', 'Open Web Apps'),
    'topo.action.domain': ('Cek Domain & DNS', 'Check Domain & DNS'),
    'topo.action.services': ('Buka Layanan', 'Open Services'),
    'topo.mode.web': ('Web stack', 'Web stack'),
    'topo.mode.all': ('Semua layanan', 'All services'),
    'topo.audit': ('Audit', 'Audit'),
    'topo.blueprint': ('Blueprint', 'Blueprint'),
    'topo.parity': ('Paritas', 'Parity'),
    'topo.cached': ('data cache', 'cached data'),
    'topo.lastScan': ('Terakhir dipindai {time}', 'Last scanned {time}'),
    'topo.partialData': (
      'Sebagian data gagal dimuat',
      'Some data failed to load',
    ),
    'topo.liveFailed': (
      'Pemindaian langsung gagal, menampilkan cache',
      'Live scan failed, showing cache',
    ),
    'topo.highlight': ('Sorot dampak', 'Highlight impact'),
    'topo.aiNode': ('Tanya AI node ini', 'Ask AI about this node'),
    'topo.aiMap': ('Tanya AI tentang peta', 'Ask AI about the map'),
    'topo.highlightCount': (
      '{count} node terdampak bila node ini mati',
      '{count} nodes affected if this node goes down',
    ),
    'topo.clearHighlight': ('Bersihkan', 'Clear'),
    'topo.fit': ('Paskan layar', 'Fit screen'),
    'topo.exportPng': ('Ekspor PNG', 'Export PNG'),
    'topo.exportHtml': ('Ekspor HTML interaktif', 'Export interactive HTML'),
    'topo.aiOpen': ('Tanya AI', 'Ask AI'),
    'topo.aiPrompt.explain': (
      'Jelaskan arsitektur ini ke klien dengan bahasa sederhana.',
      'Explain this architecture to a client in plain language.',
    ),
    'topo.aiPrompt.spof': (
      'Cari titik tunggal kegagalan dan risiko keamanan di peta ini.',
      'Find single points of failure and security risks in this map.',
    ),
    'topo.aiPrompt.improve': (
      'Apa yang perlu diperbaiki dari arsitektur ini? Beri urutan prioritas.',
      'What should be improved in this architecture? Prioritize the fixes.',
    ),
    'topo.aiPrompt.custom': ('Pertanyaan sendiri…', 'Custom question…'),
    'topo.aiPrompt.customHint': (
      'Tulis pertanyaan tentang peta arsitektur…',
      'Write a question about the architecture map…',
    ),
    'topo.aiPrompt.node': (
      'Jelaskan node {node} dan dampaknya bila mati.',
      'Explain node {node} and its impact if it goes down.',
    ),
    'topo.auditSummary': (
      'Audit: {critical} kritis • {warning} peringatan',
      'Audit: {critical} critical • {warning} warnings',
    ),
    'topo.blueprintSummary': (
      'Blueprint: {matched} cocok • {missing} hilang • {mismatch} beda • '
          '{unexpected} tak terduga',
      'Blueprint: {matched} matched • {missing} missing • {mismatch} mismatch • '
          '{unexpected} unexpected',
    ),
    'topo.status.exposed': ('Terekspos', 'Exposed'),
    'topo.all.layer.internet': ('Internet', 'Internet'),
    'topo.all.layer.domain': ('Host & Domain', 'Host & Domain'),
    'topo.all.layer.proxy': ('Web server', 'Web server'),
    'topo.all.layer.site': ('Port & Proses', 'Ports & Processes'),
    'topo.all.layer.upstream': (
      'Container & Upstream',
      'Containers & Upstream',
    ),
    'topo.all.layer.database': ('Database', 'Database'),
    'topo.html.title': ('Ekspor HTML interaktif', 'Export interactive HTML'),
    'topo.html.subtitle': (
      'Satu file mandiri yang bisa dibuka offline dan dibagikan ke klien.',
      'A single self-contained file that opens offline and can be shared.',
    ),
    'topo.html.includeTech': (
      'Sertakan detail teknis',
      'Include technical details',
    ),
    'topo.html.includeTechSub': (
      'Port, path, socket, target proxy, unit, dan proses.',
      'Ports, paths, sockets, proxy targets, units, and processes.',
    ),
    'topo.html.includeAddress': (
      'Sertakan alamat server',
      'Include server address',
    ),
    'topo.html.includeAddressSub': (
      'IP/host dan kredensial koneksi tampil di laporan.',
      'IP/host and connection credentials appear in the report.',
    ),
    'topo.html.export': ('Buat file HTML', 'Generate HTML file'),
    'topo.html.exported': (
      'Peta HTML disimpan: {path}',
      'HTML map saved: {path}',
    ),
    'topo.html.search': ('Cari node…', 'Search nodes…'),
    'topo.html.fit': ('Paskan layar', 'Fit screen'),
    'topo.html.hint': (
      'Ketuk node untuk melihat detail. Geser untuk pan, cubit/scroll untuk zoom.',
      'Tap a node for details. Drag to pan, pinch/scroll to zoom.',
    ),
    'topo.html.footer': (
      'Dibuat oleh ServerSaku • data diambil saat ekspor.',
      'Generated by ServerSaku • data captured at export time.',
    ),

    // Blueprint arsitektur
    'bp.title': ('Blueprint Arsitektur', 'Architecture Blueprint'),
    'bp.subtitle': (
      'Tentukan arsitektur yang diharapkan, lalu bandingkan dengan kondisi nyata di peta.',
      'Define the expected architecture, then compare it with the real map.',
    ),
    'bp.saved': ('Blueprint tersimpan.', 'Blueprint saved.'),
    'bp.edit': ('Edit blueprint', 'Edit blueprint'),
    'bp.delete': ('Hapus blueprint', 'Delete blueprint'),
    'bp.deleteTitle': ('Hapus blueprint?', 'Delete blueprint?'),
    'bp.deleteBody': (
      'Blueprint untuk server ini akan dihapus. Peta tidak berubah.',
      'The blueprint for this server will be deleted. The map is unchanged.',
    ),
    'bp.showCompare': ('Bandingkan dengan peta', 'Compare with map'),
    'bp.hideCompare': ('Sembunyikan perbandingan', 'Hide comparison'),
    'bp.replaceTitle': ('Ganti blueprint?', 'Replace blueprint?'),
    'bp.replaceBody': (
      'Node dan relasi saat ini akan diganti.',
      'Current nodes and relations will be replaced.',
    ),
    'bp.replace': ('Ganti', 'Replace'),
    'bp.fromMap': ('Ambil dari peta saat ini', 'Take from current map'),
    'bp.fromMapName': ('Dari peta saat ini', 'From current map'),
    'bp.templates': ('Mulai dari template', 'Start from a template'),
    'bp.tpl.proxyAppDb': (
      'Reverse proxy + App + Database',
      'Reverse proxy + App + Database',
    ),
    'bp.tpl.phpSite': ('Situs PHP + Database', 'PHP site + Database'),
    'bp.tpl.dockerStack': (
      'Docker stack + Database',
      'Docker stack + Database',
    ),
    'bp.tpl.staticSite': ('Situs statis', 'Static site'),
    'bp.nodes': ('Node diharapkan ({count})', 'Expected nodes ({count})'),
    'bp.addNode': ('Tambah node', 'Add node'),
    'bp.editNode': ('Edit node', 'Edit node'),
    'bp.emptyNodes': (
      'Belum ada node. Tambah manual atau pilih template.',
      'No nodes yet. Add manually or pick a template.',
    ),
    'bp.edges': ('Relasi diharapkan ({count})', 'Expected relations ({count})'),
    'bp.addEdge': ('Tambah relasi', 'Add relation'),
    'bp.emptyEdges': (
      'Belum ada relasi. Relasi dicek sebagai jalur antar node.',
      'No relations yet. Relations are checked as paths between nodes.',
    ),
    'bp.required': ('Wajib', 'Required'),
    'bp.optional': ('Opsional', 'Optional'),
    'bp.expected': ('Diharapkan', 'Expected'),
    'bp.nodeLabel': ('Nama node', 'Node name'),
    'bp.layer': ('Lapisan', 'Layer'),
    'bp.kind': ('Jenis node', 'Node kind'),
    'bp.kindAny': ('Apa saja', 'Any'),
    'bp.domain': ('Domain (opsional)', 'Domain (optional)'),
    'bp.contains': ('Mengandung teks (opsional)', 'Contains text (optional)'),
    'bp.requiredHint': (
      'Node wajib dihitung sebagai temuan bila hilang.',
      'Required nodes count as findings when missing.',
    ),
    'bp.edgeFrom': ('Dari node', 'From node'),
    'bp.edgeTo': ('Ke node', 'To node'),
    'bp.ruleDomain': ('domain', 'domain'),
    'bp.ruleKind': ('jenis', 'kind'),
    'bp.ruleContains': ('mengandung', 'contains'),
    'bp.ruleLayer': ('lapisan', 'layer'),
    'bp.kind.internet': ('Internet', 'Internet'),
    'bp.kind.domain': ('Domain', 'Domain'),
    'bp.kind.host': ('Host', 'Host'),
    'bp.kind.nginx': ('Web server', 'Web server'),
    'bp.kind.site': ('Situs', 'Site'),
    'bp.kind.upstream': ('Upstream', 'Upstream'),
    'bp.kind.service': ('Layanan', 'Service'),
    'bp.kind.container': ('Container', 'Container'),
    'bp.kind.database': ('Database', 'Database'),

    // Paritas server
    'parity.title': ('Paritas Server', 'Server Parity'),
    'parity.subtitle': (
      'Bandingkan peta arsitektur dua server: apa yang sama, berubah, atau hanya ada di satu sisi.',
      'Compare two server maps: what is the same, changed, or on one side only.',
    ),
    'parity.left': ('Server acuan', 'Reference server'),
    'parity.chooseServer': (
      'Pilih server pembanding',
      'Pick server to compare',
    ),
    'parity.noServers': (
      'Belum ada profil server lain. Tambahkan server di pengaturan dulu.',
      'No other server profiles yet. Add a server in settings first.',
    ),
    'parity.compare': ('Bandingkan', 'Compare'),
    'parity.loading': ('Memuat peta server…', 'Loading server map…'),
    'parity.swap': ('Tukar sisi', 'Swap sides'),
    'parity.error': (
      'Gagal memuat server pembanding',
      'Failed to load the other server',
    ),
    'parity.cacheNote': (
      'Live gagal, memakai cache peta terakhir',
      'Live failed, using the last cached map',
    ),
    'parity.cached': ('data cache', 'cached data'),
    'parity.all': ('Semua', 'All'),
    'parity.status.same': ('Sama', 'Same'),
    'parity.status.changed': ('Beda', 'Changed'),
    'parity.status.onlyLeft': ('Hanya kiri', 'Left only'),
    'parity.status.onlyRight': ('Hanya kanan', 'Right only'),
    'parity.noDiff': (
      'Tidak ada perbedaan terdeteksi',
      'No differences detected',
    ),
    'parity.noDiffBody': (
      'Kedua server punya komponen arsitektur yang sama.',
      'Both servers have the same architecture components.',
    ),
    'parity.field.jenis': ('Jenis', 'Kind'),
    'parity.field.lapisan': ('Lapisan', 'Layer'),
    'parity.field.status': ('Status', 'Status'),
    'parity.field.Domain': ('Domain', 'Domain'),
    'parity.field.Image': ('Image', 'Image'),
    'parity.field.Port': ('Port', 'Port'),
    'parity.field.Proxy': ('Proxy', 'Proxy'),
    'parity.field.Root': ('Root', 'Root'),
    'parity.field.FastCGI': ('FastCGI', 'FastCGI'),
    'parity.field.Target': ('Target', 'Target'),
    'parity.field.Alamat': ('Alamat', 'Address'),
    'parity.field.Socket': ('Socket', 'Socket'),
    'parity.field.Unit': ('Unit', 'Unit'),
    'parity.field.Bind': ('Bind', 'Bind'),
    'parity.field.Akses': ('Akses', 'Access'),
    'parity.field.Proses': ('Proses', 'Process'),
    'parity.field.Project': ('Project', 'Project'),

    // Audit keandalan
    'audit.title': ('Audit Keandalan', 'Reliability Audit'),
    'audit.subtitle': (
      'Temuan statis dari peta saat ini, tanpa mengubah server.',
      'Static findings from the current map, without changing the server.',
    ),
    'audit.empty': (
      'Tidak ada temuan. Arsitektur terlihat sehat.',
      'No findings. The architecture looks healthy.',
    ),
    'audit.severity.critical': ('Kritis', 'Critical'),
    'audit.severity.warning': ('Peringatan', 'Warning'),
    'audit.severity.info': ('Info', 'Info'),
    'audit.singleProxy': (
      '{proxy} menopang {count} situs sekaligus.',
      '{proxy} serves {count} sites at once.',
    ),
    'audit.containerStopped': (
      'Container {name} berhenti.',
      'Container {name} is stopped.',
    ),
    'audit.containerUnhealthy': (
      'Container {name} tidak sehat (unhealthy).',
      'Container {name} is unhealthy.',
    ),
    'audit.dbShared': (
      'Database {db} dipakai {count} aplikasi sekaligus.',
      'Database {db} is shared by {count} apps.',
    ),
    'audit.publicPort': (
      'Port sensitif {port} ({process}) terbuka ke publik.',
      'Sensitive port {port} ({process}) is publicly exposed.',
    ),
    'audit.proxyTargetDown': (
      'Situs {site} meneruskan ke port {port}, tetapi tidak ada yang mendengarkan.',
      'Site {site} proxies to port {port}, but nothing is listening.',
    ),
    'audit.upstreamOrphan': (
      'Upstream {name} tidak punya konsumen.',
      'Upstream {name} has no consumer.',
    ),
    'audit.siteNoUpstream': (
      'Situs {site} tidak punya jalur keluar.',
      'Site {site} has no outgoing path.',
    ),
    'audit.proxyNotMapped': (
      'Ada web server terpasang, tetapi belum terpetakan. Muat ulang peta.',
      'A web server is installed but not mapped. Refresh the map.',
    ),

    // Tentang
    'about.support': ('Dukung pengembangan', 'Support development'),
    'about.supportSub': (
      'Pilih cara dukungan: Saweria atau QRIS. Terima kasih!',
      'Choose how to support: Saweria or QRIS. Thank you!',
    ),
    'about.saweriaTitle': ('Donasi via Saweria', 'Donate via Saweria'),
    'about.saweriaSub': (
      'Buka halaman saweria.co/serversaku di browser.',
      'Open saweria.co/serversaku in your browser.',
    ),
    'about.saweriaFailed': (
      'Tidak bisa membuka halaman Saweria.',
      'Could not open the Saweria page.',
    ),
    'about.or': ('atau', 'or'),
    'about.qrisSub': (
      'Scan QRIS berikut untuk memberi dukungan. Terima kasih!',
      'Scan the QRIS below to support. Thank you!',
    ),
    // AI Ops
    'aiops.title': ('AI Ops', 'AI Ops'),
    'aiops.subtitle': (
      'Kendalikan MCP, agen, skill, dan pemakaian model langsung dari VPS.',
      'Control MCP, agents, skills, and model usage directly on your VPS.',
    ),
    'aiops.opsSub': (
      'MCP, supervisi agen, biaya AI, skill, dan tugas terjadwal.',
      'MCP, agent supervision, AI cost, skills, and scheduled tasks.',
    ),
    'aiops.edit': ('Ubah', 'Edit'),
    'aiops.mcp.title': ('MCP Manager', 'MCP Manager'),
    'aiops.mcp.sub': (
      'Kelola server MCP untuk OpenCode dan Hermes.',
      'Manage MCP servers for OpenCode and Hermes.',
    ),
    'aiops.client.title': ('MCP Client', 'MCP Client'),
    'aiops.client.sub': (
      'Cek alat dan panggil tool server MCP remote.',
      'Inspect tools and call remote MCP server tools.',
    ),
    'aiops.agents.title': ('Supervisi Agen', 'Agent Supervision'),
    'aiops.agents.sub': (
      'Lihat sesi dan proses agen yang berjalan.',
      'View running agent sessions and processes.',
    ),
    'aiops.usage.title': ('Pemakaian & Biaya AI', 'AI Usage & Cost'),
    'aiops.usage.sub': (
      'Estimasi token dan biaya per model dan agen.',
      'Estimated tokens and cost per model and agent.',
    ),
    'aiops.skills.title': ('Skill & AGENTS.md', 'Skills & AGENTS.md'),
    'aiops.skills.sub': (
      'Kelola skill agen dan instruksi persisten.',
      'Manage agent skills and persistent instructions.',
    ),
    'aiops.tasks.title': ('Tugas Agen Terjadwal', 'Scheduled Agent Tasks'),
    'aiops.tasks.sub': (
      'Jadwalkan prompt agen lewat cron VPS.',
      'Schedule agent prompts via VPS cron.',
    ),

    // MCP Manager
    'aiops.mcp.loading': (
      'Membaca konfigurasi MCP…',
      'Reading MCP configuration…',
    ),
    'aiops.mcp.empty': (
      'Belum ada server MCP terkonfigurasi.',
      'No MCP servers configured yet.',
    ),
    'aiops.mcp.emptyBody': (
      'Tambahkan server lokal (stdio) atau remote (HTTP) untuk OpenCode/Hermes.',
      'Add a local (stdio) or remote (HTTP) server for OpenCode/Hermes.',
    ),
    'aiops.mcp.add': ('Tambah server', 'Add server'),
    'aiops.mcp.editTitle': ('Ubah server MCP', 'Edit MCP server'),
    'aiops.mcp.addTitle': ('Tambah server MCP', 'Add MCP server'),
    'aiops.mcp.source': ('Sumber config', 'Config source'),
    'aiops.mcp.transport': ('Transport', 'Transport'),
    'aiops.mcp.local': ('Lokal (stdio)', 'Local (stdio)'),
    'aiops.mcp.remote': ('Remote (HTTP)', 'Remote (HTTP)'),
    'aiops.mcp.name': ('Nama server', 'Server name'),
    'aiops.mcp.command': ('Perintah', 'Command'),
    'aiops.mcp.args': ('Argumen', 'Arguments'),
    'aiops.mcp.argsHint': ('pisahkan dengan spasi', 'space separated'),
    'aiops.mcp.env': (
      'Environment (KEY=VALUE per baris)',
      'Environment (KEY=VALUE per line)',
    ),
    'aiops.mcp.url': ('URL endpoint MCP', 'MCP endpoint URL'),
    'aiops.mcp.headers': (
      'Header (Nama: Nilai per baris)',
      'Headers (Name: Value per line)',
    ),
    'aiops.mcp.filters': ('Filter alat (opsional)', 'Tool filters (optional)'),
    'aiops.mcp.include': (
      'Hanya izinkan (pisahkan koma)',
      'Allow only (comma separated)',
    ),
    'aiops.mcp.exclude': (
      'Kecualikan (pisahkan koma)',
      'Exclude (comma separated)',
    ),
    'aiops.mcp.enabled': ('Aktifkan server', 'Enable server'),
    'aiops.mcp.requiredName': (
      'Nama server wajib diisi.',
      'Server name is required.',
    ),
    'aiops.mcp.requiredCmd': (
      'Perintah atau URL wajib diisi.',
      'Command or URL is required.',
    ),
    'aiops.mcp.deleteTitle': ('Hapus server MCP?', 'Delete MCP server?'),
    'aiops.mcp.invalidEnv': (
      'Baris environment tidak valid: {line}',
      'Invalid environment line: {line}',
    ),
    'aiops.mcp.invalidHeader': (
      'Baris header tidak valid: {line}',
      'Invalid header line: {line}',
    ),
    'aiops.mcp.deleteBody': (
      '"{name}" akan dihapus dari konfigurasi {source}. Backup .serversaku.bak dibuat.',
      '"{name}" will be removed from {source} config. A .serversaku.bak backup is created.',
    ),
    'aiops.mcp.note': (
      'Perubahan menulis ulang file config; komentar JSONC bisa hilang.',
      'Changes rewrite the config file; JSONC comments may be lost.',
    ),
    'aiops.mcp.localBadge': ('lokal', 'local'),
    'aiops.mcp.remoteBadge': ('remote', 'remote'),

    // MCP Client
    'aiops.client.pick': (
      'Pilih server MCP remote',
      'Choose a remote MCP server',
    ),
    'aiops.client.noneTitle': (
      'Belum ada server remote',
      'No remote servers yet',
    ),
    'aiops.client.noneBody': (
      'Tambahkan server MCP remote di MCP Manager terlebih dahulu.',
      'Add a remote MCP server in MCP Manager first.',
    ),
    'aiops.client.localOnly': (
      'Server lokal (stdio) berjalan di VPS. Panggil tool-nya lewat agen OpenCode/Hermes.',
      'Local (stdio) servers run on the VPS. Call their tools through the OpenCode/Hermes agent.',
    ),
    'aiops.client.load': ('Muat alat', 'Load tools'),
    'aiops.client.tools': ('{count} alat', '{count} tools'),
    'aiops.client.noTools': (
      'Server tidak menunjukan alat.',
      'Server exposed no tools.',
    ),
    'aiops.client.toolsTitle': ('Daftar alat', 'Tools'),
    'aiops.client.call': ('Panggil tool', 'Call tool'),
    'aiops.client.callTitle': ('Panggil {name}', 'Call {name}'),
    'aiops.client.args': ('Argumen JSON', 'JSON arguments'),
    'aiops.client.invalidJson': (
      'Argumen harus objek JSON yang valid.',
      'Arguments must be a valid JSON object.',
    ),
    'aiops.client.notConnected': (
      'Klien belum terhubung. Muat alat terlebih dahulu.',
      'Client is not connected. Load tools first.',
    ),
    'aiops.client.result': ('Hasil', 'Result'),
    'aiops.client.connecting': ('Menghubungkan ke MCP…', 'Connecting to MCP…'),
    'aiops.client.error': ('Gagal MCP: {error}', 'MCP failed: {error}'),
    'aiops.client.directNote': (
      'Koneksi langsung dari perangkat; server harus bisa diakses publik.',
      'Connects directly from the device; the server must be publicly reachable.',
    ),
    'aiops.client.schema': ('Skema input', 'Input schema'),

    // Agent supervision
    'aiops.agents.loading': ('Memuat agen…', 'Loading agents…'),
    'aiops.agents.sessions': ('Sesi OpenCode', 'OpenCode sessions'),
    'aiops.agents.processes': ('Proses berjalan', 'Running processes'),
    'aiops.agents.noSessions': (
      'Tidak ada sesi OpenCode.',
      'No OpenCode sessions.',
    ),
    'aiops.agents.noProcesses': (
      'Tidak ada proses agen yang berjalan.',
      'No agent processes running.',
    ),
    'aiops.agents.interrupt': ('Hentikan', 'Interrupt'),
    'aiops.agents.interruptDone': ('Sesi dihentikan.', 'Session interrupted.'),
    'aiops.agents.interruptTitle': ('Hentikan sesi?', 'Interrupt session?'),
    'aiops.agents.deleteTitle': ('Hapus sesi?', 'Delete session?'),
    'aiops.agents.deleteBody': (
      'Sesi "{title}" akan dihapus dari OpenCode.',
      'Session "{title}" will be deleted from OpenCode.',
    ),
    'aiops.agents.deleteDone': ('Sesi dihapus.', 'Session deleted.'),
    'aiops.agents.kill': ('Matikan proses', 'Kill process'),
    'aiops.agents.killTitle': ('Matikan proses {pid}?', 'Kill process {pid}?'),
    'aiops.agents.killBody': (
      'Proses agen akan dihentikan paksa (SIGKILL).',
      'The agent process will be force-stopped (SIGKILL).',
    ),
    'aiops.agents.killDone': ('Proses dihentikan.', 'Process stopped.'),
    'aiops.agents.child': ('subagen', 'subagent'),
    'aiops.agents.updated': ('diperbarui {ago}', 'updated {ago}'),
    'aiops.agents.sessError': (
      'Sesi OpenCode: {error}',
      'OpenCode sessions: {error}',
    ),
    'aiops.agents.procError': ('Proses: {error}', 'Processes: {error}'),
    'aiops.agents.cpu': ('CPU {value}%', 'CPU {value}%'),
    'aiops.agents.mem': ('MEM {value}%', 'MEM {value}%'),
    'aiops.agents.hermesHint': (
      'Hermes berjalan sebagai proses; kelola sesi lewat CLI Hermes.',
      'Hermes runs as a process; manage sessions through the Hermes CLI.',
    ),
    'aiops.ago.sec': ('{n} dtk lalu', '{n}s ago'),
    'aiops.ago.min': ('{n} mnt lalu', '{n}m ago'),
    'aiops.ago.hour': ('{n} jam lalu', '{n}h ago'),
    'aiops.ago.day': ('{n} hari lalu', '{n}d ago'),

    // AI usage
    'aiops.usage.loading': ('Memuat pemakaian…', 'Loading usage…'),
    'aiops.usage.today': ('Hari ini', 'Today'),
    'aiops.usage.week': ('7 hari', '7 days'),
    'aiops.usage.month': ('30 hari', '30 days'),
    'aiops.usage.all': ('Semua', 'All'),
    'aiops.usage.cost': ('Estimasi biaya', 'Estimated cost'),
    'aiops.usage.calls': ('Panggilan', 'Calls'),
    'aiops.usage.tokens': ('Total token', 'Total tokens'),
    'aiops.usage.inOut': (
      '{input} masuk · {output} keluar',
      '{input} in · {output} out',
    ),
    'aiops.usage.byModel': ('Per model', 'By model'),
    'aiops.usage.byAgent': ('Per agen', 'By agent'),
    'aiops.usage.daily': ('7 hari terakhir', 'Last 7 days'),
    'aiops.usage.recent': ('Riwayat terbaru', 'Recent history'),
    'aiops.usage.empty': (
      'Belum ada pemakaian tercatat.',
      'No usage recorded yet.',
    ),
    'aiops.usage.emptyBody': (
      'Pemakaian akan tercatat otomatis setelah kamu memakai chat AI.',
      'Usage is recorded automatically after you use AI chat.',
    ),
    'aiops.usage.clear': ('Hapus riwayat', 'Clear history'),
    'aiops.usage.clearTitle': (
      'Hapus semua riwayat pemakaian?',
      'Clear all usage history?',
    ),
    'aiops.usage.clearBody': (
      'Data pemakaian lokal di perangkat ini akan dihapus.',
      'Local usage data on this device will be removed.',
    ),
    'aiops.usage.cleared': (
      'Riwayat pemakaian dihapus.',
      'Usage history cleared.',
    ),
    'aiops.usage.note': (
      'Token diperkirakan dari panjang teks; biaya memakai tarif referensi dan bisa berbeda dari tagihan provider.',
      'Tokens are estimated from text length; cost uses reference rates and may differ from provider billing.',
    ),
    'aiops.usage.modelUnknown': ('Model tidak dikenal', 'Unknown model'),

    // Skills & docs
    'aiops.skills.loading': (
      'Memuat skill & dokumen…',
      'Loading skills & docs…',
    ),
    'aiops.skills.tabSkills': ('Skills', 'Skills'),
    'aiops.skills.tabDocs': ('AGENTS.md', 'AGENTS.md'),
    'aiops.skills.add': ('Skill baru', 'New skill'),
    'aiops.skills.empty': ('Belum ada skill agen.', 'No agent skills yet.'),
    'aiops.skills.emptyBody': (
      'Skill adalah folder berisi SKILL.md yang dimuat agen saat dibutuhkan.',
      'A skill is a folder with SKILL.md that the agent loads when needed.',
    ),
    'aiops.skills.skillName': ('Nama skill', 'Skill name'),
    'aiops.skills.skillDesc': ('Deskripsi singkat', 'Short description'),
    'aiops.skills.skillBody': (
      'Isi instruksi (Markdown)',
      'Instructions (Markdown)',
    ),
    'aiops.skills.defaultBody': (
      '## Langkah\n\n1. Jelaskan kapan skill ini dipakai.\n',
      '## Steps\n\n1. Explain when this skill should be used.\n',
    ),
    'aiops.skills.agent': ('Agen', 'Agent'),
    'aiops.skills.requiredName': (
      'Nama skill wajib diisi.',
      'Skill name is required.',
    ),
    'aiops.skills.created': ('Skill dibuat: {path}', 'Skill created: {path}'),
    'aiops.skills.viewTitle': ('Detail skill', 'Skill details'),
    'aiops.skills.editTitle': ('Ubah skill', 'Edit skill'),
    'aiops.skills.deleteTitle': (
      'Hapus skill "{name}"?',
      'Delete skill "{name}"?',
    ),
    'aiops.skills.deleteBody': (
      'Folder skill beserta file pendukungnya akan dihapus permanen.',
      'The skill folder and its supporting files will be permanently deleted.',
    ),
    'aiops.skills.deleted': ('Skill dihapus.', 'Skill deleted.'),
    'aiops.skills.docsEmpty': (
      'Belum ada dokumen instruksi.',
      'No instruction docs found.',
    ),
    'aiops.skills.exists': ('tersimpan', 'saved'),
    'aiops.skills.missing': ('belum ada', 'missing'),
    'aiops.skills.editDoc': ('Ubah dokumen', 'Edit document'),
    'aiops.skills.docHint': (
      'Contoh: perintah build, arsitektur, aturan kode…',
      'Example: build commands, architecture, code conventions…',
    ),
    'aiops.skills.saveDoc': ('Simpan dokumen', 'Save document'),
    'aiops.skills.savedDoc': ('Dokumen tersimpan.', 'Document saved.'),
    'aiops.skills.path': ('Path', 'Path'),

    // Scheduled agent tasks
    'aiops.tasks.loading': ('Memuat tugas…', 'Loading tasks…'),
    'aiops.tasks.add': ('Tugas baru', 'New task'),
    'aiops.tasks.editTitle': ('Ubah tugas', 'Edit task'),
    'aiops.tasks.addTitle': ('Tugas agen baru', 'New agent task'),
    'aiops.tasks.empty': (
      'Belum ada tugas terjadwal.',
      'No scheduled tasks yet.',
    ),
    'aiops.tasks.emptyBody': (
      'Jalankan prompt agen secara berkala lewat cron di VPS.',
      'Run an agent prompt on a schedule via cron on the VPS.',
    ),
    'aiops.tasks.name': ('Nama tugas', 'Task name'),
    'aiops.tasks.prompt': ('Prompt agen', 'Agent prompt'),
    'aiops.tasks.model': ('Model (opsional)', 'Model (optional)'),
    'aiops.tasks.modelHint': ('mis. provider/model', 'e.g. provider/model'),
    'aiops.tasks.schedule': ('Jadwal', 'Schedule'),
    'aiops.tasks.daily': ('Harian', 'Daily'),
    'aiops.tasks.hourly': ('Tiap jam', 'Hourly'),
    'aiops.tasks.weekly': ('Mingguan', 'Weekly'),
    'aiops.tasks.custom': ('Cron', 'Cron'),
    'aiops.tasks.time': ('Jam', 'Time'),
    'aiops.tasks.minute': ('Menit (0-59)', 'Minute (0-59)'),
    'aiops.tasks.weekday': ('Hari', 'Day'),
    'aiops.tasks.cronField': (
      'Ekspresi cron (5 kolom)',
      'Cron expression (5 fields)',
    ),
    'aiops.tasks.requiredName': (
      'Nama tugas wajib diisi.',
      'Task name is required.',
    ),
    'aiops.tasks.requiredPrompt': (
      'Prompt wajib diisi.',
      'Prompt is required.',
    ),
    'aiops.tasks.invalidCron': (
      'Cron tidak valid: {error}',
      'Invalid cron: {error}',
    ),
    'aiops.tasks.saved': ('Tugas disimpan.', 'Task saved.'),
    'aiops.tasks.savedSync': (
      'Tugas disimpan & {count} tugas tersinkron ke cron.',
      'Task saved & {count} tasks synced to cron.',
    ),
    'aiops.tasks.syncFail': (
      'Tugas disimpan, tapi sinkron cron gagal: {error}',
      'Task saved, but cron sync failed: {error}',
    ),
    'aiops.tasks.synced': (
      '{count} tugas tersinkron ke crontab.',
      '{count} tasks synced to crontab.',
    ),
    'aiops.tasks.sync': ('Sinkron cron', 'Sync cron'),
    'aiops.tasks.runNow': ('Jalankan sekarang', 'Run now'),
    'aiops.tasks.runStarted': (
      'Tugas dijalankan di VPS.',
      'Task started on the VPS.',
    ),
    'aiops.tasks.log': ('Lihat log', 'View log'),
    'aiops.tasks.logTitle': ('Log tugas', 'Task log'),
    'aiops.tasks.logEmpty': ('Log masih kosong.', 'Log is empty.'),
    'aiops.tasks.clearLog': ('Bersihkan log', 'Clear log'),
    'aiops.tasks.deleteTitle': (
      'Hapus tugas "{name}"?',
      'Delete task "{name}"?',
    ),
    'aiops.tasks.deleteBody': (
      'Entri cron milik tugas ini juga akan dihapus.',
      'This task cron entry will also be removed.',
    ),
    'aiops.tasks.deleted': ('Tugas dihapus.', 'Task deleted.'),
    'aiops.tasks.lastRun': ('Terakhir: {time}', 'Last run: {time}'),
    'aiops.tasks.never': ('Belum pernah', 'Never'),
    'aiops.tasks.cronDaily': ('Setiap hari {time}', 'Every day at {time}'),
    'aiops.tasks.cronHourly': (
      'Setiap jam menit :{minute}',
      'Hourly at minute :{minute}',
    ),
    'aiops.tasks.cronWeekly': ('Setiap {day} {time}', 'Every {day} at {time}'),
    'aiops.tasks.cronCustom': ('Cron {cron}', 'Cron {cron}'),
    'aiops.tasks.day.0': ('Minggu', 'Sunday'),
    'aiops.tasks.day.1': ('Senin', 'Monday'),
    'aiops.tasks.day.2': ('Selasa', 'Tuesday'),
    'aiops.tasks.day.3': ('Rabu', 'Wednesday'),
    'aiops.tasks.day.4': ('Kamis', 'Thursday'),
    'aiops.tasks.day.5': ('Jumat', 'Friday'),
    'aiops.tasks.day.6': ('Sabtu', 'Saturday'),
    'aiops.tasks.cronDay.1': ('Sen', 'Mon'),
    'aiops.tasks.cronDay.2': ('Sel', 'Tue'),
    'aiops.tasks.cronDay.3': ('Rab', 'Wed'),
    'aiops.tasks.cronDay.4': ('Kam', 'Thu'),
    'aiops.tasks.cronDay.5': ('Jum', 'Fri'),
    'aiops.tasks.cronDay.6': ('Sab', 'Sat'),
    'aiops.tasks.cronDay.0': ('Min', 'Sun'),

    'about.title': ('Tentang & Donasi', 'About & Donation'),
  };
}
