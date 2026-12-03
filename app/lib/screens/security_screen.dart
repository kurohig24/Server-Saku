import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../core/l10n.dart';
import '../core/theme.dart';
import '../core/widgets.dart';
import '../data/ops_models.dart';
import '../services/firewall_service.dart';
import '../services/monitor_services.dart';
import '../state/app_state.dart';

class SecurityScreen extends StatefulWidget {
  const SecurityScreen({super.key});

  @override
  State<SecurityScreen> createState() => _SecurityScreenState();
}

class _SecurityScreenState extends State<SecurityScreen> {
  SecurityReport? _report;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _run();
  }

  Future<void> _run() async {
    setState(() => _loading = true);
    final state = context.read<AppState>();
    final report = await SecurityService(state.ssh).run();
    if (!mounted) return;
    setState(() {
      _report = report;
      _loading = false;
    });
  }

  Color get _scoreColor {
    final score = _report?.riskScore ?? 0;
    if (score >= 80) return Palette.pine;
    if (score >= 55) return Palette.tangerineDeep;
    return Palette.rose;
  }

  void _toast(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(text)),
    );
  }

  void _copy(String text) {
    Clipboard.setData(ClipboardData(text: text));
    _toast('Disalin ke clipboard.');
  }

  @override
  Widget build(BuildContext context) {
    final report = _report;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Panel keamanan'),
        actions: [
          IconButton(
            tooltip: 'Periksa ulang',
            onPressed: _loading ? null : _run,
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _run,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 40),
          children: [
            const PageHeader(
              eyebrow: 'Firewall, SSH, brute force',
              title: 'Panel keamanan',
              subtitle: 'UFW, fail2ban, login gagal, port terbuka, update.',
              icon: Icons.shield_rounded,
              accent: Palette.rose,
            ),
            const SizedBox(height: 20),
            if (_loading)
              const SoftCard(
                padding: EdgeInsets.all(24),
                child: Row(
                  children: [
                    SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                    SizedBox(width: 14),
                    Expanded(child: Text('Mengaudit keamanan server…')),
                  ],
                ),
              )
            else if (report?.error != null)
              SoftCard(
                padding: const EdgeInsets.all(16),
                color: Palette.rose.withValues(alpha: 0.10),
                child: Text(
                  report!.error!,
                  style: const TextStyle(color: Palette.rose),
                ),
              )
            else if (report != null) ...[
              SoftCard(
                padding: const EdgeInsets.all(18),
                child: Row(
                  children: [
                    SizedBox(
                      width: 78,
                      height: 78,
                      child: Stack(
                        alignment: Alignment.center,
                        children: [
                          SizedBox(
                            width: 78,
                            height: 78,
                            child: CircularProgressIndicator(
                              value: report.riskScore / 100,
                              strokeWidth: 8,
                              backgroundColor: context.border,
                              color: _scoreColor,
                            ),
                          ),
                          Text(
                            '${report.riskScore}',
                            style: context.theme.textTheme.titleLarge?.copyWith(
                              color: _scoreColor,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 18),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            report.riskScore >= 80
                                ? 'Konfigurasi cukup aman'
                                : report.riskScore >= 55
                                    ? 'Ada celah yang perlu ditutup'
                                    : 'Risiko keamanan tinggi',
                            style: context.theme.textTheme.titleMedium,
                          ),
                          const SizedBox(height: 4),
                          Text(
                            '${report.warnings.length} temuan • '
                            '${report.failedLogins24h} login gagal/24 jam',
                            style: context.theme.textTheme.bodySmall,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),
              _FirewallPanel(),
              const SizedBox(height: 12),
              _StatusCard(
                title: 'Fail2ban',
                icon: Icons.block_rounded,
                active: report.fail2banActive,
                detail: report.fail2banDetail.isEmpty
                    ? 'Tidak ada data.'
                    : report.fail2banDetail,
                activeLabel: report.fail2banActive ? 'Berjalan' : 'Tidak aktif',
              ),
              const SizedBox(height: 18),
              SectionHeader(
                title: 'SSH hardening',
                subtitle: 'Nilai dari sshd_config / sshd -T.',
              ),
              const SizedBox(height: 8),
              SoftCard(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                child: Column(
                  children: [
                    _InfoRow(
                      label: 'Login root',
                      value: report.sshRootLogin,
                      good: report.sshRootLogin.toLowerCase() != 'yes',
                    ),
                    const Divider(height: 1),
                    _InfoRow(
                      label: 'Password auth',
                      value: report.sshPasswordAuth,
                      good:
                          report.sshPasswordAuth.toLowerCase() != 'yes',
                    ),
                    const Divider(height: 1),
                    _InfoRow(
                      label: 'Update tertunda',
                      value: '${report.pendingUpdates} paket',
                      good: report.pendingUpdates == 0,
                    ),
                    const Divider(height: 1),
                    _InfoRow(
                      label: 'Reboot',
                      value: report.rebootRequired ? 'Diperlukan' : 'Tidak',
                      good: !report.rebootRequired,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),
              SectionHeader(
                title: 'Login terakhir',
                subtitle: 'Diambil dari perintah last.',
              ),
              const SizedBox(height: 8),
              SoftCard(
                padding: const EdgeInsets.all(14),
                child: report.lastLogins.isEmpty
                    ? Text(
                        L10n.t('common.empty'),
                        style: context.theme.textTheme.bodySmall,
                      )
                    : Column(
                        children: [
                          for (final line in report.lastLogins)
                            Padding(
                              padding: const EdgeInsets.symmetric(vertical: 3),
                              child: Row(
                                children: [
                                  const Icon(Icons.login_rounded,
                                      size: 14, color: Palette.pine),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      line,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: context.theme.textTheme.bodySmall,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                        ],
                      ),
              ),
              const SizedBox(height: 18),
              SectionHeader(
                title: 'Port terbuka',
                subtitle: '${report.openPorts.length} listener terdeteksi.',
                action: IconButton(
                  tooltip: 'Salin',
                  onPressed: () => _copy(report.openPorts.join('\n')),
                  icon: const Icon(Icons.copy_rounded, size: 18),
                ),
              ),
              const SizedBox(height: 8),
              SoftCard(
                padding: const EdgeInsets.all(14),
                child: report.openPorts.isEmpty
                    ? Text(
                        L10n.t('common.empty'),
                        style: context.theme.textTheme.bodySmall,
                      )
                    : Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          for (final line in report.openPorts.take(20))
                            Padding(
                              padding: const EdgeInsets.symmetric(vertical: 2),
                              child: Text(
                                line,
                                style: const TextStyle(
                                  fontFamily: 'monospace',
                                  fontSize: 10.5,
                                ),
                              ),
                            ),
                        ],
                      ),
              ),
              const SizedBox(height: 18),
              SectionHeader(
                title: 'Login gagal (24 jam)',
                subtitle: '${report.failedLogins24h} percobaan gagal.',
                action: IconButton(
                  tooltip: 'Salin',
                  onPressed: () =>
                      _copy(report.failedLoginSamples.join('\n')),
                  icon: const Icon(Icons.copy_rounded, size: 18),
                ),
              ),
              const SizedBox(height: 8),
              SoftCard(
                padding: const EdgeInsets.all(14),
                child: report.failedLoginSamples.isEmpty
                    ? Text(
                        'Tidak ada contoh login gagal.',
                        style: context.theme.textTheme.bodySmall,
                      )
                    : Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          for (final line in report.failedLoginSamples)
                            Padding(
                              padding: const EdgeInsets.symmetric(vertical: 2),
                              child: Text(
                                line,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontFamily: 'monospace',
                                  fontSize: 10.5,
                                ),
                              ),
                            ),
                        ],
                      ),
              ),
              if (report.warnings.isNotEmpty) ...[
                const SizedBox(height: 18),
                SectionHeader(title: 'Rekomendasi'),
                const SizedBox(height: 8),
                for (final warning in report.warnings)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: SoftCard(
                      padding: const EdgeInsets.all(13),
                      color: Palette.tangerine.withValues(alpha: 0.10),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Icon(Icons.warning_amber_rounded,
                              size: 17, color: Palette.tangerineDeep),
                          const SizedBox(width: 9),
                          Expanded(
                            child: Text(
                              warning,
                              style: context.theme.textTheme.bodySmall,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ],
          ],
        ),
      ),
    );
  }
}

/// Panel firewall interaktif: status UFW, daftar aturan, tambah aturan,
/// aktif/nonaktifkan, dan reset.
class _FirewallPanel extends StatefulWidget {
  const _FirewallPanel();

  @override
  State<_FirewallPanel> createState() => _FirewallPanelState();
}

class _FirewallPanelState extends State<_FirewallPanel> {
  FirewallStatus? _status;
  bool _loading = true;
  bool _busy = false;
  final TextEditingController _portCtrl = TextEditingController();
  final TextEditingController _protoCtrl = TextEditingController(text: 'tcp');

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  @override
  void dispose() {
    _portCtrl.dispose();
    _protoCtrl.dispose();
    super.dispose();
  }

  Future<void> _refresh() async {
    setState(() => _loading = true);
    await _load();
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _load() async {
    final status =
        await FirewallService(context.read<AppState>().ssh).check();
    if (!mounted) return;
    setState(() => _status = status);
  }

  Future<void> _runOp(Future<String> Function() op) async {
    setState(() => _busy = true);
    try {
      await op();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(L10n.t('firewall.done'))),
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(L10n.t('common.failed', {'error': 'koneksi'}))),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
    await _load();
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _confirmReset() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(L10n.t('firewall.reset')),
        content: Text(L10n.t('firewall.resetConfirm')),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(L10n.t('common.cancel')),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Palette.rose),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(L10n.t('common.run')),
          ),
        ],
      ),
    );
    if (ok == true) {
      await _runOp(() => FirewallService(context.read<AppState>().ssh).reset());
    }
  }

  Future<void> _applyAllow() async {
    final port = int.tryParse(_portCtrl.text.trim());
    final proto = _protoCtrl.text.trim().toLowerCase();
    if (port == null || port < 1 || port > 65535) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(L10n.t('firewall.invalid'))),
      );
      return;
    }
    final protocol = proto.isEmpty ? 'tcp' : proto;
    await _runOp(
      () => FirewallService(context.read<AppState>().ssh).allow(
            port: port,
            protocol: protocol,
          ),
    );
  }

  Future<void> _applyDeny() async {
    final port = int.tryParse(_portCtrl.text.trim());
    final proto = _protoCtrl.text.trim().toLowerCase();
    if (port == null || port < 1 || port > 65535) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(L10n.t('firewall.invalid'))),
      );
      return;
    }
    final protocol = proto.isEmpty ? 'tcp' : proto;
    await _runOp(
      () => FirewallService(context.read<AppState>().ssh).deny(
            port: port,
            protocol: protocol,
          ),
    );
  }

  Color get _statusColor {
    final status = _status;
    if (status == null) return Palette.inkSoft;
    if (status.backend == 'ufw') return status.active ? Palette.pine : Palette.rose;
    if (status.backend == 'firewalld') {
      return status.active ? Palette.pine : Palette.rose;
    }
    return Palette.inkSoft;
  }

  String get _backendLabel {
    final status = _status;
    if (status == null) return '';
    switch (status.backend) {
      case 'ufw':
        return L10n.t('firewall.backendUfw');
      case 'firewalld':
        return L10n.t('firewall.backendFirewalld');
      default:
        return L10n.t('firewall.backendMissing');
    }
  }

  String get _activeLabel {
    final status = _status;
    if (status == null) return '';
    switch (status.backend) {
      case 'none':
        return L10n.t('firewall.disabled');
      case 'ufw':
        return status.active ? L10n.t('common.active') : L10n.t('firewall.inactive');
      case 'firewalld':
        return status.active ? L10n.t('common.active') : L10n.t('firewall.inactive');
      default:
        return '';
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (_loading)
          SoftCard(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
                SizedBox(width: 14),
                Expanded(
                  child: Text(L10n.t('common.loading')),
                ),
              ],
            ),
          )
        else if (_status == null)
          SoftCard(
            padding: const EdgeInsets.all(16),
            child: Text(L10n.t('common.empty')),
          )
        else ...[
          SoftCard(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    IconBadge(
                      icon: Icons.local_fire_department_rounded,
                      color: _statusColor,
                      size: 40,
                      radius: 13,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            L10n.t('firewall.title'),
                            style: context.theme.textTheme.titleSmall,
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '$_backendLabel • ${L10n.t('firewall.installed')} firewall',
                            style: context.theme.textTheme.bodySmall,
                          ),
                        ],
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 9,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: _statusColor.withValues(alpha: 0.13),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        _activeLabel,
                        style: TextStyle(
                          fontSize: 9.5,
                          fontWeight: FontWeight.w800,
                          color: _statusColor,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Text(
                  _status!.detail,
                  maxLines: 8,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontFamily: 'monospace',
                    fontSize: 10.5,
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    FilledButton.icon(
                      onPressed: _busy ? null : () => _refresh(),
                      icon: const Icon(Icons.refresh_rounded),
                      label: Text(L10n.t('common.refresh')),
                      style: FilledButton.styleFrom(
                        backgroundColor: Palette.tangerine,
                      ),
                    ),
                    if (_status!.backend == 'ufw') ...[
                      const SizedBox(width: 8),
                      FilledButton.icon(
                        onPressed: _busy ? null : () async {
                          await _runOp(
                            () => FirewallService(context.read<AppState>().ssh).enable(),
                          );
                        },
                        icon: const Icon(Icons.lock_rounded),
                        label: Text(L10n.t('firewall.enable')),
                        style: FilledButton.styleFrom(
                          backgroundColor: Palette.pine,
                        ),
                      ),
                      const SizedBox(width: 8),
                      FilledButton.icon(
                        onPressed: _busy ? null : () async {
                          final ok = await showDialog<bool>(
                            context: context,
                            builder: (ctx) => AlertDialog(
                              title: Text(L10n.t('firewall.disable')),
                              content: const Text(
                                  'Nonaktifkan firewall? Port terbuka akan bisa diakses langsung.'),
                              actions: [
                                TextButton(
                                  onPressed: () => Navigator.pop(ctx, false),
                                  child: Text(L10n.t('common.cancel')),
                                ),
                                FilledButton(
                                  style: FilledButton.styleFrom(
                                      backgroundColor: Palette.rose),
                                  onPressed: () => Navigator.pop(ctx, true),
                                  child: Text(L10n.t('common.run')),
                                ),
                              ],
                            ),
                          );
                          if (ok == true) {
                            await _runOp(
                              () => FirewallService(context.read<AppState>().ssh).disable(),
                            );
                          }
                        },
                        icon: const Icon(Icons.lock_open_rounded),
                        label: Text(L10n.t('firewall.disable')),
                        style: FilledButton.styleFrom(
                          backgroundColor: Palette.rose,
                        ),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          SectionHeader(
            title: L10n.t('firewall.rules'),
            subtitle: 'Aturan yang sedang berlaku.',
          ),
          const SizedBox(height: 8),
          SoftCard(
            padding: const EdgeInsets.all(14),
            child: _status!.rules.isEmpty
                ? Text(
                    L10n.t('firewall.empty'),
                    style: context.theme.textTheme.bodySmall,
                  )
                : Column(
                    children: [
                      for (final rule in _status!.rules)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 4),
                          child: Row(
                            children: [
                              Icon(
                                rule.action == 'allow'
                                    ? Icons.check_circle_rounded
                                    : Icons.block_rounded,
                                size: 15,
                                color: rule.action == 'allow'
                                    ? Palette.pine
                                    : Palette.rose,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  '${rule.port}/${rule.protocol} • ${rule.action.toUpperCase()}',
                                  style: const TextStyle(
                                    fontFamily: 'monospace',
                                    fontSize: 11,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
          ),
          const SizedBox(height: 18),
          SectionHeader(
            title: L10n.t('firewall.add'),
            subtitle: L10n.t('firewall.addSub'),
          ),
          const SizedBox(height: 8),
          SoftCard(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TextField(
                  controller: _portCtrl,
                  keyboardType: TextInputType.number,
                  decoration: InputDecoration(
                    labelText: 'Port',
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _protoCtrl,
                  keyboardType: TextInputType.text,
                  decoration: InputDecoration(
                    labelText: 'Protocol (tcp/udp)',
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      child: FilledButton(
                        onPressed: _busy ? null : _applyAllow,
                        child: Text(L10n.t('firewall.allow')),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: FilledButton(
                        onPressed: _busy ? null : _applyDeny,
                        style: FilledButton.styleFrom(backgroundColor: Palette.rose),
                        child: Text(L10n.t('firewall.deny')),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          if (_status!.backend == 'ufw') ...[
            const SizedBox(height: 18),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton(
                onPressed: _busy ? null : _confirmReset,
                child: Text(L10n.t('firewall.reset')),
              ),
            ),
          ],
        ],
      ],
    );
  }
}

class _StatusCard extends StatelessWidget {
  final String title;
  final IconData icon;
  final bool active;
  final String detail;
  final String activeLabel;

  const _StatusCard({
    required this.title,
    required this.icon,
    required this.active,
    required this.detail,
    required this.activeLabel,
  });

  @override
  Widget build(BuildContext context) {
    final color = active ? Palette.pine : Palette.rose;
    return SoftCard(
      padding: const EdgeInsets.all(15),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              IconBadge(icon: icon, color: color, size: 40, radius: 13),
              const SizedBox(width: 12),
              Expanded(
                child: Text(title, style: context.theme.textTheme.titleSmall),
              ),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.13),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  activeLabel,
                  style: TextStyle(
                    fontSize: 9.5,
                    fontWeight: FontWeight.w800,
                    color: color,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            detail,
            maxLines: 6,
            overflow: TextOverflow.ellipsis,
            style: context.theme.textTheme.bodySmall?.copyWith(
              fontFamily: 'monospace',
              fontSize: 10.5,
            ),
          ),
        ],
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  final String label;
  final String value;
  final bool good;

  const _InfoRow({
    required this.label,
    required this.value,
    required this.good,
  });

  @override
  Widget build(BuildContext context) {
    return ListTile(
      contentPadding: EdgeInsets.zero,
      dense: true,
      title: Text(label),
      trailing: Text(
        value,
        style: TextStyle(
          fontSize: 11.5,
          fontWeight: FontWeight.w800,
          color: good ? Palette.pine : Palette.rose,
        ),
      ),
    );
  }
}
