import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/confirm.dart';
import '../core/l10n.dart';
import '../core/theme.dart';
import '../core/widgets.dart';
import '../data/models.dart';
import '../services/app_store_service.dart';
import '../state/app_state.dart';

class AppStoreScreen extends StatefulWidget {
  const AppStoreScreen({super.key});

  @override
  State<AppStoreScreen> createState() => _AppStoreScreenState();
}

class _AppStoreScreenState extends State<AppStoreScreen> {
  final _search = TextEditingController();
  Map<String, bool> _statuses = {};
  Set<String> _updatable = {};
  StoreCategory? _filter;
  bool _loading = true;
  String? _error;
  String? _running;

  AppStoreService get _service => AppStoreService(context.read<AppState>().ssh);

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final results = await Future.wait<Object>([
        _service.statuses(),
        _service.updatable(),
      ]);
      if (!mounted) return;
      setState(() {
        _statuses = results[0] as Map<String, bool>;
        _updatable = results[1] as Set<String>;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = '$e';
        _loading = false;
      });
    }
  }

  VoidCallback _openLog(String title, ValueNotifier<String> log) {
    var closed = false;
    void close() {
      if (closed) return;
      closed = true;
      if (mounted) Navigator.of(context, rootNavigator: true).pop();
    }

    showDialog<void>(
      context: context,
      useRootNavigator: true,
      barrierDismissible: false,
      builder: (_) => PopScope(
        canPop: false,
        child: AlertDialog(
          title: Text(title),
          content: SizedBox(
            width: double.maxFinite,
            height: 280,
            child: ValueListenableBuilder<String>(
              valueListenable: log,
              builder: (_, text, __) => Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const LinearProgressIndicator(minHeight: 4),
                  const SizedBox(height: 10),
                  Expanded(
                    child: Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: Theme.of(context)
                            .colorScheme
                            .surfaceContainerHighest,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: text.trim().isEmpty
                          ? Text(
                              L10n.t('store.logWaiting'),
                              style: Theme.of(context).textTheme.bodySmall,
                            )
                          : _LogView(text: text),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    L10n.t('store.sudoWait'),
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    return close;
  }

  Future<void> _perform(StoreApp app, String mode) async {
    final isInstall = mode == 'install';
    final isUpdate = mode == 'update';
    final confirmTitle = isInstall
        ? L10n.t('store.installTitle', {'name': app.name})
        : isUpdate
            ? L10n.t('store.updateTitle', {'name': app.name})
            : L10n.t('store.uninstallTitle', {'name': app.name});
    final confirmBody = isInstall
        ? L10n.t('store.installBody', {'name': app.name})
        : isUpdate
            ? L10n.t('store.updateBody', {'pkg': app.packageFor('apt')})
            : L10n.t('store.uninstallBody', {'pkg': app.packageFor('apt')});
    final ok = await confirmRisk(
      context,
      title: confirmTitle,
      body: confirmBody,
      confirmLabel: isInstall
          ? L10n.t('store.install')
          : isUpdate
              ? L10n.t('store.update')
              : L10n.t('store.uninstall'),
      destructive: !isInstall && !isUpdate,
    );
    if (!ok || !mounted) return;

    final state = context.read<AppState>();
    final log = ValueNotifier<String>('');
    setState(() => _running = app.id);
    final close = _openLog(
      isInstall
          ? L10n.t('store.installingTitle')
          : isUpdate
              ? L10n.t('store.updateTitle', {'name': app.name})
              : L10n.t('store.uninstallTitle', {'name': app.name}),
      log,
    );
    try {
      final String output;
      if (isInstall) {
        output = await _service.install(app, onLog: (text) => log.value = text);
      } else if (isUpdate) {
        output = await _service.update(app, onLog: (text) => log.value = text);
      } else {
        output = await _service.uninstall(
          app,
          onLog: (text) => log.value = text,
        );
      }
      close();
      await state.audit.log(
        'App Store: $mode ${app.name}',
        output,
        server: state.serverKey,
        risk: isInstall || isUpdate ? 'warn' : 'danger',
      );
      if (!mounted) return;
      snack(
        context,
        isInstall
            ? L10n.t('store.installedOk', {'name': app.name})
            : isUpdate
                ? L10n.t('store.updatedOk', {'name': app.name})
                : L10n.t('store.uninstalledOk', {'name': app.name}),
      );
      await _load();
    } catch (e) {
      close();
      if (!mounted) return;
      snack(context, L10n.t('common.failed', {'error': '$e'}));
    } finally {
      log.dispose();
      if (mounted) setState(() => _running = null);
    }
  }

  Future<void> _updateAll() async {
    final apps = AppStoreService.catalog
        .where((app) => _updatable.contains(app.id))
        .toList();
    if (apps.isEmpty) return;
    final ok = await confirmRisk(
      context,
      title: L10n.t('store.updateAllTitle'),
      body: L10n.t('store.updateAllBody', {'count': '${apps.length}'}),
      confirmLabel: L10n.t('store.updateAll'),
      destructive: false,
    );
    if (!ok || !mounted) return;

    final state = context.read<AppState>();
    final log = ValueNotifier<String>('');
    setState(() => _running = '__all__');
    final close = _openLog(L10n.t('store.updateAll'), log);
    var success = 0;
    final failures = <String>[];
    try {
      for (final app in apps) {
        log.value = '${log.value}\n==> ${app.name}\n'.trim();
        try {
          await _service.update(
            app,
            onLog: (text) => log.value = '==> ${app.name}\n$text',
          );
          success++;
        } catch (e) {
          failures.add('${app.name}: $e');
        }
      }
      close();
      await state.audit.log(
        'App Store: update semua',
        'Berhasil $success/${apps.length}'
            '${failures.isEmpty ? '' : '\n${failures.join('\n')}'}',
        server: state.serverKey,
        risk: 'warn',
      );
      if (!mounted) return;
      snack(
        context,
        failures.isEmpty
            ? L10n.t('store.updatedCount', {'count': '$success'})
            : L10n.t('common.failed', {'error': failures.first}),
      );
      await _load();
    } finally {
      log.dispose();
      if (mounted) setState(() => _running = null);
    }
  }

  List<StoreApp> get _visible {
    final query = _search.text.trim().toLowerCase();
    return AppStoreService.catalog.where((app) {
      if (_filter != null && app.category != _filter) return false;
      if (query.isEmpty) return true;
      return app.name.toLowerCase().contains(query) ||
          app.description.toLowerCase().contains(query) ||
          app.id.contains(query);
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final apps = _visible;
    return Scaffold(
      appBar: AppBar(
        title: Text(L10n.t('store.title')),
        actions: [
          if (_updatable.isNotEmpty)
            IconButton(
              tooltip: L10n.t('store.updateAll'),
              onPressed: _running == null ? _updateAll : null,
              icon: Badge.count(
                count: _updatable.length,
                child: const Icon(Icons.system_update_alt_rounded),
              ),
            ),
          IconButton(
            tooltip: L10n.t('common.refresh'),
            onPressed: _loading || _running != null ? null : _load,
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 40),
          children: [
            PageHeader(
              eyebrow: 'apt · dnf',
              title: L10n.t('store.title'),
              subtitle: L10n.t('store.subtitle'),
              icon: Icons.storefront_rounded,
              accent: Palette.mint,
            ),
            const SizedBox(height: 14),
            TextField(
              controller: _search,
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                hintText: L10n.t('store.search'),
                prefixIcon: const Icon(Icons.search_rounded),
                suffixIcon: _search.text.isEmpty
                    ? null
                    : IconButton(
                        icon: const Icon(Icons.close_rounded, size: 18),
                        onPressed: () {
                          _search.clear();
                          setState(() {});
                        },
                      ),
              ),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                _FilterChip(
                  label: L10n.t('store.all'),
                  icon: Icons.apps_rounded,
                  selected: _filter == null,
                  onSelected: () => setState(() => _filter = null),
                ),
                _FilterChip(
                  label: L10n.t('store.server'),
                  icon: Icons.dns_rounded,
                  selected: _filter == StoreCategory.server,
                  onSelected: () =>
                      setState(() => _filter = StoreCategory.server),
                ),
                _FilterChip(
                  label: L10n.t('store.tools'),
                  icon: Icons.handyman_rounded,
                  selected: _filter == StoreCategory.tools,
                  onSelected: () =>
                      setState(() => _filter = StoreCategory.tools),
                ),
              ],
            ),
            const SizedBox(height: 12),
            SoftCard(
              padding: const EdgeInsets.all(14),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(Icons.info_outline_rounded,
                      size: 18, color: Palette.sky),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      L10n.t('store.sudoNote'),
                      style: context.theme.textTheme.bodySmall,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),
            if (_loading)
              const SkeletonCard(lines: 5)
            else if (_error != null)
              SoftCard(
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
            else if (apps.isEmpty)
              SoftCard(
                padding: const EdgeInsets.all(24),
                child: Center(
                  child: Text(
                    L10n.t('store.emptySearch'),
                    textAlign: TextAlign.center,
                  ),
                ),
              )
            else
              for (final app in apps) ...[
                _StoreCard(
                  app: app,
                  installed: _statuses[app.id] == true,
                  updatable: _updatable.contains(app.id),
                  busy: _running == app.id,
                  enabled: _running == null,
                  onInstall: () => _perform(app, 'install'),
                  onUpdate: () => _perform(app, 'update'),
                  onUninstall: () => _perform(app, 'uninstall'),
                ),
                const SizedBox(height: 12),
              ],
          ],
        ),
      ),
    );
  }
}

class _StoreCard extends StatelessWidget {
  const _StoreCard({
    required this.app,
    required this.installed,
    required this.updatable,
    required this.busy,
    required this.enabled,
    required this.onInstall,
    required this.onUpdate,
    required this.onUninstall,
  });

  final StoreApp app;
  final bool installed;
  final bool updatable;
  final bool busy;
  final bool enabled;
  final VoidCallback onInstall;
  final VoidCallback onUpdate;
  final VoidCallback onUninstall;

  @override
  Widget build(BuildContext context) {
    return SoftCard(
      padding: const EdgeInsets.all(16),
      child: Row(
        children: [
          IconBadge(
            icon: iconFor(app.iconKey),
            color: colorFor(app.iconKey),
            size: 48,
            radius: 16,
          ),
          const SizedBox(width: 13),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(app.name,
                          style: context.theme.textTheme.titleMedium),
                    ),
                    if (installed) ...[
                      const SizedBox(width: 6),
                      const Icon(Icons.verified_rounded,
                          size: 16, color: Palette.mint),
                    ],
                    if (updatable) ...[
                      const SizedBox(width: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 7,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: Palette.tangerine.withValues(alpha: 0.18),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          L10n.t('store.updatable'),
                          style: const TextStyle(
                            fontSize: 9,
                            fontWeight: FontWeight.w800,
                            color: Palette.tangerineDeep,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 2),
                Text(app.description,
                    style: context.theme.textTheme.bodySmall),
                const SizedBox(height: 4),
                Text(
                  L10n.t('store.package', {'pkg': app.packageFor('apt')}),
                  style: context.theme.textTheme.bodySmall?.copyWith(
                    color: context.textSoft,
                    fontSize: 10.5,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          if (busy)
            const SizedBox(
              width: 20,
              height: 20,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          else if (!installed)
            FilledButton.tonal(
              onPressed: enabled ? onInstall : null,
              child: Text(L10n.t('store.install')),
            )
          else
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (updatable)
                  FilledButton.tonal(
                    onPressed: enabled ? onUpdate : null,
                    child: Text(L10n.t('store.update')),
                  ),
                PopupMenuButton<String>(
                  enabled: enabled,
                  tooltip: L10n.t('common.more'),
                  onSelected: (value) {
                    if (value == 'update') onUpdate();
                    if (value == 'uninstall') onUninstall();
                  },
                  itemBuilder: (_) => [
                    if (updatable)
                      PopupMenuItem(
                        value: 'update',
                        child: Text(L10n.t('store.update')),
                      ),
                    PopupMenuItem(
                      value: 'uninstall',
                      child: Text(L10n.t('store.uninstall')),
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

/// Log monospace dengan baris terbaru di bawah.
class _LogView extends StatelessWidget {
  const _LogView({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final lines = text.split('\n');
    return ListView.builder(
      reverse: true,
      padding: EdgeInsets.zero,
      itemCount: lines.length,
      itemBuilder: (_, index) => Text(
        lines[lines.length - 1 - index],
        style: const TextStyle(
          fontFamily: 'monospace',
          fontSize: 10.5,
          height: 1.3,
        ),
      ),
    );
  }
}

/// Chip filter yang tetap terlihat sebagai tombol di semua tema.
class _FilterChip extends StatelessWidget {
  const _FilterChip({
    required this.label,
    required this.icon,
    required this.selected,
    required this.onSelected,
  });

  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onSelected;

  @override
  Widget build(BuildContext context) {
    final scheme = context.theme.colorScheme;
    final foreground = selected ? Colors.white : scheme.primary;
    return ChoiceChip(
      label: Text(label),
      avatar: Icon(icon, size: 16, color: foreground),
      selected: selected,
      showCheckmark: false,
      onSelected: (_) => onSelected(),
      selectedColor: scheme.primary,
      backgroundColor:
          scheme.primary.withValues(alpha: context.isDark ? 0.18 : 0.08),
      side: BorderSide(
        color: scheme.primary.withValues(alpha: selected ? 0 : 0.45),
        width: 1.2,
      ),
      labelStyle: TextStyle(
        fontSize: 12.5,
        fontWeight: FontWeight.w800,
        color: foreground,
      ),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
    );
  }
}
