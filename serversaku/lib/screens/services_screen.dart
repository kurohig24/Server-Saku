import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/app_dock.dart';
import '../core/format.dart';
import '../core/l10n.dart';
import '../core/responsive.dart';
import '../core/theme.dart';
import '../core/widgets.dart';
import '../data/models.dart';
import '../services/audit_service.dart';
import '../state/app_state.dart';
import '../core/confirm.dart';

class ServicesScreen extends StatefulWidget {
  const ServicesScreen({super.key});

  @override
  State<ServicesScreen> createState() => _ServicesScreenState();
}

class _ServicesScreenState extends State<ServicesScreen> {
  Map<String, String> _statuses = {};
  String? _busyUnit;
  bool _loading = true;
  String? _selectedUnit;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final state = context.read<AppState>();
    try {
      final result = await state.probe.serviceStatuses(state.services);
      if (!mounted) return;
      setState(() {
        _statuses = result;
        _loading = false;
        final units = context.read<AppState>().services.map((s) => s.unit);
        if (_selectedUnit == null || !units.contains(_selectedUnit)) {
          _selectedUnit = units.isEmpty ? null : units.first;
        }
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _loading = false);
    }
  }

  Future<void> _act(ServiceDef service, String action) async {
    setState(() => _busyUnit = service.unit);
    final ssh = context.read<AppState>().ssh;
    try {
      String custom = '';
      if (service.isCustom) {
        switch (action) {
          case 'start':
            custom = service.startCommand;
          case 'stop':
            custom = service.stopCommand;
          case 'restart':
            custom = service.restartCommand;
        }
      }
      final output = custom.isNotEmpty
          ? await ssh.run(custom)
          : await ssh.systemctl(action, service.unit);
      AuditService.record(
        'Layanan $action',
        '${service.name} (${service.unit})',
        server: context.read<AppState>().serverKey,
        risk: action == 'start' ? 'safe' : 'warn',
      );
      if (!mounted) return;
      snack(
        context,
        output.isEmpty
            ? '${service.name}: $action berhasil'
            : output.length > 160
            ? '${output.substring(0, 160)}…'
            : output,
      );
    } catch (e) {
      if (!mounted) return;
      snack(context, 'Gagal: ${errText(e)}');
    } finally {
      if (mounted) setState(() => _busyUnit = null);
      await _load();
    }
  }

  Future<void> _showAddService() async {
    final name = TextEditingController();
    final unit = TextEditingController();
    final desc = TextEditingController();
    var iconKey = 'server';
    String? error;
    final added = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) => AlertDialog(
          title: Text(L10n.t('svc.add')),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TextField(
                  controller: name,
                  autofocus: true,
                  textInputAction: TextInputAction.next,
                  decoration: InputDecoration(labelText: L10n.t('svc.name')),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: unit,
                  textInputAction: TextInputAction.next,
                  decoration: InputDecoration(
                    labelText: L10n.t('svc.unit'),
                    hintText: L10n.t('svc.unitHint'),
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: desc,
                  textInputAction: TextInputAction.done,
                  decoration: InputDecoration(
                    labelText: L10n.t('svc.description'),
                  ),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  initialValue: iconKey,
                  decoration: InputDecoration(labelText: L10n.t('svc.icon')),
                  items:
                      const ['server', 'globe', 'database', 'terminal', 'bot']
                          .map(
                            (key) => DropdownMenuItem(
                              value: key,
                              child: Row(
                                children: [
                                  Icon(
                                    iconFor(key),
                                    size: 18,
                                    color: colorFor(key),
                                  ),
                                  const SizedBox(width: 8),
                                  Text(L10n.t('svc.icon.$key')),
                                ],
                              ),
                            ),
                          )
                          .toList(),
                  onChanged: (value) {
                    if (value != null) setLocal(() => iconKey = value);
                  },
                ),
                if (error != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 10),
                    child: Text(
                      error!,
                      style: const TextStyle(color: Palette.rose, fontSize: 12),
                    ),
                  ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text(L10n.t('common.cancel')),
            ),
            FilledButton(
              onPressed: () {
                final n = name.text.trim();
                final u = unit.text.trim().replaceAll(RegExp(r'\s+'), '');
                if (n.isEmpty || u.isEmpty) {
                  setLocal(() => error = L10n.t('svc.required'));
                  return;
                }
                Navigator.pop(ctx, true);
              },
              child: Text(L10n.t('common.add')),
            ),
          ],
        ),
      ),
    );
    final n = name.text.trim();
    final u = unit.text.trim().replaceAll(RegExp(r'\s+'), '');
    final d = desc.text.trim();
    name.dispose();
    unit.dispose();
    desc.dispose();
    if (added != true || !mounted) return;
    final state = context.read<AppState>();
    if (state.services.any((s) => s.unit == u)) {
      snack(context, L10n.t('svc.exists', {'unit': u}));
      return;
    }
    await state.addService(
      ServiceDef(name: n, unit: u, description: d, iconKey: iconKey),
    );
    if (!mounted) return;
    await _load();
    if (!mounted) return;
    snack(context, L10n.t('svc.added', {'name': n}));
  }

  Future<void> _deleteService(ServiceDef service) async {
    final confirmed = await confirmRisk(
      context,
      title: L10n.t('svc.deleteTitle', {'name': service.name}),
      body: L10n.t('svc.deleteBody', {
        'name': service.name,
        'unit': service.unit,
      }),
      confirmLabel: L10n.t('common.delete'),
    );
    if (confirmed != true || !mounted) return;
    final state = context.read<AppState>();
    final index = state.services.indexWhere(
      (s) => s.unit == service.unit && s.name == service.name,
    );
    if (index < 0) return;
    AuditService.record(
      'Hapus layanan',
      '${service.name} (${service.unit})',
      server: state.serverKey,
      risk: 'warn',
    );
    await state.removeService(index);
    if (!mounted) return;
    setState(() {
      _statuses = {..._statuses}..remove(service.unit);
    });
    snack(context, L10n.t('svc.deleted', {'name': service.name}));
  }

  Future<void> _showLogs(ServiceDef service) async {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: context.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (sheetContext) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.75,
        maxChildSize: 0.92,
        minChildSize: 0.4,
        builder: (_, controller) => Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 44,
                  height: 4,
                  decoration: BoxDecoration(
                    color: sheetContext.border,
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Text(
                L10n.t('svc.logs'),
                style: sheetContext.theme.textTheme.titleLarge,
              ),
              const SizedBox(height: 4),
              Text(
                '${service.name} • ${service.unit}',
                style: sheetContext.theme.textTheme.bodySmall,
              ),
              const SizedBox(height: 14),
              Expanded(
                child: ServiceLogView(
                  service: service,
                  scrollController: controller,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final services = context.select<AppState, List<ServiceDef>>(
      (s) => s.services,
    );
    return GlassScaffold(
      body: LayoutBuilder(
        builder: (context, constraints) {
          final expanded = constraints.maxWidth >= SakuBreakpoints.expanded;
          final selectedUnit =
              _selectedUnit != null &&
                  services.any((s) => s.unit == _selectedUnit)
              ? _selectedUnit
              : (services.isEmpty ? null : services.first.unit);
          final list = RefreshIndicator(
            onRefresh: _load,
            child: ListView(
              padding: EdgeInsets.fromLTRB(
                20,
                24,
                expanded ? 10 : 20,
                24 + (expanded ? 0 : appDockInset(context)),
              ),
              children: [
                PageHeader(
                  eyebrow: 'systemd',
                  icon: Icons.tune_rounded,
                  title: L10n.t('nav.services'),
                  subtitle: L10n.t('svc.subtitle'),
                  actions: [
                    GlassIconButton(
                      onPressed: _busyUnit == null ? _showAddService : null,
                      tooltip: L10n.t('svc.add'),
                      icon: const Icon(Icons.add_rounded),
                    ),
                  ],
                ),
                const SizedBox(height: 22),
                if (_loading && services.isNotEmpty)
                  const Center(child: CircularProgressIndicator())
                else
                  for (final service in services)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: _ServiceCard(
                        service: service,
                        status: _statuses[service.unit] ?? 'unknown',
                        busy: _busyUnit == service.unit,
                        selected: expanded && selectedUnit == service.unit,
                        onSelect: expanded
                            ? () => setState(() => _selectedUnit = service.unit)
                            : null,
                        onAct: (action) => _act(service, action),
                        onLogs: () => expanded
                            ? setState(() => _selectedUnit = service.unit)
                            : _showLogs(service),
                        onDelete: () => _deleteService(service),
                      ),
                    ),
                if (services.isEmpty)
                  Padding(
                    padding: const EdgeInsets.all(40),
                    child: Center(child: Text(L10n.t('svc.empty'))),
                  ),
              ],
            ),
          );
          if (!expanded) return list;
          ServiceDef? selected;
          for (final service in services) {
            if (service.unit == selectedUnit) {
              selected = service;
              break;
            }
          }
          return Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(flex: 5, child: list),
              Expanded(
                flex: 6,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(6, 24, 20, 20),
                  child: selected == null
                      ? SoftCard(
                          padding: const EdgeInsets.all(24),
                          child: Center(
                            child: Text(
                              L10n.t('svc.selectHint'),
                              textAlign: TextAlign.center,
                              style: context.theme.textTheme.bodyMedium,
                            ),
                          ),
                        )
                      : _ServiceDetail(
                          service: selected,
                          status: _statuses[selected.unit] ?? 'unknown',
                          busy: _busyUnit == selected.unit,
                          onAct: (action) => _act(selected!, action),
                          onDelete: () => _deleteService(selected!),
                        ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _ServiceCard extends StatelessWidget {
  const _ServiceCard({
    required this.service,
    required this.status,
    required this.busy,
    required this.selected,
    required this.onSelect,
    required this.onAct,
    required this.onLogs,
    required this.onDelete,
  });

  final ServiceDef service;
  final String status;
  final bool busy;
  final bool selected;
  final VoidCallback? onSelect;
  final ValueChanged<String> onAct;
  final VoidCallback onLogs;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    return SoftCard(
      onTap: onSelect,
      selected: selected,
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              CircleAvatar(
                backgroundColor: colorFor(
                  service.iconKey,
                ).withValues(alpha: 0.16),
                child: Icon(
                  iconFor(service.iconKey),
                  color: colorFor(service.iconKey),
                  size: 20,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      service.name,
                      style: context.theme.textTheme.titleMedium,
                    ),
                    Text(
                      '${service.unit} • ${service.description}',
                      style: context.theme.textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 4),
              StatusPill(status),
              IconButton(
                tooltip: L10n.t('common.delete'),
                onPressed: busy ? null : onDelete,
                icon: Icon(
                  Icons.delete_outline_rounded,
                  size: 20,
                  color: context.theme.colorScheme.error,
                ),
                visualDensity: VisualDensity.compact,
                constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                padding: EdgeInsets.zero,
              ),
            ],
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _ActionButton(
                icon: Icons.play_arrow_rounded,
                label: 'Start',
                busy: busy,
                onTap: () => onAct('start'),
              ),
              _ActionButton(
                icon: Icons.stop_rounded,
                label: 'Stop',
                busy: busy,
                onTap: () => onAct('stop'),
              ),
              _ActionButton(
                icon: Icons.restart_alt_rounded,
                label: 'Restart',
                busy: busy,
                onTap: () => onAct('restart'),
              ),
              _ActionButton(
                icon: Icons.article_rounded,
                label: 'Log',
                onTap: onLogs,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ServiceDetail extends StatelessWidget {
  const _ServiceDetail({
    required this.service,
    required this.status,
    required this.busy,
    required this.onAct,
    required this.onDelete,
  });

  final ServiceDef service;
  final String status;
  final bool busy;
  final ValueChanged<String> onAct;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SoftCard(
          padding: const EdgeInsets.all(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  IconBadge(
                    icon: iconFor(service.iconKey),
                    color: colorFor(service.iconKey),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          service.name,
                          style: context.theme.textTheme.titleLarge,
                        ),
                        Text(
                          service.unit,
                          style: context.theme.textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                  StatusPill(status),
                ],
              ),
              if (service.description.isNotEmpty) ...[
                const SizedBox(height: 10),
                Text(
                  service.description,
                  style: context.theme.textTheme.bodyMedium,
                ),
              ],
              const SizedBox(height: 14),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  _ActionButton(
                    icon: Icons.play_arrow_rounded,
                    label: 'Start',
                    busy: busy,
                    onTap: () => onAct('start'),
                  ),
                  _ActionButton(
                    icon: Icons.stop_rounded,
                    label: 'Stop',
                    busy: busy,
                    onTap: () => onAct('stop'),
                  ),
                  _ActionButton(
                    icon: Icons.restart_alt_rounded,
                    label: 'Restart',
                    busy: busy,
                    onTap: () => onAct('restart'),
                  ),
                  OutlinedButton.icon(
                    onPressed: busy ? null : onDelete,
                    icon: Icon(
                      Icons.delete_outline_rounded,
                      size: 18,
                      color: context.theme.colorScheme.error,
                    ),
                    label: Text(L10n.t('common.delete')),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: context.theme.colorScheme.error,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Expanded(
          child: SoftCard(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        L10n.t('svc.logs'),
                        style: context.theme.textTheme.titleMedium,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Expanded(
                  child: ServiceLogView(
                    key: ValueKey(service.unit),
                    service: service,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// Penampil log layanan yang bisa dimuat ulang; dipakai di lembar bawah
/// (ponsel) dan panel detail (tablet/desktop).
class ServiceLogView extends StatefulWidget {
  const ServiceLogView({
    super.key,
    required this.service,
    this.scrollController,
  });

  final ServiceDef service;
  final ScrollController? scrollController;

  @override
  State<ServiceLogView> createState() => _ServiceLogViewState();
}

class _ServiceLogViewState extends State<ServiceLogView> {
  late Future<String> _future;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  @override
  void didUpdateWidget(covariant ServiceLogView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.service.unit != widget.service.unit) {
      _future = _load();
    }
  }

  Future<String> _load() {
    final ssh = context.read<AppState>().ssh;
    final service = widget.service;
    return service.logCommand.isNotEmpty
        ? ssh.run(service.logCommand, includeStderr: true)
        : ssh.readLog(service.unit);
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                widget.service.logCommand.isNotEmpty
                    ? widget.service.logCommand
                    : 'journalctl -u ${widget.service.unit}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: context.theme.textTheme.bodySmall,
              ),
            ),
            IconButton(
              tooltip: L10n.t('svc.refreshLogs'),
              onPressed: () => setState(() => _future = _load()),
              icon: const Icon(Icons.refresh_rounded, size: 20),
              constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
            ),
          ],
        ),
        Expanded(
          child: FutureBuilder<String>(
            future: _future,
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) {
                return const Center(child: CircularProgressIndicator());
              }
              if (snapshot.hasError) {
                return Center(
                  child: Text(
                    L10n.t('common.failed', {
                      'error': errText(snapshot.error ?? ''),
                    }),
                  ),
                );
              }
              final log = snapshot.data?.isEmpty ?? true
                  ? 'Tidak ada log untuk layanan ini.'
                  : snapshot.data!;
              return SingleChildScrollView(
                controller: widget.scrollController,
                child: SelectableText(
                  log,
                  style: const TextStyle(
                    fontFamily: 'monospace',
                    fontSize: 11.5,
                    height: 1.45,
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}

class _ActionButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool busy;

  const _ActionButton({
    required this.icon,
    required this.label,
    required this.onTap,
    this.busy = false,
  });

  @override
  Widget build(BuildContext context) {
    return OutlinedButton.icon(
      onPressed: busy ? null : onTap,
      icon: busy
          ? const SizedBox(
              width: 14,
              height: 14,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          : Icon(icon, size: 18),
      label: Text(label),
      style: OutlinedButton.styleFrom(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      ),
    );
  }
}
