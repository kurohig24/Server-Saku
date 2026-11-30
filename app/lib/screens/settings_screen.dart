import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../core/l10n.dart';
import '../core/theme.dart';
import '../core/widgets.dart';
import '../data/models.dart';
import '../services/config_transfer.dart';
import '../services/key_service.dart';
import '../services/pin_service.dart';
import '../services/ssh_service.dart';
import '../state/app_state.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  final _keys = KeyService();
  bool _hasKey = false;
  bool _pinEnabled = false;

  @override
  void initState() {
    super.initState();
    _loadKey();
    PinService.instance.hasPin().then((value) {
      if (mounted) setState(() => _pinEnabled = value);
    });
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

  Future<void> _pickLanguage() async {
    final state = context.read<AppState>();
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

  Future<String?> _askPin(String title) async {
    final controller = TextEditingController();
    return showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: ctx.surface,
        title: Text(title),
        content: TextField(
          controller: controller,
          obscureText: true,
          autofocus: true,
          keyboardType: TextInputType.number,
          maxLength: 8,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          decoration: const InputDecoration(labelText: 'PIN', counterText: ''),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text(L10n.t('common.cancel'))),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, controller.text.trim()),
              child: Text(L10n.t('common.save'))),
        ],
      ),
    );
  }

  Future<void> _configurePin() async {
    final hasPin = await PinService.instance.hasPin();
    if (hasPin) {
      final current = await _askPin(L10n.t('pin.current'));
      if (current == null || !mounted) return;
      if (!await PinService.instance.verify(current)) {
        ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(L10n.t('pin.wrong'))));
        return;
      }
      await PinService.instance.clear();
      if (!mounted) return;
      setState(() => _pinEnabled = false);
      ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(L10n.t('pin.disabled'))));
      return;
    }
    final first = await _askPin(L10n.t('pin.setTitle'));
    if (first == null || first.length < 4 || !mounted) {
      if (mounted && first != null) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(L10n.t('pin.hint'))));
      }
      return;
    }
    final second = await _askPin(L10n.t('pin.confirm'));
    if (second == null || !mounted) return;
    if (second != first) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(L10n.t('pin.mismatch'))));
      return;
    }
    await PinService.instance.setPin(first);
    if (!mounted) return;
    setState(() => _pinEnabled = true);
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(L10n.t('pin.saved'))));
  }

  Future<void> _pickWidgetServer() async {
    final state = context.read<AppState>();
    final profiles = await state.store.loadProfiles();
    final picked = await showDialog<String>(
      context: context,
      builder: (ctx) => SimpleDialog(
        backgroundColor: ctx.surface,
        title: Text(L10n.t('settings.widgetServer')),
        children: [
          RadioListTile<String>(
            value: '',
            groupValue: state.widgetHost ?? '',
            title: Text(L10n.t('settings.activeServer')),
            onChanged: (v) => Navigator.pop(ctx, v),
          ),
          for (final profile in profiles)
            RadioListTile<String>(
              value: profile.host,
              groupValue: state.widgetHost ?? '',
              title: Text(profile.name),
              subtitle: Text(profile.host),
              onChanged: (v) => Navigator.pop(ctx, v),
            ),
        ],
      ),
    );
    if (picked != null) await state.setWidgetHost(picked.isEmpty ? null : picked);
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

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    return Scaffold(
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 24, 20, 40),
        children: [
          Text(L10n.t('settings.title'),
              style: context.theme.textTheme.displaySmall),
          const SizedBox(height: 20),
          SoftCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    CircleAvatar(
                      backgroundColor: Palette.pine.withValues(alpha: 0.16),
                      child: const Icon(Icons.dns_rounded, color: Palette.pine),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(state.profile?.name ?? 'VPS',
                              style: context.theme.textTheme.titleMedium),
                          Text(
                            '${state.profile?.username ?? '-'}@${state.profile?.address ?? '-'}'
                            '  •  ${state.profile?.group ?? 'Umum'}',
                            style: context.theme.textTheme.bodySmall,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(L10n.t('settings.dark')),
                  secondary: Icon(state.dark
                      ? Icons.dark_mode_rounded
                      : Icons.light_mode_rounded),
                  value: state.dark,
                  onChanged: (v) => state.setDark(v),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(L10n.t('settings.dynamicColor')),
                  subtitle: Text(L10n.t('settings.dynamicColorSub')),
                  secondary: const Icon(Icons.palette_rounded,
                      color: Palette.tangerineDeep),
                  value: state.dynamicColor,
                  onChanged: (v) => state.setDynamicColor(v),
                ),
                const Divider(height: 1),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.translate_rounded,
                      color: Palette.tangerineDeep),
                  title: Text(L10n.t('settings.language')),
                  subtitle: Text(L10n.languageName),
                  onTap: _pickLanguage,
                ),
                const Divider(height: 1),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.widgets_rounded,
                      color: Palette.pine),
                  title: Text(L10n.t('settings.widgetServer')),
                  subtitle: Text(
                    state.widgetHost ?? L10n.t('settings.activeServer'),
                  ),
                  onTap: _pickWidgetServer,
                ),
                const Divider(height: 1),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(Icons.pin_rounded,
                      color: _pinEnabled ? Palette.rose : Palette.inkSoft),
                  title: Text(L10n.t('settings.pinLock')),
                  subtitle: Text(_pinEnabled
                      ? L10n.t('common.active')
                      : L10n.t('settings.pinLockSub')),
                  onTap: _configurePin,
                ),
                const Divider(height: 1),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.notifications_active_rounded,
                      color: Palette.pine),
                  title: Text(L10n.t('settings.notifications')),
                  subtitle: Text(
                    L10n.current == AppLanguage.id
                        ? 'Alert layanan, CPU, memori, dan disk'
                        : 'Service, CPU, memory and disk alerts',
                  ),
                  onTap: () =>
                      Navigator.of(context).pushNamed('/notifications'),
                ),
                const Divider(height: 1),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.favorite_rounded, color: Palette.rose),
                  title: Text(L10n.t('settings.about')),
                  subtitle: const Text('ServerSaku by Sahrul Adami'),
                  onTap: () => Navigator.of(context).pushNamed('/about'),
                ),
                const Divider(height: 1),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.system_update_rounded,
                      color: Palette.tangerineDeep),
                  title: Text(L10n.t('update.check')),
                  subtitle: Text(L10n.t('update.checkSub')),
                  onTap: () async {
                    final before = state.latestRelease?.tag;
                    await state.checkUpdate();
                    if (!mounted) return;
                    final release = state.latestRelease;
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(
                          release == null
                              ? L10n.t('update.failed')
                              : (release.tag == before
                                  ? L10n.t('update.none')
                                  : '${L10n.t('update.title')}: ${release.tag}'),
                        ),
                      ),
                    );
                  },
                ),
                const Divider(height: 1),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.logout_rounded, color: Palette.rose),
                  title: Text(L10n.t('settings.disconnect')),
                  onTap: () {
                    state.disconnect();
                    Navigator.of(context).pushReplacementNamed('/connect');
                  },
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          SoftCard(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            child: Column(
              children: [
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.system_update_rounded,
                      color: Palette.tangerineDeep),
                  title: Text(L10n.t('settings.update')),
                  subtitle: Text(L10n.t('settings.updateSub')),
                  onTap: _systemUpdate,
                ),
                const Divider(height: 1),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.password_rounded, color: Palette.pine),
                  title: Text(L10n.t('settings.password')),
                  subtitle: Text(L10n.t('settings.passwordSub')),
                  onTap: _changePassword,
                ),
                const Divider(height: 1),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.radar_rounded, color: Palette.tangerineDeep),
                  title: Text(L10n.t('settings.rediscover')),
                  subtitle: Text(L10n.t('settings.rediscoverSub')),
                  onTap: () async {
                    await state.rediscover();
                    if (!mounted) return;
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Deteksi ulang selesai.')),
                    );
                  },
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          SoftCard(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            child: Column(
              children: [
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.vpn_key_rounded,
                      color: Palette.tangerineDeep),
                  title: Text(L10n.t('settings.sshKey')),
                  subtitle: Text(_hasKey
                      ? L10n.t('settings.sshKeyOn')
                      : L10n.t('settings.sshKeyOff')),
                ),
                const Divider(height: 1),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.upload_rounded, color: Palette.pine),
                  title: Text(L10n.t('settings.installKey')),
                  subtitle: Text(L10n.t('settings.installKeySub')),
                  onTap: _hasKey ? _installKey : null,
                ),
                const Divider(height: 1),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.copy_rounded, color: Palette.pine),
                  title: Text(L10n.t('settings.copyKey')),
                  onTap: _hasKey ? _copyPublicKey : null,
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          SoftCard(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            child: Column(
              children: [
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.ios_share_rounded,
                      color: Palette.pine),
                  title: Text(L10n.t('settings.export')),
                  subtitle: Text(L10n.t('settings.exportSub')),
                  onTap: _exportConfig,
                ),
                const Divider(height: 1),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.file_download_rounded,
                      color: Palette.tangerineDeep),
                  title: Text(L10n.t('settings.import')),
                  subtitle: Text(L10n.t('settings.importSub')),
                  onTap: _importConfig,
                ),
              ],
            ),
          ),
          const SizedBox(height: 22),
          SectionHeader(
            title: L10n.t('nav.services'),
            subtitle: L10n.current == AppLanguage.id
                ? '${state.services.length} layanan terdaftar'
                : '${state.services.length} registered services',
            action: IconButton(
              tooltip: 'Tambah layanan',
              onPressed: _addService,
              icon: const Icon(Icons.add_circle_rounded),
            ),
          ),
          const SizedBox(height: 10),
          SoftCard(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            child: Column(
              children: [
                for (var i = 0; i < state.services.length; i++)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(iconFor(state.services[i].iconKey),
                        color: colorFor(state.services[i].iconKey)),
                    title: Text(state.services[i].name),
                    subtitle: Text(state.services[i].unit),
                    trailing: IconButton(
                      icon: const Icon(Icons.delete_outline_rounded,
                          color: Palette.rose),
                      onPressed: () => state.removeService(i),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 22),
          SectionHeader(
            title: 'Web app',
            subtitle: L10n.current == AppLanguage.id
                ? '${state.webApps.length} aplikasi terdaftar'
                : '${state.webApps.length} registered apps',
            action: IconButton(
              tooltip: 'Tambah web app',
              onPressed: _addWebApp,
              icon: const Icon(Icons.add_circle_rounded),
            ),
          ),
          const SizedBox(height: 10),
          SoftCard(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            child: Column(
              children: [
                for (var i = 0; i < state.webApps.length; i++)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(iconFor(state.webApps[i].iconKey),
                        color: colorFor(state.webApps[i].iconKey)),
                    title: Text(state.webApps[i].name),
                    subtitle: Text(
                      state.webApps[i].isTunneled
                          ? 'Tunnel :${state.webApps[i].remotePort}'
                          : state.webApps[i].url,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    trailing: IconButton(
                      icon: const Icon(Icons.delete_outline_rounded,
                          color: Palette.rose),
                      onPressed: () => state.removeWebApp(i),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 24),
          Text(
            L10n.t('settings.footer', {'version': '1.2.0'}),
            textAlign: TextAlign.center,
            style: context.theme.textTheme.bodySmall,
          ),
        ],
      ),
    );
  }
}
