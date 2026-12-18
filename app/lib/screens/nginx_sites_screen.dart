import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/confirm.dart';
import '../core/format.dart';
import '../core/l10n.dart';
import '../core/theme.dart';
import '../core/widgets.dart';
import '../services/nginx_service.dart';
import '../services/ssl_auto_service.dart';
import '../state/app_state.dart';

class NginxSitesScreen extends StatefulWidget {
  const NginxSitesScreen({super.key});

  @override
  State<NginxSitesScreen> createState() => _NginxSitesScreenState();
}

class _NginxSitesScreenState extends State<NginxSitesScreen> {
  List<NginxSite> _sites = const [];
  bool _loading = true;
  bool _available = true;
  String? _error;
  String? _busy;

  NginxService get _service => NginxService(context.read<AppState>().ssh);

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final state = context.read<AppState>();
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final available = await _service.available();
      if (!available) {
        if (!mounted) return;
        setState(() {
          _available = false;
          _sites = const [];
          _loading = false;
        });
        return;
      }
      final sites = await _service.sites();
      if (!mounted) return;
      setState(() {
        _available = true;
        _sites = sites;
        _loading = false;
      });
      state.audit.log(
        'Nginx: muat daftar vhost',
        '${sites.length} situs',
        server: state.serverKey,
        risk: 'safe',
      );
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = errText(e);
        _loading = false;
      });
    }
  }

  Future<void> _reload() async {
    final state = context.read<AppState>();
    setState(() => _busy = '__reload__');
    try {
      final output = await _service.reload();
      await state.audit.log(
        'Nginx: reload',
        output,
        server: state.serverKey,
        risk: 'warn',
      );
      if (!mounted) return;
      snack(context, L10n.t('nginx.reloaded'));
      await _load();
    } catch (e) {
      if (!mounted) return;
      snack(context, '${L10n.t('nginx.reloadTest')}\n${errText(e)}');
    } finally {
      if (mounted) setState(() => _busy = null);
    }
  }

  Future<void> _toggle(NginxSite site, bool value) async {
    if (!site.managed) {
      snack(context, L10n.t('nginx.managedNote'));
      return;
    }
    final ok = await confirmRisk(
      context,
      title: L10n.t(value ? 'nginx.enableTitle' : 'nginx.disableTitle'),
      body: L10n.t('nginx.toggleBody', {
        'name': site.displayName,
        'action': L10n.t(value ? 'nginx.enableWord' : 'nginx.disableWord'),
      }),
      confirmLabel: value ? L10n.t('nginx.enabled') : L10n.t('nginx.disabled'),
      destructive: !value,
    );
    if (!ok || !mounted) return;
    final state = context.read<AppState>();
    setState(() => _busy = site.path);
    try {
      await _service.setEnabled(site, value);
      await _service.reload();
      await state.audit.log(
        'Nginx: ${value ? 'aktifkan' : 'nonaktifkan'} ${site.displayName}',
        site.path,
        server: state.serverKey,
        risk: 'warn',
      );
      if (!mounted) return;
      await _load();
    } catch (e) {
      if (!mounted) return;
      snack(context, L10n.t('common.failed', {'error': errText(e)}));
      await _load();
    } finally {
      if (mounted) setState(() => _busy = null);
    }
  }

  Future<void> _delete(NginxSite site) async {
    if (!site.managed) {
      snack(context, L10n.t('nginx.managedNote'));
      return;
    }
    final ok = await confirmRisk(
      context,
      title: L10n.t('nginx.deleteTitle'),
      body: L10n.t('nginx.deleteBody', {'name': site.displayName}),
      confirmLabel: L10n.t('common.delete'),
    );
    if (!ok || !mounted) return;
    final state = context.read<AppState>();
    setState(() => _busy = site.path);
    try {
      await _service.delete(site);
      await _service.reload();
      await state.audit.log(
        'Nginx: hapus ${site.displayName}',
        site.path,
        server: state.serverKey,
        risk: 'danger',
      );
      if (!mounted) return;
      snack(context, L10n.t('nginx.deleted', {'name': site.displayName}));
      await _load();
    } catch (e) {
      if (!mounted) return;
      snack(context, L10n.t('common.failed', {'error': errText(e)}));
      await _load();
    } finally {
      if (mounted) setState(() => _busy = null);
    }
  }

  Future<void> _add() async {
    List<String> sockets = const [];
    try {
      sockets = await _service.phpSockets();
    } catch (_) {}
    if (!mounted) return;
    final result = await showModalBottomSheet<_AddSiteResult>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => _AddSiteSheet(phpSockets: sockets),
    );
    if (result == null || !mounted) return;
    final state = context.read<AppState>();
    setState(() => _busy = '__add__');
    try {
      if (result.type == 'proxy') {
        await _service.addProxySite(
          domain: result.domain,
          upstream: result.upstream,
          websocket: result.websocket,
        );
      } else {
        await _service.addStaticSite(
          domain: result.domain,
          php: result.type == 'php',
          phpSocket: result.phpSocket,
        );
      }
      await state.audit.log(
        'Nginx: tambah ${result.type} ${result.domain}',
        result.type == 'proxy'
            ? '${result.domain} → ${result.upstream}'
            : 'situs ${result.type} dibuat',
        server: state.serverKey,
        risk: 'warn',
      );
      var sslError = '';
      if (result.ssl) {
        try {
          await SslAutoService(
            state.ssh,
          ).issue(domain: result.domain, email: result.email);
          await state.audit.log(
            'SSL: terbitkan ${result.domain}',
            'Let\'s Encrypt aktif',
            server: state.serverKey,
            risk: 'warn',
          );
        } catch (e) {
          sslError = errText(e);
        }
      }
      if (!mounted) return;
      if (sslError.isNotEmpty) {
        snack(context, L10n.t('nginx.sslFailed', {'error': sslError}));
      } else if (result.ssl) {
        snack(
          context,
          '${L10n.t('nginx.created', {'domain': result.domain})} '
          '${L10n.t('nginx.sslDone', {'domain': result.domain})}',
        );
      } else {
        snack(context, L10n.t('nginx.created', {'domain': result.domain}));
      }
      await _load();
    } catch (e) {
      if (!mounted) return;
      snack(context, L10n.t('common.failed', {'error': errText(e)}));
    } finally {
      if (mounted) setState(() => _busy = null);
    }
  }

  Future<String?> _askSslEmail(String domain) async {
    final controller = TextEditingController();
    final result = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: ctx.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
        title: Text(L10n.t('nginx.sslPrompt', {'domain': domain})),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              L10n.t('nginx.sslPromptBody'),
              style: ctx.theme.textTheme.bodySmall,
            ),
            const SizedBox(height: 12),
            TextField(
              controller: controller,
              keyboardType: TextInputType.emailAddress,
              decoration: InputDecoration(
                labelText: L10n.t('nginx.sslAskEmail'),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(L10n.t('common.cancel')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, controller.text.trim()),
            child: Text(L10n.t('nginx.sslInstall')),
          ),
        ],
      ),
    );
    controller.dispose();
    return result;
  }

  Future<void> _ssl(NginxSite site) async {
    if (site.domains.isEmpty) return;
    final domain = site.domains.first;
    final email = await _askSslEmail(domain);
    if (email == null || !mounted) return;
    final state = context.read<AppState>();
    setState(() => _busy = '__ssl__');
    try {
      await SslAutoService(state.ssh).issue(domain: domain, email: email);
      await state.audit.log(
        'SSL: terbitkan $domain',
        'Let\'s Encrypt aktif',
        server: state.serverKey,
        risk: 'warn',
      );
      if (!mounted) return;
      snack(context, L10n.t('nginx.sslDone', {'domain': domain}));
      await _load();
    } catch (e) {
      if (!mounted) return;
      snack(context, L10n.t('common.failed', {'error': errText(e)}));
    } finally {
      if (mounted) setState(() => _busy = null);
    }
  }

  Future<void> _logs(NginxSite site) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => FractionallySizedBox(
        heightFactor: 0.88,
        child: _SiteLogsSheet(site: site, service: _service),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return GlassScaffold(
      appBar: AppBar(
        actions: [
          IconButton(
            tooltip: L10n.t('nginx.reload'),
            onPressed: _busy == null ? _reload : null,
            icon: _busy == '__reload__'
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      floatingActionButton: _available
          ? FloatingActionButton.extended(
              onPressed: _busy == null ? _add : null,
              icon: const Icon(Icons.add_link_rounded),
              label: Text(L10n.t('nginx.add')),
            )
          : null,
      body: RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 100),
          children: [
            PageHeader(
              eyebrow: 'nginx -T',
              title: L10n.t('nginx.title'),
              subtitle: L10n.t('nginx.subtitle'),
              icon: Icons.dns_rounded,
              accent: Palette.pine,
            ),
            const SizedBox(height: 12),
            SoftCard(
              padding: const EdgeInsets.all(14),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(
                    Icons.info_outline_rounded,
                    size: 18,
                    color: Palette.sky,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      L10n.t('nginx.managedNote'),
                      style: context.theme.textTheme.bodySmall,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 220),
              child: _loading
                  ? const SkeletonCard(key: ValueKey('loading'), lines: 5)
                  : _error != null
                  ? SoftCard(
                      key: const ValueKey('error'),
                      padding: const EdgeInsets.all(18),
                      child: Column(
                        children: [
                          Text(_error!, textAlign: TextAlign.center),
                          const SizedBox(height: 12),
                          FilledButton.tonalIcon(
                            onPressed: _load,
                            icon: const Icon(Icons.refresh_rounded),
                            label: Text(L10n.t('common.retry')),
                          ),
                        ],
                      ),
                    )
                  : !_available
                  ? SoftCard(
                      key: const ValueKey('missing'),
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        children: [
                          const Icon(
                            Icons.dns_rounded,
                            size: 38,
                            color: Palette.pine,
                          ),
                          const SizedBox(height: 10),
                          Text(
                            L10n.t('ops.unavailable'),
                            style: context.theme.textTheme.titleMedium,
                          ),
                          const SizedBox(height: 6),
                          Text(
                            L10n.t('store.sudoNote'),
                            textAlign: TextAlign.center,
                            style: context.theme.textTheme.bodySmall,
                          ),
                        ],
                      ),
                    )
                  : _sites.isEmpty
                  ? SoftCard(
                      key: const ValueKey('empty'),
                      padding: const EdgeInsets.all(24),
                      child: Center(
                        child: Text(
                          L10n.t('nginx.empty'),
                          textAlign: TextAlign.center,
                        ),
                      ),
                    )
                  : Column(
                      key: const ValueKey('list'),
                      children: [
                        for (final site in _sites) ...[
                          _SiteCard(
                            site: site,
                            busy: _busy == site.path,
                            enabled: _busy == null,
                            onToggle: (value) => _toggle(site, value),
                            onDelete: () => _delete(site),
                            onLogs: () => _logs(site),
                            onSsl: () => _ssl(site),
                          ),
                          const SizedBox(height: 12),
                        ],
                      ],
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SiteCard extends StatelessWidget {
  const _SiteCard({
    required this.site,
    required this.busy,
    required this.enabled,
    required this.onToggle,
    required this.onDelete,
    required this.onLogs,
    required this.onSsl,
  });

  final NginxSite site;
  final bool busy;
  final bool enabled;
  final ValueChanged<bool> onToggle;
  final VoidCallback onDelete;
  final VoidCallback onLogs;
  final VoidCallback onSsl;

  @override
  Widget build(BuildContext context) {
    return SoftCard(
      padding: const EdgeInsets.fromLTRB(14, 14, 6, 14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          IconBadge(
            icon: site.isProxy
                ? Icons.alt_route_rounded
                : site.isPhp
                ? Icons.data_object_rounded
                : Icons.folder_rounded,
            color: site.enabled ? Palette.pine : Palette.inkSoft,
            size: 44,
            radius: 14,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        site.displayName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: context.theme.textTheme.titleMedium,
                      ),
                    ),
                    const SizedBox(width: 6),
                    _Pill(
                      label: L10n.t(
                        site.enabled ? 'nginx.enabled' : 'nginx.disabled',
                      ),
                      color: site.enabled ? Palette.pine : Palette.rose,
                    ),
                  ],
                ),
                if (site.domains.length > 1) ...[
                  const SizedBox(height: 2),
                  Text(
                    site.domains.skip(1).join(', '),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: context.theme.textTheme.bodySmall,
                  ),
                ],
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  children: [
                    if (site.proxyTarget != null)
                      _Pill(label: site.proxyTarget!, color: Palette.sky),
                    if (site.root != null)
                      _Pill(label: site.root!, color: Palette.tangerineDeep),
                    if (site.ports.isNotEmpty)
                      _Pill(
                        label: site.ports.join(', '),
                        color: Palette.lavender,
                      ),
                    _Pill(
                      label: L10n.t('nginx.${site.kind}'),
                      color: site.isProxy
                          ? Palette.pine
                          : site.isPhp
                          ? Palette.sky
                          : Palette.inkSoft,
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  site.path,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: context.theme.textTheme.bodySmall?.copyWith(
                    fontSize: 10,
                    color: context.textSoft,
                  ),
                ),
              ],
            ),
          ),
          Column(
            children: [
              if (busy)
                const Padding(
                  padding: EdgeInsets.all(12),
                  child: SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                )
              else
                Switch.adaptive(
                  value: site.enabled,
                  onChanged: enabled && site.managed ? onToggle : null,
                ),
              PopupMenuButton<String>(
                enabled: enabled && site.managed,
                tooltip: L10n.t('common.more'),
                onSelected: (value) {
                  if (value == 'delete') onDelete();
                  if (value == 'logs') onLogs();
                  if (value == 'ssl') onSsl();
                },
                itemBuilder: (_) => [
                  PopupMenuItem(
                    value: 'logs',
                    child: Text(L10n.t('nginx.logs')),
                  ),
                  if (site.domains.isNotEmpty)
                    PopupMenuItem(
                      value: 'ssl',
                      child: Text(L10n.t('nginx.sslInstall')),
                    ),
                  PopupMenuItem(
                    value: 'delete',
                    child: Text(L10n.t('common.delete')),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Pill extends StatelessWidget {
  const _Pill({required this.label, required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 10,
          fontWeight: FontWeight.w800,
          color: color,
        ),
      ),
    );
  }
}

class _AddSiteResult {
  final String type;
  final String domain;
  final String upstream;
  final String? phpSocket;
  final bool websocket;
  final bool ssl;
  final String email;

  const _AddSiteResult({
    required this.type,
    required this.domain,
    this.upstream = '',
    this.phpSocket,
    this.websocket = true,
    this.ssl = false,
    this.email = '',
  });
}

class _AddSiteSheet extends StatefulWidget {
  const _AddSiteSheet({this.phpSockets = const []});

  final List<String> phpSockets;

  @override
  State<_AddSiteSheet> createState() => _AddSiteSheetState();
}

class _AddSiteSheetState extends State<_AddSiteSheet> {
  final _domain = TextEditingController();
  final _upstream = TextEditingController();
  final _email = TextEditingController();
  String _type = 'proxy';
  String? _phpSocket;
  bool _websocket = true;
  bool _ssl = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _phpSocket = widget.phpSockets.isNotEmpty ? widget.phpSockets.first : null;
  }

  @override
  void dispose() {
    _domain.dispose();
    _upstream.dispose();
    _email.dispose();
    super.dispose();
  }

  void _submit() {
    final domain = _domain.text.trim().toLowerCase();
    final upstream = _upstream.text.trim();
    if (!NginxService.isValidDomain(domain)) {
      setState(() => _error = L10n.t('nginx.invalidDomain'));
      return;
    }
    if (_type == 'proxy' && !NginxService.isValidUpstream(upstream)) {
      setState(() => _error = L10n.t('nginx.invalidUpstream'));
      return;
    }
    if (_type == 'php' && (_phpSocket == null || _phpSocket!.isEmpty)) {
      setState(() => _error = L10n.t('nginx.phpNone'));
      return;
    }
    Navigator.of(context).pop(
      _AddSiteResult(
        type: _type,
        domain: domain,
        upstream: upstream,
        phpSocket: _phpSocket,
        websocket: _websocket,
        ssl: _ssl,
        email: _email.text.trim(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.viewInsetsOf(context).bottom;
    final rootDomain = _domain.text.trim().isEmpty
        ? 'domainmu.com'
        : _domain.text.trim().toLowerCase();
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 4, 20, 20 + bottom),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              L10n.t('nginx.addTitle'),
              style: context.theme.textTheme.titleLarge,
            ),
            const SizedBox(height: 4),
            Text(
              L10n.t('nginx.addHint'),
              style: context.theme.textTheme.bodySmall,
            ),
            const SizedBox(height: 12),
            Text(
              L10n.t('nginx.type'),
              style: context.theme.textTheme.labelMedium,
            ),
            const SizedBox(height: 6),
            SizedBox(
              width: double.infinity,
              child: SegmentedButton<String>(
                showSelectedIcon: false,
                style: const ButtonStyle(
                  visualDensity: VisualDensity.compact,
                  textStyle: WidgetStatePropertyAll(
                    TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                  ),
                ),
                segments: [
                  ButtonSegment(
                    value: 'proxy',
                    label: Text(L10n.t('nginx.typeProxy')),
                  ),
                  ButtonSegment(
                    value: 'static',
                    label: Text(L10n.t('nginx.typeStatic')),
                  ),
                  ButtonSegment(
                    value: 'php',
                    label: Text(L10n.t('nginx.typePhp')),
                  ),
                ],
                selected: {_type},
                onSelectionChanged: (values) =>
                    setState(() => _type = values.first),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _domain,
              keyboardType: TextInputType.url,
              autocorrect: false,
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                labelText: L10n.t('nginx.domain'),
                hintText: 'app.example.com',
              ),
            ),
            const SizedBox(height: 12),
            if (_type == 'proxy') ...[
              TextField(
                controller: _upstream,
                keyboardType: TextInputType.url,
                autocorrect: false,
                decoration: InputDecoration(
                  labelText: L10n.t('nginx.upstream'),
                  hintText: L10n.t('nginx.upstreamHint'),
                ),
              ),
              const SizedBox(height: 6),
              SwitchListTile.adaptive(
                contentPadding: EdgeInsets.zero,
                value: _websocket,
                onChanged: (value) => setState(() => _websocket = value),
                title: Text(L10n.t('nginx.websocket')),
                subtitle: Text(
                  L10n.t('nginx.websocketSub'),
                  style: context.theme.textTheme.bodySmall,
                ),
              ),
            ] else if (_type == 'php') ...[
              if (widget.phpSockets.isEmpty)
                SoftCard(
                  padding: const EdgeInsets.all(12),
                  color: Palette.peach.withValues(alpha: 0.22),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.warning_amber_rounded,
                        color: Palette.tangerineDeep,
                        size: 18,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          L10n.t('nginx.phpNone'),
                          style: context.theme.textTheme.bodySmall,
                        ),
                      ),
                    ],
                  ),
                )
              else
                DropdownButtonFormField<String>(
                  initialValue: _phpSocket,
                  decoration: InputDecoration(
                    labelText: L10n.t('nginx.phpVersion'),
                  ),
                  items: [
                    for (final socket in widget.phpSockets)
                      DropdownMenuItem(
                        value: socket,
                        child: Text(
                          '${NginxService.phpLabel(socket)} · $socket',
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                  ],
                  onChanged: (value) => setState(() => _phpSocket = value),
                ),
              const SizedBox(height: 8),
              Text(
                L10n.t('nginx.rootNote', {'domain': rootDomain}),
                style: context.theme.textTheme.bodySmall,
              ),
            ] else ...[
              Text(
                L10n.t('nginx.rootNote', {'domain': rootDomain}),
                style: context.theme.textTheme.bodySmall,
              ),
            ],
            const SizedBox(height: 6),
            SwitchListTile.adaptive(
              contentPadding: EdgeInsets.zero,
              value: _ssl,
              onChanged: (value) => setState(() => _ssl = value),
              secondary: const Icon(
                Icons.verified_user_rounded,
                color: Palette.sky,
              ),
              title: Text(L10n.t('nginx.sslAuto')),
              subtitle: Text(
                L10n.t('nginx.sslAutoSub'),
                style: context.theme.textTheme.bodySmall,
              ),
            ),
            if (_ssl) ...[
              const SizedBox(height: 4),
              TextField(
                controller: _email,
                keyboardType: TextInputType.emailAddress,
                decoration: InputDecoration(labelText: L10n.t('nginx.email')),
              ),
            ],
            if (_error != null) ...[
              const SizedBox(height: 8),
              Text(
                _error!,
                style: const TextStyle(color: Palette.rose, fontSize: 12),
              ),
            ],
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => Navigator.pop(context),
                    child: Text(L10n.t('common.cancel')),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: FilledButton(
                    onPressed: _submit,
                    child: Text(L10n.t('common.save')),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _SiteLogsSheet extends StatefulWidget {
  const _SiteLogsSheet({required this.site, required this.service});

  final NginxSite site;
  final NginxService service;

  @override
  State<_SiteLogsSheet> createState() => _SiteLogsSheetState();
}

class _SiteLogsSheetState extends State<_SiteLogsSheet> {
  NginxSiteLogs? _logs;
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final logs = await widget.service.siteLogs(widget.site);
      if (!mounted) return;
      setState(() {
        _logs = logs;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = errText(e);
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final name = widget.site.displayName;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    L10n.t('nginx.logsTitle', {'name': name}),
                    style: context.theme.textTheme.titleMedium,
                  ),
                ),
                IconButton(
                  tooltip: L10n.t('common.refresh'),
                  onPressed: _loading ? null : _load,
                  icon: const Icon(Icons.refresh_rounded),
                ),
              ],
            ),
            if (_loading)
              const Expanded(child: Center(child: CircularProgressIndicator()))
            else if (_error != null)
              Expanded(
                child: Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(_error!, textAlign: TextAlign.center),
                      const SizedBox(height: 10),
                      FilledButton.tonalIcon(
                        onPressed: _load,
                        icon: const Icon(Icons.refresh_rounded),
                        label: Text(L10n.t('common.retry')),
                      ),
                    ],
                  ),
                ),
              )
            else
              Expanded(
                child: ListView(
                  children: [
                    _LogBlock(
                      title: L10n.t('nginx.logsAccess'),
                      text: _logs?.access ?? '',
                    ),
                    const SizedBox(height: 14),
                    _LogBlock(
                      title: L10n.t('nginx.logsError'),
                      text: _logs?.error ?? '',
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _LogBlock extends StatelessWidget {
  const _LogBlock({required this.title, required this.text});

  final String title;
  final String text;

  @override
  Widget build(BuildContext context) {
    final body = text.trim();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: context.theme.textTheme.titleSmall),
        const SizedBox(height: 6),
        SoftCard(
          padding: const EdgeInsets.all(12),
          child: SizedBox(
            width: double.infinity,
            child: body.isEmpty
                ? Text(
                    L10n.t('nginx.logsEmpty'),
                    style: context.theme.textTheme.bodySmall,
                  )
                : SelectableText(
                    body,
                    style: const TextStyle(
                      fontFamily: 'monospace',
                      fontSize: 10.5,
                      height: 1.45,
                    ),
                  ),
          ),
        ),
      ],
    );
  }
}
