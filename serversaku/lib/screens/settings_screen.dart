import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/format.dart';
import '../core/l10n.dart';
import '../core/theme.dart';
import '../core/widgets.dart';
import '../data/models.dart';
import '../services/app_version.dart';
import '../services/config_transfer.dart';
import '../services/key_service.dart';
import '../services/hermes_api.dart';
import '../services/opencode_api.dart';
import '../services/pin_service.dart';
import '../services/update_service.dart';
import '../services/platform_service.dart';
import '../services/ssh_service.dart';
import '../state/app_state.dart';
import 'ai_agent_sheet.dart';
import 'hermes_settings_screen.dart';
import 'onboarding_screen.dart';
import 'settings/server_settings_screen.dart';
import 'theme_preview_screen.dart';
import '../core/confirm.dart';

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
  bool _opencodeBusy = false;
  bool _agentAsk = true;
  HermesStatus? _hermes;

  @override
  void initState() {
    super.initState();
    _loadKey();
    _loadVersion();
    _loadAiAgents();
  }

  Future<void> _loadAiAgents() async {
    final ask = await AgentPrefs.ask();
    if (!mounted) return;
    setState(() => _agentAsk = ask);
    final state = context.read<AppState>();
    if (!state.isConnected) return;
    final api = HermesApi(state.ssh);
    final status = await api.status();
    if (!mounted) return;
    setState(() => _hermes = status);
  }

  Future<void> _installHermes() async {
    final state = context.read<AppState>();
    if (!state.isConnected) {
      snack(
        context,
        L10n.t('common.failed', {'error': 'Tidak ada server terhubung'}),
      );
      return;
    }
    await Navigator.of(context).push<bool>(
      MaterialPageRoute(builder: (_) => const HermesSettingsScreen()),
    );
    if (mounted) _loadAiAgents();
  }

  Future<void> _installOpenCode() async {
    if (_opencodeBusy) return;
    final state = context.read<AppState>();
    if (!state.isConnected) {
      snack(
        context,
        L10n.t('common.failed', {'error': 'Tidak ada server terhubung'}),
      );
      return;
    }
    HapticFeedback.mediumImpact();
    setState(() => _opencodeBusy = true);
    try {
      final api = OpenCodeApi(state.ssh, reconnect: state.reconnect);
      final result = await api.installAndConfigure();
      if (!mounted) return;
      await state.audit.log(
        'opencode.install',
        result,
        server: state.serverKey,
        risk: 'warn',
      );
      if (!mounted) return;
      snack(context, result);
    } catch (e) {
      if (!mounted) return;
      snack(context, L10n.t('common.failed', {'error': errText(e)}));
    } finally {
      if (mounted) setState(() => _opencodeBusy = false);
    }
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
      snack(context, 'SSH key terpasang $output');
    } catch (e) {
      if (!mounted) return;
      snack(context, 'Gagal: ${errText(e)}');
    }
  }

  Future<void> _copyPublicKey() async {
    try {
      final line = await _keys.publicKeyLine();
      await Clipboard.setData(ClipboardData(text: line));
      if (mounted) {
        snack(context, 'Public key disalin.');
      }
    } catch (e) {
      if (!mounted) return;
      snack(context, 'Gagal: ${errText(e)}');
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
        title: Text(
          confirm ? L10n.t('settings.export') : L10n.t('settings.import'),
        ),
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
            child: Text(L10n.t('common.cancel')),
          ),
          FilledButton(
            onPressed: () {
              if (first.text.length < 8) {
                snack(ctx, 'Password minimal 8 karakter.');
                return;
              }
              if (confirm && first.text != second.text) {
                snack(ctx, 'Password tidak sama.');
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
      snack(
        context,
        path == null
            ? L10n.t('common.cancel')
            : '${L10n.t('common.saved')} ${path.isEmpty ? '' : path}',
      );
    } catch (e) {
      if (!mounted) return;
      snack(context, 'Gagal: ${errText(e)}');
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
      snack(
        context,
        L10n.current == AppLanguage.id
            ? '$count server dipulihkan.'
            : '$count servers restored.',
      );
    } catch (e) {
      if (!mounted) return;
      snack(context, 'Gagal impor: ${errText(e)}');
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

  Future<void> _pickBackupTime() async {
    final state = context.read<AppState>();
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(
        hour: state.backupHour,
        minute: state.backupMinute,
      ),
      helpText: L10n.t('settings.backupSchedule'),
    );
    if (picked == null) return;
    await state.setBackupTime(picked.hour, picked.minute);
  }

  Future<void> _ensureOutputFolder() async {
    final ok = await PlatformService.ensureOutputFolder();
    if (!mounted) return;
    snack(
      context,
      ok ? L10n.t('ai.outputFolderReady') : L10n.t('ai.outputSaveFailed'),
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
    snack(
      context,
      message,
      action: release == null || !state.updateAvailable
          ? null
          : SnackBarAction(
              label: L10n.t('update.open'),
              onPressed: () => launchUrl(
                Uri.parse(release.url),
                mode: LaunchMode.externalApplication,
              ),
            ),
    );
  }

  Future<void> _editServerNote() async {
    final state = context.read<AppState>();
    final key = state.serverKey ?? '';
    final controller = TextEditingController(
      text: await state.store.loadServerNote(key),
    );
    if (!mounted) return;
    final saved = await confirmRisk(
      context,
      title: L10n.t('ai.noteTitle'),
      cancelLabel: L10n.t('common.cancel'),
      confirmLabel: L10n.t('common.save'),
      destructive: false,
      bodyWidget: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(L10n.t('ai.noteHint'), style: context.theme.textTheme.bodySmall),
          const SizedBox(height: 12),
          TextField(
            controller: controller,
            autofocus: true,
            maxLines: 5,
            maxLength: 1200,
            decoration: InputDecoration(
              hintText: 'Production VPS, jangan restart nginx…',
              fillColor: context.surfaceAlt,
            ),
          ),
        ],
      ),
    );
    if (saved != true || !mounted) return;
    await state.store.saveServerNote(key, controller.text);
    if (!mounted) return;
    snack(context, L10n.t('ai.noteSaved'));
  }

  Future<void> _systemUpdate() async {
    final confirmed = await confirmRisk(
      context,
      title: 'Update sistem?',
      body:
          'Menjalankan apt-get update && apt-get upgrade di VPS. Ini bisa memakan waktu beberapa menit dan mungkin perlu reboot.',
      confirmLabel: L10n.t('common.run'),
    );
    if (confirmed != true || !mounted) return;
    snack(context, 'Update berjalan… cek log di server.');
    try {
      final output = await context.read<AppState>().ssh.runLong(
        'apt-get update && DEBIAN_FRONTEND=noninteractive apt-get -y upgrade',
      );
      if (!mounted) return;
      snack(
        context,
        output.isEmpty
            ? 'Update selesai.'
            : output.substring(0, output.length.clamp(0, 240)),
      );
    } catch (e) {
      if (!mounted) return;
      snack(context, 'Gagal: ${errText(e)}');
    }
  }

  Future<void> _changePassword() async {
    final first = TextEditingController();
    final second = TextEditingController();
    final saved = await confirmRisk(
      context,
      title: 'Ganti password SSH',
      cancelLabel: 'Batal',
      confirmLabel: 'Simpan',
      destructive: false,
      bodyWidget: Column(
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
            decoration: const InputDecoration(
              labelText: 'Ulangi password baru',
            ),
          ),
        ],
      ),
    );
    if (saved != true || !mounted) return;
    if (first.text.isEmpty || first.text != second.text) {
      if (mounted) {
        snack(context, 'Password tidak sama / kosong.');
      }
      return;
    }
    final state = context.read<AppState>();
    try {
      final output = await state.ssh.changePassword(first.text);
      final profile = state.profile?.copyWith(password: first.text);
      if (profile != null) await state.store.saveProfile(profile);
      if (!mounted) return;
      snack(context, output.isEmpty ? 'Password berhasil diganti.' : output);
    } catch (e) {
      if (!mounted) return;
      snack(context, 'Gagal: ${errText(e)}');
    }
  }

  List<_SettingsGroup> _groups(AppState state) {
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
              MaterialPageRoute(builder: (_) => const ServerSettingsScreen()),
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
              snack(context, 'Deteksi ulang selesai.');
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
            subtitle:
                '${state.profile?.username ?? '-'}@${state.profile?.address ?? '-'}',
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
            icon: Icons.palette_rounded,
            color: Palette.tangerineDeep,
            keywords:
                'tema theme warna palette ios one ui hyperos gelap terang',
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const ThemePickerScreen()),
            ),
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
              onPressed: state.isConnected
                  ? () => state.refreshPermissions()
                  : null,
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
            trailing: _StatusDot(
              active: state.profile?.useKey == true && _hasKey,
            ),
          ),
          _SettingsEntry(
            title: L10n.t('panel.pinLockout'),
            subtitle: L10n.t('panel.pinLockoutSub', {
              'n': '${PinService.maxAttempts}',
            }),
            icon: Icons.lock_clock_rounded,
            color: Palette.rose,
            keywords: 'rate limit lockout pin',
          ),
          _SettingsEntry(
            title: L10n.t('panel.importLockout'),
            subtitle: L10n.t('panel.importLockoutSub', {
              'n': '${ConfigTransfer.maxImportAttempts}',
            }),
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
        title: L10n.t('settings.group.domain'),
        entries: [
          _SettingsEntry(
            title: L10n.t('settings.dnsCheck'),
            subtitle: L10n.t('settings.dnsCheckSub'),
            icon: Icons.travel_explore_rounded,
            color: Palette.sky,
            keywords: 'dns domain spf dkim dmarc rdap cek propagasi',
            onTap: () => Navigator.of(context).pushNamed('/settings/dns'),
          ),
          _SettingsEntry(
            title: L10n.t('settings.renewals'),
            subtitle: L10n.t('settings.renewalsSub'),
            icon: Icons.event_repeat_rounded,
            color: Palette.tangerineDeep,
            keywords: 'pengingat perpanjangan renewal vps domain ssl',
            onTap: () => Navigator.of(context).pushNamed('/settings/renewals'),
          ),
          _SettingsEntry(
            title: L10n.t('settings.deploy'),
            subtitle: L10n.t('settings.deploySub'),
            icon: Icons.rocket_launch_rounded,
            color: Palette.lavender,
            keywords: 'deploy docker compose app sekali ketuk pasang',
            onTap: () => Navigator.of(context).pushNamed('/settings/deploy'),
          ),
        ],
      ),
      _SettingsGroup(
        title: L10n.t('settings.group.ai'),
        entries: [
          _SettingsEntry(
            title: L10n.t('settings.aiOpenCode'),
            subtitle: _opencodeBusy
                ? L10n.t('opencode.installing')
                : L10n.t('settings.aiOpenCodeSub'),
            icon: Icons.auto_awesome_rounded,
            color: Palette.tangerineDeep,
            keywords: 'opencode install pasang ai chatbot server',
            trailing: _opencodeBusy
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : null,
            onTap: _opencodeBusy ? null : _installOpenCode,
          ),
          _SettingsEntry(
            title: L10n.t('settings.aiHermes'),
            subtitle: _hermes?.installed == true
                ? L10n.t('settings.aiHermesInstalled', {
                    'version': _hermes!.version,
                  })
                : L10n.t('settings.aiHermesMissing'),
            icon: Icons.smart_toy_rounded,
            color: Palette.lavender,
            keywords: 'hermes agent nousresearch install pasang ai',
            trailing: _hermes?.installed == true
                ? const Icon(Icons.chevron_right_rounded)
                : const Icon(Icons.download_rounded),
            onTap: _installHermes,
          ),
          _SettingsEntry(
            title: L10n.t('settings.aiPicker'),
            subtitle: L10n.t('settings.aiPickerSub'),
            icon: Icons.swap_horiz_rounded,
            color: Palette.sky,
            keywords: 'agen agent picker pilih opencode hermes',
            trailing: Switch(
              value: _agentAsk,
              onChanged: (value) async {
                await AgentPrefs.setAsk(value);
                if (!mounted) return;
                setState(() => _agentAsk = value);
              },
            ),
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
            title: L10n.t('push.title'),
            subtitle: L10n.t('push.subtitle'),
            icon: Icons.send_rounded,
            color: Palette.tangerineDeep,
            keywords: 'push alert ntfy telegram webhook',
            onTap: () => Navigator.of(context).pushNamed('/settings/push'),
          ),
          _SettingsEntry(
            title: 'Monitoring latar belakang',
            subtitle:
                'Interval ${state.monitorIntervalMinutes} menit • '
                'ambang CPU ${state.cpuThreshold}%, disk ${state.diskThreshold}%',
            icon: Icons.monitor_heart_rounded,
            color: Palette.sky,
            keywords:
                'monitoring latar belakang background interval ambang '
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
            onTap: () =>
                Navigator.of(context).pushNamed('/settings/diagnostics'),
          ),
        ],
      ),
      _SettingsGroup(
        title: L10n.t('settings.group.help'),
        entries: [
          _SettingsEntry(
            title: L10n.t('onboarding.replay'),
            subtitle: L10n.t('onboarding.replaySub'),
            icon: Icons.explore_rounded,
            color: Palette.lavender,
            keywords: 'panduan tur onboarding bantuan guide tour',
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => const OnboardingScreen(replay: true),
              ),
            ),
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

    return GlassScaffold(
      // Judul dan kolom cari berada di AppBar Scaffold (bukan sliver) supaya
      // benar-benar tetap di atas saat daftar setelan di-scroll.
      appBar: AppBar(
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
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 10,
                ),
              ),
            ),
          ),
        ),
      ),
      body: CustomScrollView(
        slivers: [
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
                      const Icon(
                        Icons.search_off_rounded,
                        size: 48,
                        color: Palette.inkSoft,
                      ),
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
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 2,
                    ),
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
                    Text(
                      profile?.name ?? 'VPS',
                      style: context.theme.textTheme.titleMedium,
                    ),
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
                    builder: (_) => const ServerSettingsScreen(),
                  ),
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
                  fontSize: 10.5,
                  fontWeight: FontWeight.w800,
                ),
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
  _SettingsGroup({required this.title, required this.entries, this.action});

  final String title;
  final List<_SettingsEntry> entries;
  final Widget? action;

  _SettingsGroup filter(String query) {
    if (query.isEmpty) return this;
    final matched = entries
        .where(
          (entry) =>
              entry.title.toLowerCase().contains(query) ||
              (entry.subtitle ?? '').toLowerCase().contains(query) ||
              entry.keywords.toLowerCase().contains(query),
        )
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
