import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/l10n.dart';
import '../core/theme.dart';
import '../core/widgets.dart';
import '../data/models.dart';
import '../services/app_version.dart';
import '../services/config_transfer.dart';
import '../services/key_service.dart';
import '../services/pin_service.dart';
import '../services/update_service.dart';
import '../services/platform_service.dart';
import '../services/ssh_service.dart';
import '../state/app_state.dart';
import 'settings/server_settings_screen.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  final _keys = KeyService();
  final _search = TextEditingController();
  bool _hasKey = false;
  String _query = '';
  String _version = '';
  String _buildNumber = '';

  @override
  void initState() {
    super.initState();
    _loadKey();
    _loadVersion();
  }

  Future<void> _loadVersion() async {
    await AppVersion.load();
    if (!mounted) return;
    setState(() {
      _version = AppVersion.version;
      _buildNumber = AppVersion.buildNumber;
    });
  }

  /// Versi runtime dari pubspec.yaml + build number.
  String get _appVersion {
    final v = _version.isEmpty ? '…' : _version;
    final b = _buildNumber.isEmpty ? '' : '+$_buildNumber';
    return '$v$b';
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _loadKey() async {
    final has = await _keys.hasKey();
    if (mounted) setState(() => _hasKey = has);
  }

  Future<void> _installKey() async {
    try {
      final line = await _keys.publicKeyLine();
      final quoted = SshService.quote(line);
      final output = await context.read<AppState>().ssh.run(
            'mkdir -p ~/.ssh && chmod 700 ~/.ssh && '
            '(grep -qF $quoted ~/.ssh/authorized_keys 2>/dev/null || echo $quoted >> ~/.ssh/authorized_keys); '
            'chmod 600 ~/.ssh/authorized_keys; echo OK',
          );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('SSH key terpasang $output')),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Gagal: $e')));
    }
  }

  Future<void> _copyPublicKey() async {
    try {
      final line = await _keys.publicKeyLine();
      await Clipboard.setData(ClipboardData(text: line));
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Public key disalin.')),
        );
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Gagal: $e')));
    }
  }

  Future<String?> _askPassphrase({required bool confirm}) async {
    final first = TextEditingController();
    final second = TextEditingController();
    final result = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: ctx.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
        title: Text(confirm
            ? L10n.t('settings.export')
            : L10n.t('settings.import')),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              confirm
                  ? (L10n.current == AppLanguage.id
                      ? 'Masukkan password untuk mengenkripsi file. Minimal 8 karakter.'
                      : 'Enter a passphrase to encrypt the file. At least 8 characters.')
                  : (L10n.current == AppLanguage.id
                      ? 'Masukkan password yang dipakai saat ekspor.'
                      : 'Enter the passphrase used when exporting.'),
              style: ctx.theme.textTheme.bodySmall,
            ),
            const SizedBox(height: 12),
            TextField(
              controller: first,
              obscureText: true,
              autofocus: true,
              decoration: const InputDecoration(labelText: 'Password'),
            ),
            if (confirm) ...[
              const SizedBox(height: 10),
              TextField(
                controller: second,
                obscureText: true,
                decoration: const InputDecoration(labelText: 'Ulangi password'),
              ),
            ],
          ],
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text(L10n.t('common.cancel'))),
          FilledButton(
            onPressed: () {
              if (first.text.length < 8) {
                ScaffoldMessenger.of(ctx).showSnackBar(
                  const SnackBar(content: Text('Password minimal 8 karakter.')),
                );
                return;
              }
              if (confirm && first.text != second.text) {
                ScaffoldMessenger.of(ctx).showSnackBar(
                  const SnackBar(content: Text('Password tidak sama.')),
                );
                return;
              }
              Navigator.pop(ctx, first.text);
            },
            child: Text(L10n.t('common.save')),
          ),
        ],
      ),
    );
    first.dispose();
    second.dispose();
    return result;
  }

  Future<void> _exportConfig() async {
    final state = context.read<AppState>();
    final pass = await _askPassphrase(confirm: true);
    if (pass == null || !mounted) return;
    try {
      final bytes = await ConfigTransfer(state.store).export(pass);
      final path = await FilePicker.saveFile(
        dialogTitle: L10n.t('settings.export'),
        fileName: 'serversaku-config.enc',
        bytes: bytes,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(path == null
              ? L10n.t('common.cancel')
              : '${L10n.t('common.saved')} ${path.isEmpty ? '' : path}'),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Gagal: $e')));
    }
  }

  Future<void> _importConfig() async {
    final result = await FilePicker.pickFiles(withData: true);
    final bytes = result?.files.single.bytes;
    if (bytes == null || !mounted) return;
    final pass = await _askPassphrase(confirm: false);
    if (pass == null || !mounted) return;
    final state = context.read<AppState>();
    try {
      final count = await ConfigTransfer(state.store).import(bytes, pass);
      await state.bootstrap();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(L10n.current == AppLanguage.id
              ? '$count server dipulihkan.'
              : '$count servers restored.'),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Gagal impor: $e')));
    }
  }

  Future<void> _pickTheme() async {
    final state = context.read<AppState>();
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (ctx) {
        final current = state.themeId;
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(18, 0, 18, 18),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  L10n.t('theme.pickTitle'),
                  style: ctx.theme.textTheme.titleLarge,
                ),
                const SizedBox(height: 4),
                Text(
                  L10n.t('theme.pickHint'),
                  style: ctx.theme.textTheme.bodySmall,
                ),
                const SizedBox(height: 14),
                GridView.count(
                  crossAxisCount: 2,
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  mainAxisSpacing: 10,
                  crossAxisSpacing: 10,
                  childAspectRatio: 2.35,
                  children: [
                    for (final preset in AppThemes.all)
                      _ThemeTile(
                        preset: preset,
                        selected: preset.id == current,
                        onTap: () async {
                          await state.setTheme(preset.id);
                          if (ctx.mounted) Navigator.pop(ctx);
                        },
                      ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _pickLanguage() async {    final state = context.read<AppState>();
    final picked = await showDialog<String>(
      context: context,
      builder: (ctx) => SimpleDialog(
        backgroundColor: ctx.surface,
        title: Text(L10n.t('settings.language')),
        children: [
          RadioListTile<String>(
            value: 'id',
            groupValue: state.language,
            title: const Text('Bahasa Indonesia'),
            onChanged: (v) => Navigator.pop(ctx, v),
          ),
          RadioListTile<String>(
            value: 'en',
            groupValue: state.language,
            title: const Text('English'),
            onChanged: (v) => Navigator.pop(ctx, v),
          ),
        ],
      ),
    );
    if (picked != null) await state.setLanguage(picked);
  }

  Future<void> _pickBackupTime() async {
    final state = context.read<AppState>();
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: state.backupHour, minute: state.backupMinute),
      helpText: L10n.t('settings.backupSchedule'),
    );
    if (picked == null) return;
    await state.setBackupTime(picked.hour, picked.minute);
  }

  Future<void> _ensureOutputFolder() async {
    final ok = await PlatformService.ensureOutputFolder();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(ok
            ? L10n.t('ai.outputFolderReady')
            : L10n.t('ai.outputSaveFailed')),
      ),
    );
  }

  Future<void> _checkUpdate() async {
    final state = context.read<AppState>();
    await state.checkUpdate();
    if (!mounted) return;
    final release = state.latestRelease;
    final message = release == null
        ? L10n.t('update.failed')
        : (state.updateAvailable
            ? '${L10n.t('update.title')}: ${release.tag}'
            : L10n.t('update.none'));
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        action: release == null || !state.updateAvailable
            ? null
            : SnackBarAction(
                label: L10n.t('update.open'),
                onPressed: () => launchUrl(
                  Uri.parse(release.url),
                  mode: LaunchMode.externalApplication,
                ),
              ),
      ),
    );
  }

  Future<void> _addService() async {
    final name = TextEditingController();
    final unit = TextEditingController();
    final desc = TextEditingController();
    final check = TextEditingController();
    final start = TextEditingController();
    final stop = TextEditingController();
    final restart = TextEditingController();
    final log = TextEditingController();
    String iconKey = 'server';

    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: ctx.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: const Text('Tambah layanan'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: name,
                decoration: const InputDecoration(
                    labelText: 'Nama tampilan', hintText: 'Contoh: Traefik'),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: unit,
                decoration: const InputDecoration(
                    labelText: 'Unit systemd', hintText: 'Contoh: traefik'),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: desc,
                decoration: const InputDecoration(labelText: 'Deskripsi (opsional)'),
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                initialValue: iconKey,
                decoration: const InputDecoration(labelText: 'Ikon'),
                items: const [
                  DropdownMenuItem(value: 'server', child: Text('Server')),
                  DropdownMenuItem(value: 'bot', child: Text('Bot')),
                  DropdownMenuItem(value: 'globe', child: Text('Web')),
                  DropdownMenuItem(value: 'database', child: Text('Database')),
                  DropdownMenuItem(value: 'terminal', child: Text('Terminal')),
                ],
                onChanged: (v) => iconKey = v ?? 'server',
              ),
              const SizedBox(height: 12),
              Text(
                'Untuk layanan non-systemd, isi perintah cek/start/stop/restart. '
                'Contoh cek: pgrep -f "opencode serve" && echo active',
                style: ctx.theme.textTheme.bodySmall,
              ),
              const SizedBox(height: 8),
              TextField(
                controller: check,
                decoration: const InputDecoration(
                    labelText: 'Perintah cek status (opsional)'),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: start,
                decoration: const InputDecoration(labelText: 'Perintah start (opsional)'),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: stop,
                decoration: const InputDecoration(labelText: 'Perintah stop (opsional)'),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: restart,
                decoration: const InputDecoration(labelText: 'Perintah restart (opsional)'),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: log,
                decoration: const InputDecoration(labelText: 'Perintah log (opsional)'),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Batal')),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Simpan')),
        ],
      ),
    );
    if (saved != true || !mounted) return;
    if (name.text.trim().isEmpty || unit.text.trim().isEmpty) return;
    await context.read<AppState>().addService(ServiceDef(
          name: name.text.trim(),
          unit: unit.text.trim(),
          description: desc.text.trim(),
          iconKey: iconKey,
          checkCommand: check.text.trim(),
          startCommand: start.text.trim(),
          stopCommand: stop.text.trim(),
          restartCommand: restart.text.trim(),
          logCommand: log.text.trim(),
        ));
  }

  Future<void> _addWebApp() async {
    final name = TextEditingController();
    final desc = TextEditingController();
    final url = TextEditingController();
    final remotePort = TextEditingController();
    String iconKey = 'globe';

    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: ctx.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: const Text('Tambah web app'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: name,
                decoration: const InputDecoration(labelText: 'Nama'),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: desc,
                decoration: const InputDecoration(labelText: 'Deskripsi'),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: url,
                keyboardType: TextInputType.url,
                decoration: const InputDecoration(
                    labelText: 'URL publik', hintText: 'https://contoh.com'),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: remotePort,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Port lokal di VPS (opsional)',
                  hintText: ' Kosongkan kalau memakai URL publik',
                ),
              ),
              const SizedBox(height: 12),
              Text(
                'Kalau port diisi, aplikasi membuka web lewat tunnel SSH '
                '(misal 127.0.0.1:3000).',
                style: ctx.theme.textTheme.bodySmall,
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Batal')),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Simpan')),
        ],
      ),
    );
    if (saved != true || !mounted) return;
    if (name.text.trim().isEmpty) return;
    final port = int.tryParse(remotePort.text.trim());
    await context.read<AppState>().addWebApp(WebAppDef(
          name: name.text.trim(),
          description: desc.text.trim(),
          iconKey: iconKey,
          url: url.text.trim(),
          remotePort: (port != null && port > 0) ? port : null,
        ));
  }

  Future<void> _editServerNote() async {
    final state = context.read<AppState>();
    final key = state.serverKey ?? '';
    final controller = TextEditingController(
      text: await state.store.loadServerNote(key),
    );
    if (!mounted) return;
    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: ctx.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: Text(L10n.t('ai.noteTitle')),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(L10n.t('ai.noteHint'),
                style: ctx.theme.textTheme.bodySmall),
            const SizedBox(height: 12),
            TextField(
              controller: controller,
              autofocus: true,
              maxLines: 5,
              maxLength: 1200,
              decoration: InputDecoration(
                hintText: 'Production VPS, jangan restart nginx…',
                fillColor: ctx.surfaceAlt,
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text(L10n.t('common.cancel'))),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: Text(L10n.t('common.save'))),
        ],
      ),
    );
    if (saved != true || !mounted) return;
    await state.store.saveServerNote(key, controller.text);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(L10n.t('ai.noteSaved'))),
    );
  }

  Future<void> _systemUpdate() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: ctx.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: const Text('Update sistem?'),
        content: const Text(
          'Menjalankan apt-get update && apt-get upgrade di VPS. '
          'Ini bisa memakan waktu beberapa menit dan mungkin perlu reboot.',
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Batal')),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Ya, update')),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Update berjalan… cek log di server.')),
    );
    try {
      final output = await context.read<AppState>().ssh.runLong(
            'apt-get update && DEBIAN_FRONTEND=noninteractive apt-get -y upgrade',
          );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            output.isEmpty
                ? 'Update selesai.'
                : output.substring(0, output.length.clamp(0, 240)),
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Gagal: $e')));
    }
  }

  Future<void> _changePassword() async {
    final first = TextEditingController();
    final second = TextEditingController();
    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: ctx.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: const Text('Ganti password SSH'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: first,
              obscureText: true,
              decoration: const InputDecoration(labelText: 'Password baru'),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: second,
              obscureText: true,
              decoration:
                  const InputDecoration(labelText: 'Ulangi password baru'),
            ),
          ],
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Batal')),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Simpan')),
        ],
      ),
    );
    if (saved != true || !mounted) return;
    if (first.text.isEmpty || first.text != second.text) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Password tidak sama / kosong.')),
        );
      }
      return;
    }
    final state = context.read<AppState>();
    try {
      final output = await state.ssh.changePassword(first.text);
      final profile = state.profile?.copyWith(password: first.text);
      if (profile != null) await state.store.saveProfile(profile);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            output.isEmpty ? 'Password berhasil diganti.' : output,
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Gagal: $e')));
    }
  }

  List<_SettingsGroup> _groups(AppState state) {
    final id = L10n.current == AppLanguage.id;
    return [
      _SettingsGroup(
        title: L10n.t('settings.group.server'),
        entries: [
          _SettingsEntry(
            title: L10n.t('settings.serverSettings'),
            subtitle: L10n.t('settings.serverSettingsSub'),
            icon: Icons.tune_rounded,
            color: Palette.tangerineDeep,
            keywords: 'server profile nama grup warna model',
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute(
                  builder: (_) => const ServerSettingsScreen()),
            ),
          ),
          _SettingsEntry(
            title: L10n.t('settings.serverNote'),
            subtitle: L10n.t('settings.serverNoteSub'),
            icon: Icons.note_alt_rounded,
            color: Palette.pine,
            keywords: 'catatan konteks ai note server prompt',
            onTap: _editServerNote,
          ),
          _SettingsEntry(
            title: L10n.t('settings.rediscover'),
            subtitle: L10n.t('settings.rediscoverSub'),
            icon: Icons.radar_rounded,
            color: Palette.tangerineDeep,
            keywords: 'scan discovery layanan web',
            onTap: () async {
              await state.rediscover();
              if (!mounted) return;
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Deteksi ulang selesai.')),
              );
            },
          ),
          _SettingsEntry(
            title: L10n.t('ops.title'),
            subtitle: L10n.t('ops.subtitle'),
            icon: Icons.monitor_heart_rounded,
            color: Palette.sky,
            keywords: 'alat server tools log docker proses process terminal',
            onTap: () => Navigator.of(context).pushNamed('/ops'),
          ),
          _SettingsEntry(
            title: L10n.t('settings.disconnect'),
            subtitle: '${state.profile?.username ?? '-'}@${state.profile?.address ?? '-'}',
            icon: Icons.logout_rounded,
            color: Palette.rose,
            keywords: 'putus ganti server logout',
            onTap: () {
              state.disconnect();
              Navigator.of(context).pushReplacementNamed('/connect');
            },
          ),
        ],
      ),
      _SettingsGroup(
        title: L10n.t('settings.group.appearance'),
        entries: [
          _SettingsEntry(
            title: L10n.t('settings.theme'),
            subtitle: L10n.t('theme.${state.themeId}'),
            icon: Icons.auto_awesome_rounded,
            color: Palette.lavender,
            keywords: 'tema theme warna palet palette warna latar',
            onTap: _pickTheme,
          ),
          _SettingsEntry(
            title: L10n.t('settings.dark'),
            icon: state.dark
                ? Icons.dark_mode_rounded
                : Icons.light_mode_rounded,
            color: Palette.pine,
            keywords: 'gelap terang tema dark light',
            switchValue: state.dark,
            onSwitch: state.setDark,
          ),
          _SettingsEntry(
            title: L10n.t('settings.dynamicColor'),
            subtitle: L10n.t('settings.dynamicColorSub'),
            icon: Icons.palette_rounded,
            color: Palette.tangerineDeep,
            keywords: 'warna dinamis material you wallpaper',
            switchValue: state.dynamicColor,
            onSwitch: state.setDynamicColor,
          ),
          _SettingsEntry(
            title: L10n.t('settings.language'),
            subtitle: L10n.languageName,
            icon: Icons.translate_rounded,
            color: Palette.tangerineDeep,
            keywords: 'bahasa language indonesia english',
            onTap: _pickLanguage,
          ),
        ],
      ),
      _SettingsGroup(
        title: L10n.t('settings.group.security'),
        entries: [
          _SettingsEntry(
            title: L10n.t('settings.pinLock'),
            subtitle: L10n.t('settings.pinSub'),
            icon: Icons.pin_rounded,
            color: Palette.rose,
            keywords: 'pin kunci lock keamanan',
            onTap: () => Navigator.of(context).pushNamed('/settings/pin'),
          ),
          _SettingsEntry(
            title: L10n.t('settings.sshKey'),
            subtitle: _hasKey
                ? L10n.t('settings.sshKeyOn')
                : L10n.t('settings.sshKeyOff'),
            icon: Icons.vpn_key_rounded,
            color: Palette.tangerineDeep,
            keywords: 'ssh key ed25519',
            trailing: _StatusDot(active: _hasKey),
          ),
          _SettingsEntry(
            title: L10n.t('settings.installKey'),
            subtitle: L10n.t('settings.installKeySub'),
            icon: Icons.upload_rounded,
            color: Palette.pine,
            keywords: 'pasang install key authorized_keys',
            onTap: _hasKey ? _installKey : null,
          ),
          _SettingsEntry(
            title: L10n.t('settings.copyKey'),
            icon: Icons.copy_rounded,
            color: Palette.pine,
            keywords: 'salin copy public key',
            onTap: _hasKey ? _copyPublicKey : null,
          ),
          _SettingsEntry(
            title: L10n.t('settings.password'),
            subtitle: L10n.t('settings.passwordSub'),
            icon: Icons.password_rounded,
            color: Palette.pine,
            keywords: 'ganti password ssh',
            onTap: _changePassword,
          ),
        ],
      ),
      _SettingsGroup(
        title: L10n.t('panel.control'),
        entries: [
          _SettingsEntry(
            title: L10n.t('panel.permissions'),
            subtitle: state.permissions.label,
            icon: Icons.verified_user_rounded,
            color: Palette.pine,
            keywords: 'permission role root sudo user izin akses',
            trailing: IconButton(
              tooltip: L10n.t('common.refresh'),
              icon: const Icon(Icons.refresh_rounded, size: 18),
              onPressed: state.isConnected ? () => state.refreshPermissions() : null,
            ),
            onTap: state.isConnected ? () => state.refreshPermissions() : null,
          ),
          _SettingsEntry(
            title: L10n.t('panel.roleRoot'),
            subtitle: state.permissions.isRoot
                ? L10n.t('panel.roleRootOn')
                : L10n.t('panel.roleRootOff'),
            icon: state.permissions.isRoot
                ? Icons.admin_panel_settings_rounded
                : Icons.person_rounded,
            color: Palette.tangerineDeep,
            keywords: 'root admin role permission',
            onTap: state.isConnected ? () => state.refreshPermissions() : null,
          ),
          _SettingsEntry(
            title: L10n.t('panel.roleSudo'),
            subtitle: state.permissions.canSudo
                ? L10n.t('panel.roleSudoOn')
                : L10n.t('panel.roleSudoOff'),
            icon: Icons.key_rounded,
            color: Palette.sky,
            keywords: 'sudo permission',
            onTap: state.isConnected ? () => state.refreshPermissions() : null,
          ),
          _SettingsEntry(
            title: L10n.t('settings.sshKey'),
            subtitle: state.profile?.useKey == true
                ? L10n.t('settings.sshKeyOn')
                : L10n.t('settings.sshKeyOff'),
            icon: Icons.vpn_key_rounded,
            color: Palette.pine,
            keywords: 'ssh key key auth',
            trailing: _StatusDot(active: state.profile?.useKey == true && _hasKey),
          ),
          _SettingsEntry(
            title: L10n.t('panel.pinLockout'),
            subtitle: L10n.t('panel.pinLockoutSub', {'n': '${PinService.maxAttempts}'}),
            icon: Icons.lock_clock_rounded,
            color: Palette.rose,
            keywords: 'rate limit lockout pin',
          ),
          _SettingsEntry(
            title: L10n.t('panel.importLockout'),
            subtitle: L10n.t('panel.importLockoutSub', {'n': '${ConfigTransfer.maxImportAttempts}'}),
            icon: Icons.shield_rounded,
            color: Palette.tangerineDeep,
            keywords: 'rate limit lockout impor',
          ),
          _SettingsEntry(
            title: L10n.t('panel.audit'),
            subtitle: L10n.t('panel.auditSub'),
            icon: Icons.history_rounded,
            color: Palette.tangerineDeep,
            keywords: 'audit log',
            onTap: () => Navigator.of(context).pushNamed('/audit'),
          ),
          _SettingsEntry(
            title: L10n.t('update.check'),
            subtitle: UpdateService.currentVersion,
            icon: Icons.system_update_rounded,
            color: Palette.sky,
            keywords: 'update versi update',
            onTap: _checkUpdate,
          ),
        ],
      ),
      _SettingsGroup(
        title: L10n.t('settings.group.data'),
        entries: [
          _SettingsEntry(
            title: L10n.t('settings.widget'),
            subtitle: L10n.t('settings.widgetSub'),
            icon: Icons.widgets_rounded,
            color: Palette.pine,
            keywords: 'widget layar utama server interval',
            onTap: () => Navigator.of(context).pushNamed('/settings/widget'),
          ),
          _SettingsEntry(
            title: L10n.t('settings.notifications'),
            subtitle: L10n.t('settings.notificationsSub'),
            icon: Icons.notifications_active_rounded,
            color: Palette.pine,
            keywords: 'notifikasi alert cpu disk memori jam tenang',
            onTap: () =>
                Navigator.of(context).pushNamed('/settings/notifications'),
          ),
          _SettingsEntry(
            title: 'Monitoring latar belakang',
            subtitle:
                'Interval ${state.monitorIntervalMinutes} menit • '
                'ambang CPU ${state.cpuThreshold}%, disk ${state.diskThreshold}%',
            icon: Icons.monitor_heart_rounded,
            color: Palette.sky,
            keywords: 'monitoring latar belakang background interval ambang '
                'threshold cpu disk memori ssl alert',
            onTap: () =>
                Navigator.of(context).pushNamed('/settings/monitoring'),
          ),
          _SettingsEntry(
            title: 'Audit log lokal',
            subtitle: 'Riwayat aksi berisiko di perangkat ini',
            icon: Icons.history_rounded,
            color: Palette.tangerineDeep,
            keywords: 'audit log riwayat aktivitas keamanan lokal',
            onTap: () => Navigator.of(context).pushNamed('/audit'),
          ),
          _SettingsEntry(
            title: L10n.t('settings.outputFolder'),
            subtitle: L10n.t('ai.outputFolder'),
            icon: Icons.folder_rounded,
            color: Palette.pine,
            keywords: 'folder download output ai file hasil',
            onTap: _ensureOutputFolder,
          ),
          _SettingsEntry(
            title: L10n.t('settings.backupSchedule'),
            subtitle:
                '${state.backupHour.toString().padLeft(2, '0')}:${state.backupMinute.toString().padLeft(2, '0')}',
            icon: Icons.schedule_rounded,
            color: Palette.tangerineDeep,
            keywords: 'backup jadwal waktu',
            onTap: _pickBackupTime,
          ),
          _SettingsEntry(
            title: L10n.t('settings.export'),
            subtitle: L10n.t('settings.exportSub'),
            icon: Icons.ios_share_rounded,
            color: Palette.pine,
            keywords: 'ekspor export konfigurasi backup',
            onTap: _exportConfig,
          ),
          _SettingsEntry(
            title: L10n.t('settings.import'),
            subtitle: L10n.t('settings.importSub'),
            icon: Icons.file_download_rounded,
            color: Palette.tangerineDeep,
            keywords: 'impor import konfigurasi restore',
            onTap: _importConfig,
          ),
        ],
      ),
      _SettingsGroup(
        title: L10n.t('settings.group.content'),
        action: IconButton(
          tooltip: id ? 'Tambah layanan' : 'Add service',
          onPressed: _addService,
          icon: const Icon(Icons.add_circle_rounded),
        ),
        entries: [
          for (var i = 0; i < state.services.length; i++)
            _SettingsEntry(
              title: state.services[i].name,
              subtitle: state.services[i].unit,
              icon: iconFor(state.services[i].iconKey),
              color: colorFor(state.services[i].iconKey),
              keywords: 'layanan service ${state.services[i].name}',
              trailing: IconButton(
                icon: const Icon(Icons.delete_outline_rounded,
                    color: Palette.rose),
                onPressed: () => state.removeService(i),
              ),
            ),
        ],
      ),
      _SettingsGroup(
        title: 'Web app',
        action: IconButton(
          tooltip: id ? 'Tambah web app' : 'Add web app',
          onPressed: _addWebApp,
          icon: const Icon(Icons.add_circle_rounded),
        ),
        entries: [
          for (var i = 0; i < state.webApps.length; i++)
            _SettingsEntry(
              title: state.webApps[i].name,
              subtitle: state.webApps[i].isTunneled
                  ? 'Tunnel :${state.webApps[i].remotePort}'
                  : state.webApps[i].url,
              icon: iconFor(state.webApps[i].iconKey),
              color: colorFor(state.webApps[i].iconKey),
              keywords: 'web app ${state.webApps[i].name}',
              trailing: IconButton(
                icon: const Icon(Icons.delete_outline_rounded,
                    color: Palette.rose),
                onPressed: () => state.removeWebApp(i),
              ),
            ),
        ],
      ),
      _SettingsGroup(
        title: L10n.t('settings.group.maintenance'),
        entries: [
          _SettingsEntry(
            title: L10n.t('settings.update'),
            subtitle: L10n.t('settings.updateSub'),
            icon: Icons.system_update_rounded,
            color: Palette.tangerineDeep,
            keywords: 'update sistem apt upgrade',
            onTap: _systemUpdate,
          ),
          _SettingsEntry(
            title: L10n.t('update.check'),
            subtitle: L10n.t('update.checkSub'),
            icon: Icons.system_update_alt_rounded,
            color: Palette.tangerineDeep,
            keywords: 'cek update github rilis versi',
            onTap: _checkUpdate,
          ),
          _SettingsEntry(
            title: L10n.t('settings.diagnostics'),
            subtitle: L10n.t('settings.diagnosticsSub'),
            icon: Icons.monitor_heart_rounded,
            color: Palette.pine,
            keywords: 'diagnostik log latensi opencode storage',
            onTap: () => Navigator.of(context).pushNamed('/settings/diagnostics'),
          ),
        ],
      ),
      _SettingsGroup(
        title: L10n.t('settings.group.about'),
        entries: [
          _SettingsEntry(
            title: L10n.t('settings.about'),
            subtitle: 'ServerSaku by Sahrul Adami',
            icon: Icons.favorite_rounded,
            color: Palette.rose,
            keywords: 'tentang about donasi qris',
            onTap: () => Navigator.of(context).pushNamed('/about'),
          ),
        ],
      ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final query = _query.trim().toLowerCase();
    final groups = _groups(state)
        .map((group) => group.filter(query))
        .where((group) => group.entries.isNotEmpty)
        .toList();

    return Scaffold(
      body: CustomScrollView(
        slivers: [
          SliverAppBar(
            pinned: true,
            backgroundColor: context.background,
            surfaceTintColor: Colors.transparent,
            title: Text(L10n.t('settings.title')),
            bottom: PreferredSize(
              preferredSize: const Size.fromHeight(58),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 10),
                child: TextField(
                  controller: _search,
                  onChanged: (value) => setState(() => _query = value),
                  textInputAction: TextInputAction.search,
                  decoration: InputDecoration(
                    hintText: L10n.t('settings.searchHint'),
                    prefixIcon: const Icon(Icons.search_rounded, size: 20),
                    suffixIcon: _query.isEmpty
                        ? null
                        : IconButton(
                            tooltip: L10n.t('common.close'),
                            icon: const Icon(Icons.close_rounded, size: 18),
                            onPressed: () {
                              _search.clear();
                              setState(() => _query = '');
                            },
                          ),
                    isDense: true,
                    contentPadding:
                        const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  ),
                ),
              ),
            ),
          ),
          if (query.isEmpty)
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 6),
                child: _ServerHero(state: state),
              ),
            ),
          if (groups.isEmpty)
            SliverFillRemaining(
              hasScrollBody: false,
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.all(30),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.search_off_rounded,
                          size: 48, color: Palette.inkSoft),
                      const SizedBox(height: 10),
                      Text(L10n.t('settings.noResults')),
                    ],
                  ),
                ),
              ),
            )
          else
            for (final group in groups) ...[
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 14, 20, 6),
                  child: SectionHeader(
                    title: group.title,
                    action: group.action,
                  ),
                ),
              ),
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: SoftCard(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
                    child: Column(
                      children: [
                        for (var i = 0; i < group.entries.length; i++) ...[
                          if (i > 0) const Divider(height: 1),
                          group.entries[i].build(context),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            ],
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 26, 20, 40),
              child: Text(
                L10n.t('settings.footer', {'version': _appVersion}),
                textAlign: TextAlign.center,
                style: context.theme.textTheme.bodySmall,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ServerHero extends StatelessWidget {
  const _ServerHero({required this.state});

  final AppState state;

  @override
  Widget build(BuildContext context) {
    final profile = state.profile;
    return SoftCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(
                  color: colorForProfile(profile?.colorKey ?? 'tangerine'),
                  shape: BoxShape.circle,
                  border: Border.all(color: Palette.neoBorder, width: 2.5),
                ),
                child: const Icon(Icons.dns_rounded, color: Palette.ink),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(profile?.name ?? 'VPS',
                        style: context.theme.textTheme.titleMedium),
                    Text(
                      '${profile?.username ?? '-'}@${profile?.address ?? '-'}'
                      '  •  ${profile?.group ?? 'Umum'}',
                      style: context.theme.textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: L10n.t('settings.serverSettings'),
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute(
                      builder: (_) => const ServerSettingsScreen()),
                ),
                icon: const Icon(Icons.edit_rounded, size: 20),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              _HeroPill(
                icon: Icons.smart_toy_rounded,
                label: profile?.defaultModel.isEmpty ?? true
                    ? L10n.t('ai.noModel')
                    : profile!.defaultModel,
              ),
              const SizedBox(width: 8),
              _HeroPill(
                icon: Icons.schedule_rounded,
                label:
                    '${state.backupHour.toString().padLeft(2, '0')}:${state.backupMinute.toString().padLeft(2, '0')}',
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _HeroPill extends StatelessWidget {
  const _HeroPill({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Flexible(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
        decoration: BoxDecoration(
          color: context.isDark ? Palette.surfaceDarkAlt : Palette.cream,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: Palette.neoBorder, width: 1.5),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 13),
            const SizedBox(width: 5),
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                    fontSize: 10.5, fontWeight: FontWeight.w800),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _StatusDot extends StatelessWidget {
  const _StatusDot({required this.active});

  final bool active;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 12,
      height: 12,
      decoration: BoxDecoration(
        color: active ? Palette.neoGreen : Palette.creamDeep,
        shape: BoxShape.circle,
        border: Border.all(color: Palette.neoBorder, width: 1.5),
      ),
    );
  }
}

class _SettingsGroup {
  _SettingsGroup({
    required this.title,
    required this.entries,
    this.action,
  });

  final String title;
  final List<_SettingsEntry> entries;
  final Widget? action;

  _SettingsGroup filter(String query) {
    if (query.isEmpty) return this;
    final matched = entries
        .where((entry) =>
            entry.title.toLowerCase().contains(query) ||
            (entry.subtitle ?? '').toLowerCase().contains(query) ||
            entry.keywords.toLowerCase().contains(query))
        .toList();
    return _SettingsGroup(title: title, entries: matched, action: action);
  }
}

class _SettingsEntry {
  _SettingsEntry({
    required this.title,
    this.subtitle,
    required this.icon,
    required this.color,
    this.keywords = '',
    this.onTap,
    this.trailing,
    this.switchValue,
    this.onSwitch,
  });

  final String title;
  final String? subtitle;
  final IconData icon;
  final Color color;
  final String keywords;
  final VoidCallback? onTap;
  final Widget? trailing;
  final bool? switchValue;
  final ValueChanged<bool>? onSwitch;

  Widget build(BuildContext context) {
    if (onSwitch != null && switchValue != null) {
      return SwitchListTile(
        contentPadding: EdgeInsets.zero,
        secondary: Icon(icon, color: color),
        title: Text(title),
        subtitle: subtitle == null ? null : Text(subtitle!),
        value: switchValue!,
        onChanged: onSwitch,
      );
    }
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: Icon(icon, color: color),
      title: Text(title),
      subtitle: subtitle == null
          ? null
          : Text(subtitle!, maxLines: 2, overflow: TextOverflow.ellipsis),
      trailing: trailing ?? const Icon(Icons.chevron_right_rounded, size: 20),
      onTap: onTap,
      enabled: onTap != null || trailing != null,
    );
  }
}

/// Kartu pilihan tema dengan pratinjau gradasi dan ceklis.
class _ThemeTile extends StatelessWidget {
  const _ThemeTile({
    required this.preset,
    required this.selected,
    required this.onTap,
  });

  final AppThemePreset preset;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: context.surfaceAlt,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: selected ? preset.seed : context.border,
              width: selected ? 2 : 1,
            ),
          ),
          child: Row(
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  gradient: preset.brandGradient,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: selected
                    ? const Icon(Icons.check_rounded,
                        size: 18, color: Colors.white)
                    : null,
              ),
              const SizedBox(width: 9),
              Expanded(
                child: Text(
                  L10n.t('theme.${preset.id}'),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11.5,
                    height: 1.2,
                    fontWeight: FontWeight.w800,
                    color: context.text,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
