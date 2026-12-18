import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/confirm.dart';
import '../core/format.dart';
import '../core/l10n.dart';
import '../core/theme.dart';
import '../core/widgets.dart';
import '../data/ai_ops_models.dart';
import '../services/mcp_config_parser.dart';
import '../services/mcp_config_service.dart';
import '../state/app_state.dart';

class McpManagerScreen extends StatefulWidget {
  const McpManagerScreen({super.key});

  @override
  State<McpManagerScreen> createState() => _McpManagerScreenState();
}

class _McpManagerScreenState extends State<McpManagerScreen> {
  late final McpConfigService _service;
  McpConfigSnapshot? _snapshot;
  bool _loading = true;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _service = McpConfigService(context.read<AppState>().ssh);
    _load();
  }

  Future<void> _load() async {
    try {
      final snapshot = await _service.load();
      if (!mounted) return;
      setState(() {
        _snapshot = snapshot;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _loading = false);
      snack(context, L10n.t('common.failed', {'error': errText(e)}));
    }
  }

  Future<void> _refresh() async {
    if (_busy) return;
    setState(() => _busy = true);
    await _load();
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _saveServer(McpServerConfig server, {required bool isNew}) async {
    setState(() => _busy = true);
    try {
      await _service.save(server, isNew: isNew);
      final updated = await _service.load();
      if (!mounted) return;
      setState(() {
        _snapshot = updated;
        _busy = false;
      });
      snack(context, L10n.t('common.saved'));
    } catch (e) {
      if (!mounted) return;
      setState(() => _busy = false);
      snack(context, L10n.t('common.failed', {'error': errText(e)}));
    }
  }

  Future<void> _openEditor([McpServerConfig? server]) async {
    if (_busy) return;
    final result = await showModalBottomSheet<McpServerConfig>(
      context: context,
      isScrollControlled: true,
      builder: (_) => _McpEditorSheet(initial: server),
    );
    if (result == null) return;
    await _saveServer(result, isNew: server == null);
  }

  Future<void> _toggle(McpServerConfig server, bool value) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await _service.setEnabled(server, value);
      final updated = await _service.load();
      if (!mounted) return;
      setState(() {
        _snapshot = updated;
        _busy = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _busy = false);
      snack(context, L10n.t('common.failed', {'error': errText(e)}));
    }
  }

  Future<void> _delete(McpServerConfig server) async {
    if (_busy) return;
    final ok = await confirmRisk(
      context,
      title: L10n.t('aiops.mcp.deleteTitle'),
      body: L10n.t('aiops.mcp.deleteBody', {
        'name': server.name,
        'source': server.source,
      }),
      confirmLabel: L10n.t('common.delete'),
    );
    if (!ok || !mounted) return;
    setState(() => _busy = true);
    try {
      await _service.delete(server);
      final updated = await _service.load();
      if (!mounted) return;
      setState(() {
        _snapshot = updated;
        _busy = false;
      });
      snack(context, L10n.t('common.saved'));
    } catch (e) {
      if (!mounted) return;
      setState(() => _busy = false);
      snack(context, L10n.t('common.failed', {'error': errText(e)}));
    }
  }

  @override
  Widget build(BuildContext context) {
    final snapshot = _snapshot;
    final servers = snapshot?.servers ?? const <McpServerConfig>[];
    return GlassScaffold(
      appBar: AppBar(
        title: Text(L10n.t('aiops.mcp.title')),
        actions: [
          IconButton(
            tooltip: L10n.t('common.refresh'),
            onPressed: _refresh,
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _busy ? null : () => _openEditor(),
        icon: const Icon(Icons.add_rounded),
        label: Text(L10n.t('aiops.mcp.add')),
      ),
      body: RefreshIndicator(
        onRefresh: _refresh,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 100),
          children: [
            PageHeader(
              title: L10n.t('aiops.mcp.title'),
              subtitle: L10n.t('aiops.mcp.sub'),
              icon: Icons.hub_rounded,
              accent: Palette.lavender,
            ),
            const SizedBox(height: 14),
            SoftCard(
              padding: const EdgeInsets.all(12),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(Icons.info_outline_rounded, size: 18),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      [
                        if (snapshot?.opencodePath != null)
                          'OpenCode: ${snapshot!.opencodePath}',
                        if (snapshot?.hermesPath != null)
                          'Hermes: ${snapshot!.hermesPath}',
                        L10n.t('aiops.mcp.note'),
                        if (snapshot?.note != null) snapshot!.note!,
                      ].join('\n'),
                      style: context.theme.textTheme.bodySmall,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            if (_loading)
              LoadingState(label: L10n.t('aiops.mcp.loading'))
            else if (servers.isEmpty)
              EmptyState(
                icon: Icons.hub_rounded,
                title: L10n.t('aiops.mcp.empty'),
                body: L10n.t('aiops.mcp.emptyBody'),
                action: FilledButton.icon(
                  onPressed: _busy ? null : () => _openEditor(),
                  icon: const Icon(Icons.add_rounded),
                  label: Text(L10n.t('aiops.mcp.add')),
                ),
              )
            else
              for (final server in servers) ...[
                _McpServerCard(
                  server: server,
                  busy: _busy,
                  onEdit: () => _openEditor(server),
                  onDelete: () => _delete(server),
                  onToggle: (value) => _toggle(server, value),
                ),
                const SizedBox(height: 10),
              ],
          ],
        ),
      ),
    );
  }
}

class _McpServerCard extends StatelessWidget {
  final McpServerConfig server;
  final bool busy;
  final VoidCallback onEdit;
  final VoidCallback onDelete;
  final ValueChanged<bool> onToggle;

  const _McpServerCard({
    required this.server,
    required this.busy,
    required this.onEdit,
    required this.onDelete,
    required this.onToggle,
  });

  @override
  Widget build(BuildContext context) {
    final accent = server.isRemote ? Palette.sky : Palette.pine;
    return SoftCard(
      padding: const EdgeInsets.all(14),
      onTap: busy ? null : onEdit,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              IconBadge(
                icon: server.isRemote
                    ? Icons.cloud_outlined
                    : Icons.terminal_rounded,
                color: accent,
                size: 42,
                radius: 13,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      server.name,
                      style: context.theme.textTheme.titleMedium,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      server.summary.isEmpty ? '—' : server.summary,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: context.theme.textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
              Switch(
                value: server.enabled,
                onChanged: busy ? null : onToggle,
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              _Badge(
                label: server.source == 'hermes' ? 'Hermes' : 'OpenCode',
                color: server.source == 'hermes'
                    ? Palette.lavender
                    : Palette.tangerineDeep,
              ),
              const SizedBox(width: 6),
              _Badge(
                label: server.isRemote
                    ? L10n.t('aiops.mcp.remoteBadge')
                    : L10n.t('aiops.mcp.localBadge'),
                color: accent,
              ),
              const Spacer(),
              IconButton(
                tooltip: L10n.t('aiops.edit'),
                onPressed: busy ? null : onEdit,
                icon: const Icon(Icons.edit_outlined, size: 20),
              ),
              IconButton(
                tooltip: L10n.t('common.delete'),
                onPressed: busy ? null : onDelete,
                icon: const Icon(Icons.delete_outline_rounded, size: 20),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Badge extends StatelessWidget {
  final String label;
  final Color color;

  const _Badge({required this.label, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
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

class _McpEditorSheet extends StatefulWidget {
  final McpServerConfig? initial;

  const _McpEditorSheet({this.initial});

  @override
  State<_McpEditorSheet> createState() => _McpEditorSheetState();
}

class _McpEditorSheetState extends State<_McpEditorSheet> {
  late final TextEditingController _name;
  late final TextEditingController _command;
  late final TextEditingController _args;
  late final TextEditingController _env;
  late final TextEditingController _url;
  late final TextEditingController _headers;
  late final TextEditingController _include;
  late final TextEditingController _exclude;
  late String _source;
  late McpTransport _transport;
  late bool _enabled;
  String? _error;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final initial = widget.initial;
    _name = TextEditingController(text: initial?.name ?? '');
    _command = TextEditingController(text: initial?.command ?? '');
    _args = TextEditingController(
      text:
          initial?.args.map(McpConfigParser.quoteArg).join(' ') ?? '',
    );
    _env = TextEditingController(text: _formatEnv(initial?.env ?? const {}));
    _url = TextEditingController(text: initial?.url ?? '');
    _headers = TextEditingController(
      text: _formatHeaders(initial?.headers ?? const {}),
    );
    _include = TextEditingController(
      text: initial?.includeTools.join(', ') ?? '',
    );
    _exclude = TextEditingController(
      text: initial?.excludeTools.join(', ') ?? '',
    );
    _source = initial?.source ?? 'opencode';
    _transport = initial?.transport ?? McpTransport.local;
    _enabled = initial?.enabled ?? true;
  }

  @override
  void dispose() {
    _name.dispose();
    _command.dispose();
    _args.dispose();
    _env.dispose();
    _url.dispose();
    _headers.dispose();
    _include.dispose();
    _exclude.dispose();
    super.dispose();
  }

  static String _formatEnv(Map<String, String> env) =>
      env.entries.map((e) => '${e.key}=${e.value}').join('\n');

  static String _formatHeaders(Map<String, String> headers) =>
      headers.entries.map((e) => '${e.key}: ${e.value}').join('\n');

  Map<String, String> _parseEnv() {
    final result = <String, String>{};
    for (final raw in _env.text.split('\n')) {
      final line = raw.trim();
      if (line.isEmpty || line.startsWith('#')) continue;
      final index = line.indexOf('=');
      if (index <= 0) {
        throw FormatException(
          L10n.t('aiops.mcp.invalidEnv', {'line': line}),
        );
      }
      result[line.substring(0, index).trim()] = line.substring(index + 1).trim();
    }
    return result;
  }

  Map<String, String> _parseHeaders() {
    final result = <String, String>{};
    for (final raw in _headers.text.split('\n')) {
      final line = raw.trim();
      if (line.isEmpty || line.startsWith('#')) continue;
      final index = line.indexOf(':');
      if (index <= 0) {
        throw FormatException(
          L10n.t('aiops.mcp.invalidHeader', {'line': line}),
        );
      }
      result[line.substring(0, index).trim()] = line
          .substring(index + 1)
          .trim();
    }
    return result;
  }

  List<String> _splitList(TextEditingController controller) => controller.text
      .split(',')
      .map((e) => e.trim())
      .where((e) => e.isNotEmpty)
      .toList();

  void _submit() {
    if (_saving) return;
    final name = _name.text.trim();
    if (name.isEmpty) {
      setState(() => _error = L10n.t('aiops.mcp.requiredName'));
      return;
    }
    final isRemote = _transport == McpTransport.remote;
    final url = _url.text.trim();
    final command = _command.text.trim();
    if (isRemote && url.isEmpty) {
      setState(() => _error = L10n.t('aiops.mcp.requiredCmd'));
      return;
    }
    if (!isRemote && command.isEmpty) {
      setState(() => _error = L10n.t('aiops.mcp.requiredCmd'));
      return;
    }
    try {
      final server = McpServerConfig(
        name: name,
        source: _source,
        transport: _transport,
        command: isRemote ? '' : command,
        args: isRemote ? const [] : McpConfigParser.splitCommandLine(_args.text),
        env: isRemote ? const {} : _parseEnv(),
        url: isRemote ? url : '',
        headers: isRemote ? _parseHeaders() : const {},
        enabled: _enabled,
        includeTools: _splitList(_include),
        excludeTools: _splitList(_exclude),
      );
      setState(() => _saving = true);
      Navigator.of(context).pop(server);
    } on FormatException catch (e) {
      setState(() => _error = e.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isRemote = _transport == McpTransport.remote;
    final editing = widget.initial != null;
    return Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom,
      ),
      child: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              Center(
                child: Container(
                  width: 42,
                  height: 4,
                  decoration: BoxDecoration(
                    color: Theme.of(context).dividerColor,
                    borderRadius: BorderRadius.circular(99),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Text(
                editing
                    ? L10n.t('aiops.mcp.editTitle')
                    : L10n.t('aiops.mcp.addTitle'),
                style: context.theme.textTheme.titleLarge,
              ),
              const SizedBox(height: 16),
              Text(L10n.t('aiops.mcp.source'), style: context.theme.textTheme.bodySmall),
              const SizedBox(height: 6),
              SegmentedButton<String>(
                segments: const [
                  ButtonSegment(value: 'opencode', label: Text('OpenCode')),
                  ButtonSegment(value: 'hermes', label: Text('Hermes')),
                ],
                selected: {_source},
                onSelectionChanged: editing
                    ? null
                    : (value) => setState(() => _source = value.first),
              ),
              const SizedBox(height: 14),
              Text(L10n.t('aiops.mcp.transport'), style: context.theme.textTheme.bodySmall),
              const SizedBox(height: 6),
              SegmentedButton<McpTransport>(
                segments: [
                  ButtonSegment(
                    value: McpTransport.local,
                    label: Text(L10n.t('aiops.mcp.local')),
                  ),
                  ButtonSegment(
                    value: McpTransport.remote,
                    label: Text(L10n.t('aiops.mcp.remote')),
                  ),
                ],
                selected: {_transport},
                onSelectionChanged: (value) =>
                    setState(() => _transport = value.first),
              ),
              const SizedBox(height: 14),
              TextField(
                controller: _name,
                enabled: !editing,
                textInputAction: TextInputAction.next,
                decoration: InputDecoration(
                  labelText: L10n.t('aiops.mcp.name'),
                ),
              ),
              const SizedBox(height: 12),
              if (isRemote) ...[
                TextField(
                  controller: _url,
                  keyboardType: TextInputType.url,
                  decoration: InputDecoration(
                    labelText: L10n.t('aiops.mcp.url'),
                    hintText: 'https://example.com/mcp',
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _headers,
                  minLines: 2,
                  maxLines: 5,
                  decoration: InputDecoration(
                    labelText: L10n.t('aiops.mcp.headers'),
                    hintText: 'Authorization: Bearer token',
                  ),
                ),
              ] else ...[
                TextField(
                  controller: _command,
                  decoration: InputDecoration(
                    labelText: L10n.t('aiops.mcp.command'),
                    hintText: 'npx',
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _args,
                  decoration: InputDecoration(
                    labelText: L10n.t('aiops.mcp.args'),
                    hintText: L10n.t('aiops.mcp.argsHint'),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _env,
                  minLines: 2,
                  maxLines: 5,
                  decoration: InputDecoration(
                    labelText: L10n.t('aiops.mcp.env'),
                    hintText: 'API_KEY=rahasia',
                  ),
                ),
              ],
              const SizedBox(height: 12),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(L10n.t('aiops.mcp.enabled')),
                value: _enabled,
                onChanged: (value) => setState(() => _enabled = value),
              ),
              ExpansionTile(
                tilePadding: EdgeInsets.zero,
                title: Text(
                  L10n.t('aiops.mcp.filters'),
                  style: context.theme.textTheme.bodyMedium,
                ),
                children: [
                  TextField(
                    controller: _include,
                    decoration: InputDecoration(
                      labelText: L10n.t('aiops.mcp.include'),
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: _exclude,
                    decoration: InputDecoration(
                      labelText: L10n.t('aiops.mcp.exclude'),
                    ),
                  ),
                  const SizedBox(height: 8),
                ],
              ),
              if (_error != null) ...[
                const SizedBox(height: 6),
                Text(
                  _error!,
                  style: TextStyle(color: Palette.rose, fontSize: 12),
                ),
              ],
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: _saving
                          ? null
                          : () => Navigator.of(context).pop(),
                      child: Text(L10n.t('common.cancel')),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: FilledButton(
                      onPressed: _saving ? null : _submit,
                      child: Text(L10n.t('common.save')),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
