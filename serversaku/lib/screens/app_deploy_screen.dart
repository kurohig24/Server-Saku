import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../core/confirm.dart';
import '../core/format.dart';
import '../core/l10n.dart';
import '../core/theme.dart';
import '../core/widgets.dart';
import '../data/deploy_models.dart';
import '../services/deploy_service.dart';
import '../services/nginx_service.dart';
import '../state/app_state.dart';

Color _categoryColor(DeployCategory category) {
  return switch (category) {
    DeployCategory.website => Palette.pine,
    DeployCategory.tools => Palette.sky,
    DeployCategory.monitoring => Palette.tangerineDeep,
    DeployCategory.automation => Palette.lavender,
    DeployCategory.devops => Palette.rose,
  };
}

String _stepLabel(String key) {
  return switch (key) {
    'compose' => L10n.t('deploy.stepCompose'),
    'up' => L10n.t('deploy.stepUp'),
    'proxy' => L10n.t('deploy.stepProxy'),
    'ssl' => L10n.t('deploy.stepSsl'),
    _ => key,
  };
}

class _DeployConfig {
  final int port;
  final String domain;
  final bool proxy;
  final bool ssl;
  final String email;

  const _DeployConfig({
    required this.port,
    this.domain = '',
    this.proxy = false,
    this.ssl = false,
    this.email = '',
  });
}

class AppDeployScreen extends StatefulWidget {
  const AppDeployScreen({super.key});

  @override
  State<AppDeployScreen> createState() => _AppDeployScreenState();
}

class _AppDeployScreenState extends State<AppDeployScreen> {
  late final DeployService _service;
  DeployEnvironment? _env;
  bool _loading = true;
  bool _busy = false;
  DeployCategory? _filter;

  @override
  void initState() {
    super.initState();
    _service = DeployService(context.read<AppState>().ssh);
    _load();
  }

  Future<void> _load() async {
    if (!mounted) return;
    setState(() => _loading = true);
    try {
      final env = await _service.inspect();
      if (!mounted) return;
      setState(() {
        _env = env;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _env = DeployEnvironment(
          dockerAvailable: false,
          composeAvailable: false,
          error: errText(e),
        );
        _loading = false;
      });
    }
  }

  Future<void> _configure(DeployApp app) async {
    final env = _env;
    if (env == null || _busy) return;
    final config = await showModalBottomSheet<_DeployConfig>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => _DeploySheet(app: app, env: env),
    );
    if (config == null || !mounted) return;
    await _deploy(app, config);
  }

  Future<void> _deploy(DeployApp app, _DeployConfig config) async {
    if (_busy) return;
    final state = context.read<AppState>();
    final progress = ValueNotifier<String>(
      L10n.t('deploy.running', {'name': app.name}),
    );
    setState(() => _busy = true);
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => PopScope(
        canPop: false,
        child: AlertDialog(
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SizedBox(
                width: 28,
                height: 28,
                child: CircularProgressIndicator(strokeWidth: 2.5),
              ),
              const SizedBox(height: 16),
              Text(app.name, style: Theme.of(context).textTheme.titleMedium),
              const SizedBox(height: 6),
              ValueListenableBuilder<String>(
                valueListenable: progress,
                builder: (_, value, __) => Text(
                  value,
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ),
            ],
          ),
        ),
      ),
    );
    try {
      final outcome = await _service.deploy(
        app,
        port: config.port,
        domain: config.domain,
        proxy: config.proxy,
        ssl: config.ssl,
        email: config.email,
        onLog: (step) => progress.value = _stepLabel(step),
      );
      if (!mounted) return;
      Navigator.of(context, rootNavigator: true).pop();
      await state.audit.log(
        'Deploy: ${app.name}',
        config.domain.isNotEmpty
            ? '${config.domain} → 127.0.0.1:${config.port}'
            : '127.0.0.1:${config.port}',
        server: state.serverKey,
        risk: 'danger',
      );
      if (!mounted) return;
      await _load();
      if (!mounted) return;
      await showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        showDragHandle: true,
        builder: (_) => _DeployResultSheet(outcome: outcome),
      );
    } catch (e) {
      if (!mounted) return;
      Navigator.of(context, rootNavigator: true).pop();
      if (!mounted) return;
      await showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text(L10n.t('common.failed', {'error': app.name})),
          content: SingleChildScrollView(child: SelectableText(errText(e))),
          actions: [
            FilledButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text(L10n.t('deploy.close')),
            ),
          ],
        ),
      );
    } finally {
      progress.dispose();
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _installedAction(DeployedAppInfo info, String action) async {
    final app = info.app;
    final name = app?.name ?? info.id;
    final state = context.read<AppState>();
    if (action == 'remove') {
      final ok = await confirmRisk(
        context,
        title: L10n.t('deploy.removeTitle', {'name': name}),
        body: L10n.t('deploy.removeBody'),
        confirmLabel: L10n.t('deploy.remove'),
      );
      if (!ok || !mounted) return;
    }
    if (action == 'logs') {
      setState(() => _busy = true);
      try {
        final text = await _service.composeAction(info.id, 'logs');
        if (!mounted) return;
        await showModalBottomSheet<void>(
          context: context,
          isScrollControlled: true,
          showDragHandle: true,
          builder: (_) => _LogsSheet(
            title: L10n.t('deploy.logsTitle', {'name': name}),
            text: text,
          ),
        );
      } catch (e) {
        if (!mounted) return;
        snack(context, errText(e));
      } finally {
        if (mounted) setState(() => _busy = false);
      }
      return;
    }
    setState(() => _busy = true);
    try {
      if (action == 'remove') {
        await _service.remove(info.id);
      } else {
        await _service.composeAction(info.id, action);
      }
      await state.audit.log(
        action == 'remove'
            ? 'Hapus aplikasi: ${app?.name ?? info.id}'
            : 'Docker Compose: $action ${app?.name ?? info.id}',
        'project saku-${info.id}',
        server: state.serverKey,
        risk: action == 'down' || action == 'remove' ? 'warn' : 'safe',
      );
      if (!mounted) return;
      await _load();
    } catch (e) {
      if (!mounted) return;
      snack(context, errText(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final env = _env;
    final width = MediaQuery.sizeOf(context).width;
    final cardWidth = ((width - 52) / 2).clamp(140.0, 260.0);
    final filtered = deployCatalog
        .where((app) => _filter == null || app.category == _filter)
        .toList();
    return GlassScaffold(
      appBar: AppBar(
        title: Text(L10n.t('deploy.title')),
        actions: [
          IconButton(
            tooltip: L10n.t('common.refresh'),
            onPressed: _loading || _busy ? null : _load,
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 40),
          children: [
            PageHeader(
              eyebrow: env?.dockerVersion == null
                  ? 'Docker Compose'
                  : 'Docker ${env!.dockerVersion}',
              title: L10n.t('deploy.title'),
              subtitle: L10n.t('deploy.subtitle'),
              icon: Icons.rocket_launch_rounded,
              accent: Palette.tangerine,
            ),
            const SizedBox(height: 16),
            if (_loading && env == null)
              LoadingState(label: L10n.t('deploy.checking'))
            else if (env == null || !env.dockerAvailable)
              EmptyState(
                icon: Icons.inventory_2_rounded,
                title: L10n.t('deploy.dockerMissing'),
                body: env?.error,
                action: FilledButton.tonalIcon(
                  onPressed: _load,
                  icon: const Icon(Icons.refresh_rounded),
                  label: Text(L10n.t('common.retry')),
                ),
              )
            else if (!env.composeAvailable)
              EmptyState(
                icon: Icons.extension_off_rounded,
                title: L10n.t('deploy.composeMissing'),
                body: env.error,
                action: FilledButton.tonalIcon(
                  onPressed: _load,
                  icon: const Icon(Icons.refresh_rounded),
                  label: Text(L10n.t('common.retry')),
                ),
              )
            else ...[
              if (env.installed.isNotEmpty) ...[
                SectionHeader(
                  title: L10n.t('deploy.installed'),
                  subtitle: '${env.installed.length} apps',
                ),
                const SizedBox(height: 8),
                for (final info in env.installed) ...[
                  _InstalledCard(
                    info: info,
                    busy: _busy,
                    onAction: (action) => _installedAction(info, action),
                  ),
                  const SizedBox(height: 8),
                ],
                const SizedBox(height: 14),
              ],
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  FilterPill(
                    label: L10n.t('deploy.cat.all'),
                    active: _filter == null,
                    onTap: () => setState(() => _filter = null),
                  ),
                  for (final category in DeployCategory.values)
                    FilterPill(
                      label: L10n.t(switch (category) {
                        DeployCategory.website => 'deploy.cat.website',
                        DeployCategory.tools => 'deploy.cat.tools',
                        DeployCategory.monitoring => 'deploy.cat.monitoring',
                        DeployCategory.automation => 'deploy.cat.automation',
                        DeployCategory.devops => 'deploy.cat.devops',
                      }),
                      active: _filter == category,
                      onTap: () => setState(() => _filter = category),
                    ),
                ],
              ),
              const SizedBox(height: 14),
              Wrap(
                spacing: 12,
                runSpacing: 12,
                children: [
                  for (final app in filtered)
                    SizedBox(
                      width: cardWidth,
                      child: _CatalogCard(
                        app: app,
                        suggestedPort: env.suggestPort(app.defaultPort),
                        onTap: () => _configure(app),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 16),
              SoftCard(
                padding: const EdgeInsets.all(14),
                child: Row(
                  children: [
                    const Icon(
                      Icons.info_outline_rounded,
                      color: Palette.sky,
                      size: 20,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        L10n.t('deploy.installedNote'),
                        style: context.theme.textTheme.bodySmall,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _CatalogCard extends StatelessWidget {
  const _CatalogCard({
    required this.app,
    required this.suggestedPort,
    required this.onTap,
  });

  final DeployApp app;
  final int suggestedPort;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = _categoryColor(app.category);
    return SoftCard(
      onTap: onTap,
      padding: const EdgeInsets.all(13),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              IconBadge(icon: app.icon, color: color, size: 42, radius: 13),
              const Spacer(),
              Icon(
                Icons.arrow_forward_rounded,
                size: 16,
                color: context.textSoft,
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            app.name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: context.theme.textTheme.titleMedium,
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 5,
            runSpacing: 4,
            children: [
              _MiniPill(label: L10n.t(app.categoryKey), color: color),
              _MiniPill(label: ':$suggestedPort', color: Palette.inkSoft),
            ],
          ),
          const SizedBox(height: 7),
          Text(
            app.description,
            maxLines: 3,
            overflow: TextOverflow.ellipsis,
            style: context.theme.textTheme.bodySmall,
          ),
        ],
      ),
    );
  }
}

class _MiniPill extends StatelessWidget {
  const _MiniPill({required this.label, required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.13),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: color,
          fontSize: 9.5,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }
}

class _InstalledCard extends StatelessWidget {
  const _InstalledCard({
    required this.info,
    required this.busy,
    required this.onAction,
  });

  final DeployedAppInfo info;
  final bool busy;
  final ValueChanged<String> onAction;

  @override
  Widget build(BuildContext context) {
    final app = info.app;
    final name = app?.name ?? info.id;
    final color = app == null ? Palette.inkSoft : _categoryColor(app.category);
    final running = info.runningNow;
    return SoftCard(
      padding: const EdgeInsets.fromLTRB(13, 12, 6, 12),
      child: Row(
        children: [
          IconBadge(
            icon: app?.icon ?? Icons.inventory_2_rounded,
            color: color,
            size: 42,
            radius: 13,
          ),
          const SizedBox(width: 11),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: context.theme.textTheme.titleMedium,
                ),
                const SizedBox(height: 3),
                Row(
                  children: [
                    _MiniPill(
                      label: L10n.t(
                        running ? 'deploy.runningState' : 'deploy.stopped',
                      ),
                      color: running ? Palette.pine : Palette.rose,
                    ),
                    if (info.total > 0) ...[
                      const SizedBox(width: 6),
                      Text(
                        '${info.running}/${info.total}',
                        style: context.theme.textTheme.bodySmall?.copyWith(
                          fontSize: 10,
                        ),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
          if (!running)
            IconButton(
              tooltip: L10n.t('deploy.start'),
              onPressed: busy ? null : () => onAction('up'),
              icon: const Icon(Icons.play_arrow_rounded, color: Palette.pine),
            ),
          PopupMenuButton<String>(
            enabled: !busy,
            tooltip: L10n.t('common.more'),
            onSelected: onAction,
            itemBuilder: (_) => [
              PopupMenuItem(
                value: 'restart',
                child: Text(L10n.t('deploy.restart')),
              ),
              PopupMenuItem(value: 'logs', child: Text(L10n.t('deploy.logs'))),
              PopupMenuItem(
                value: 'down',
                child: Text(L10n.t('deploy.stopped')),
              ),
              PopupMenuItem(
                value: 'remove',
                child: Text(L10n.t('deploy.remove')),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _DeploySheet extends StatefulWidget {
  const _DeploySheet({required this.app, required this.env});

  final DeployApp app;
  final DeployEnvironment env;

  @override
  State<_DeploySheet> createState() => _DeploySheetState();
}

class _DeploySheetState extends State<_DeploySheet> {
  late final _port = TextEditingController(
    text: '${widget.env.suggestPort(widget.app.defaultPort)}',
  );
  final _domain = TextEditingController();
  final _email = TextEditingController();
  bool _proxy = false;
  bool _ssl = true;
  String? _error;

  @override
  void dispose() {
    _port.dispose();
    _domain.dispose();
    _email.dispose();
    super.dispose();
  }

  void _submit() {
    final port = int.tryParse(_port.text.trim());
    if (port == null || port < 1 || port > 65535) {
      setState(() => _error = L10n.t('deploy.portInUse'));
      return;
    }
    if (widget.env.usedPorts.contains(port)) {
      setState(() => _error = L10n.t('deploy.portInUse'));
      return;
    }
    final domain = _domain.text.trim().toLowerCase();
    if (domain.isNotEmpty && !NginxService.isValidDomain(domain)) {
      setState(() => _error = L10n.t('dns.invalid'));
      return;
    }
    if (_proxy && domain.isEmpty) {
      setState(() => _error = L10n.t('deploy.domainRequiredProxy'));
      return;
    }
    Navigator.of(context).pop(
      _DeployConfig(
        port: port,
        domain: domain,
        proxy: _proxy,
        ssl: _ssl && _proxy && domain.isNotEmpty,
        email: _email.text.trim(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final app = widget.app;
    final bottom = MediaQuery.viewInsetsOf(context).bottom;
    final color = _categoryColor(app.category);
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 4, 20, 20 + bottom),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                IconBadge(icon: app.icon, color: color, size: 46, radius: 14),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(app.name, style: context.theme.textTheme.titleLarge),
                      Text(
                        app.description,
                        style: context.theme.textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Text(
              L10n.t('deploy.configure'),
              style: context.theme.textTheme.titleSmall,
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _port,
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              decoration: InputDecoration(
                labelText: L10n.t('deploy.port'),
                helperText: L10n.t('deploy.installedNote'),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _domain,
              keyboardType: TextInputType.url,
              autocorrect: false,
              onChanged: (value) {
                final hasDomain = value.trim().isNotEmpty;
                if (hasDomain && !_proxy) {
                  setState(() => _proxy = true);
                } else if (!hasDomain && _proxy) {
                  setState(() {
                    _proxy = false;
                    _ssl = false;
                  });
                }
              },
              decoration: InputDecoration(
                labelText: L10n.t('deploy.domain'),
                hintText: L10n.t('deploy.domainHint'),
              ),
            ),
            const SizedBox(height: 6),
            SwitchListTile.adaptive(
              contentPadding: EdgeInsets.zero,
              value: _proxy,
              onChanged: (value) => setState(() {
                _proxy = value;
                if (!value) _ssl = false;
              }),
              secondary: const Icon(
                Icons.alt_route_rounded,
                color: Palette.sky,
              ),
              title: Text(L10n.t('deploy.proxy')),
              subtitle: Text(
                L10n.t('deploy.proxySub', {'port': _port.text.trim()}),
                style: context.theme.textTheme.bodySmall,
              ),
            ),
            SwitchListTile.adaptive(
              contentPadding: EdgeInsets.zero,
              value: _proxy && _ssl,
              onChanged: !_proxy
                  ? null
                  : (value) => setState(() => _ssl = value),
              secondary: const Icon(
                Icons.verified_user_rounded,
                color: Palette.pine,
              ),
              title: Text(L10n.t('deploy.ssl')),
              subtitle: Text(
                L10n.t('nginx.sslAutoSub'),
                style: context.theme.textTheme.bodySmall,
              ),
            ),
            if (_ssl && _proxy) ...[
              const SizedBox(height: 4),
              TextField(
                controller: _email,
                keyboardType: TextInputType.emailAddress,
                decoration: InputDecoration(labelText: L10n.t('deploy.email')),
              ),
            ],
            if (app.usesDbPassword || app.usesAdminPassword) ...[
              const SizedBox(height: 8),
              Row(
                children: [
                  const Icon(
                    Icons.key_rounded,
                    color: Palette.tangerineDeep,
                    size: 16,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      L10n.current == AppLanguage.en
                          ? 'Passwords are generated automatically and shown after deploy.'
                          : 'Sandi dibuat otomatis dan ditampilkan setelah deploy.',
                      style: context.theme.textTheme.bodySmall,
                    ),
                  ),
                ],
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
                  child: FilledButton.icon(
                    onPressed: _submit,
                    icon: const Icon(Icons.rocket_launch_rounded, size: 18),
                    label: Text(L10n.t('deploy.deploy')),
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

class _DeployResultSheet extends StatelessWidget {
  const _DeployResultSheet({required this.outcome});

  final DeployOutcome outcome;

  @override
  Widget build(BuildContext context) {
    final app = outcome.app;
    final state = context.read<AppState>();
    final host = state.profile?.host ?? 'IP-VPS';
    final scheme = outcome.sslInstalled ? 'https' : 'http';
    final accessUrl = outcome.domain.isNotEmpty && outcome.proxyInstalled
        ? '$scheme://${outcome.domain}'
        : 'http://$host:${outcome.port}';
    final creds = <String>[];
    if (app.usesAdminPassword) {
      creds.add(
        '${L10n.t('deploy.adminPassword')}: ${outcome.secrets.adminPassword}',
      );
    }
    if (app.usesDbPassword) {
      creds.add(
        '${L10n.t('deploy.dbPassword')}: ${outcome.secrets.dbPassword}',
      );
    }
    final credentialText = [
      if (app.credentials != null) app.credentials!,
      ...creds,
    ].join('\n');
    return Padding(
      padding: EdgeInsets.fromLTRB(
        20,
        4,
        20,
        20 + MediaQuery.viewPaddingOf(context).bottom,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                IconBadge(
                  icon: Icons.check_circle_rounded,
                  color: Palette.pine,
                  size: 46,
                  radius: 14,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        L10n.t('deploy.done', {'name': app.name}),
                        style: context.theme.textTheme.titleLarge,
                      ),
                      Text(app.name, style: context.theme.textTheme.bodySmall),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            _InfoBlock(label: L10n.t('deploy.access'), value: accessUrl),
            if (credentialText.isNotEmpty) ...[
              const SizedBox(height: 12),
              _InfoBlock(
                label: L10n.t('deploy.credentials'),
                value: credentialText,
                copyLabel: L10n.t('deploy.copyCred'),
              ),
            ],
            const SizedBox(height: 12),
            _InfoBlock(
              label: L10n.t('deploy.dataPath'),
              value: outcome.dataDir,
              footer: L10n.t('deploy.backupNote'),
            ),
            if (outcome.proxyError != null) ...[
              const SizedBox(height: 10),
              _WarningBlock(
                text: L10n.t('deploy.proxyFailed', {
                  'error': outcome.proxyError!,
                }),
              ),
            ],
            if (outcome.sslError != null) ...[
              const SizedBox(height: 10),
              _WarningBlock(
                text: L10n.t('deploy.sslFailed', {'error': outcome.sslError!}),
              ),
            ],
            if (app.usesDbPassword) ...[
              const SizedBox(height: 10),
              _WarningBlock(
                text: L10n.current == AppLanguage.en
                    ? 'Database credentials are stored inside the compose file. Keep the app folder private.'
                    : 'Kredensial database tersimpan di file compose. Jaga kerahasiaan folder aplikasi.',
                color: Palette.tangerineDeep,
              ),
            ],
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: () => Navigator.pop(context),
                child: Text(L10n.t('deploy.close')),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _InfoBlock extends StatelessWidget {
  const _InfoBlock({
    required this.label,
    required this.value,
    this.copyLabel,
    this.footer,
  });

  final String label;
  final String value;
  final String? copyLabel;
  final String? footer;

  @override
  Widget build(BuildContext context) {
    return SoftCard(
      padding: const EdgeInsets.all(13),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(label, style: context.theme.textTheme.bodySmall),
              ),
              if (copyLabel != null)
                TextButton.icon(
                  onPressed: () async {
                    await Clipboard.setData(ClipboardData(text: value));
                    if (!context.mounted) return;
                    snack(context, L10n.t('deploy.copied'));
                  },
                  icon: const Icon(Icons.copy_rounded, size: 15),
                  label: Text(copyLabel!),
                ),
            ],
          ),
          const SizedBox(height: 4),
          SelectableText(
            value,
            style: context.theme.textTheme.bodyMedium?.copyWith(
              fontFamily: 'monospace',
              fontSize: 12,
              height: 1.45,
            ),
          ),
          if (footer != null) ...[
            const SizedBox(height: 5),
            Text(
              footer!,
              style: context.theme.textTheme.bodySmall?.copyWith(
                fontSize: 10.5,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _WarningBlock extends StatelessWidget {
  const _WarningBlock({required this.text, this.color = Palette.rose});

  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return SoftCard(
      padding: const EdgeInsets.all(12),
      color: color.withValues(alpha: 0.12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.warning_amber_rounded, color: color, size: 18),
          const SizedBox(width: 8),
          Expanded(child: Text(text, style: context.theme.textTheme.bodySmall)),
        ],
      ),
    );
  }
}

class _LogsSheet extends StatelessWidget {
  const _LogsSheet({required this.title, required this.text});

  final String title;
  final String text;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: MediaQuery.sizeOf(context).height * 0.72,
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      title,
                      style: context.theme.textTheme.titleMedium,
                    ),
                  ),
                  IconButton(
                    tooltip: L10n.t('common.copy'),
                    onPressed: () async {
                      await Clipboard.setData(ClipboardData(text: text));
                      if (!context.mounted) return;
                      snack(context, L10n.t('deploy.copied'));
                    },
                    icon: const Icon(Icons.copy_rounded),
                  ),
                ],
              ),
              Expanded(
                child: SingleChildScrollView(
                  child: SoftCard(
                    padding: const EdgeInsets.all(12),
                    child: SizedBox(
                      width: double.infinity,
                      child: SelectableText(
                        text,
                        style: const TextStyle(
                          fontFamily: 'monospace',
                          fontSize: 10.5,
                          height: 1.45,
                        ),
                      ),
                    ),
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
