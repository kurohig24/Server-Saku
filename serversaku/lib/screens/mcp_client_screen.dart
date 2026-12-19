import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../core/confirm.dart';
import '../core/format.dart';
import '../core/l10n.dart';
import '../core/theme.dart';
import '../core/widgets.dart';
import '../data/ai_ops_models.dart';
import '../services/mcp_client_service.dart';
import '../services/mcp_config_service.dart';
import '../state/app_state.dart';

class McpClientScreen extends StatefulWidget {
  const McpClientScreen({super.key, this.initialServer});

  final McpServerConfig? initialServer;

  @override
  State<McpClientScreen> createState() => _McpClientScreenState();
}

class _McpClientScreenState extends State<McpClientScreen> {
  late final McpConfigService _configService;
  List<McpServerConfig> _servers = const [];
  McpServerConfig? _selected;
  McpHttpClient? _client;
  List<McpToolInfo> _tools = const [];
  bool _loadingConfig = true;
  bool _connecting = false;
  bool _fetched = false;
  String? _error;
  String? _resultTitle;
  String? _resultText;
  bool _resultError = false;

  @override
  void initState() {
    super.initState();
    _configService = McpConfigService(context.read<AppState>().ssh);
    _selected = widget.initialServer;
    _loadConfig();
  }

  @override
  void dispose() {
    _client?.close();
    super.dispose();
  }

  Future<void> _loadConfig() async {
    try {
      final snapshot = await _configService.load();
      if (!mounted) return;
      McpServerConfig? selected;
      final wanted = _selected?.key;
      if (wanted != null) {
        for (final server in snapshot.servers) {
          if (server.key == wanted) {
            selected = server;
            break;
          }
        }
      }
      selected ??= snapshot.servers.isNotEmpty ? snapshot.servers.first : null;
      if (selected?.key != _selected?.key ||
          selected?.url != _selected?.url ||
          selected?.headers.toString() != _selected?.headers.toString()) {
        _client?.close();
        _client = null;
        _tools = const [];
        _fetched = false;
        _error = null;
        _resultTitle = null;
        _resultText = null;
      }
      setState(() {
        _servers = snapshot.servers;
        _selected = selected;
        _loadingConfig = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loadingConfig = false;
        _error = errText(e);
      });
    }
  }

  void _selectServer(McpServerConfig? server) {
    if (server?.key == _selected?.key) return;
    _client?.close();
    _client = null;
    setState(() {
      _selected = server;
      _tools = const [];
      _fetched = false;
      _connecting = false;
      _error = null;
      _resultTitle = null;
      _resultText = null;
    });
  }

  Future<void> _loadTools() async {
    final server = _selected;
    if (server == null || !server.isRemote || _connecting) return;
    _client?.close();
    final client = McpHttpClient(url: server.url, headers: server.headers);
    setState(() {
      _connecting = true;
      _error = null;
      _tools = const [];
      _fetched = false;
      _resultTitle = null;
      _resultText = null;
    });
    try {
      final tools = await client.listTools();
      if (!mounted || _selected?.key != server.key) {
        client.close();
        return;
      }
      _client = client;
      setState(() {
        _tools = tools;
        _fetched = true;
        _connecting = false;
      });
    } catch (e) {
      client.close();
      if (!mounted || _selected?.key != server.key) return;
      setState(() {
        _connecting = false;
        _fetched = true;
        _error = L10n.t('aiops.client.error', {'error': errText(e)});
      });
    }
  }

  Future<void> _callTool(McpToolInfo tool) async {
    final server = _selected;
    if (server == null || !server.isRemote) return;
    final args = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (_) => _ToolCallDialog(tool: tool),
    );
    if (args == null || !mounted) return;
    final client = _client;
    if (client == null) {
      snack(context, L10n.t('aiops.client.notConnected'));
      return;
    }
    setState(() {
      _resultTitle = tool.name;
      _resultText = null;
      _resultError = false;
      _error = null;
    });
    try {
      final result = await client.callTool(tool.name, args);
      if (!mounted || _selected?.key != server.key) return;
      setState(() {
        _resultText = result.text;
        _resultError = result.isError;
      });
    } on McpClientException catch (e) {
      if (!mounted) return;
      setState(() {
        _resultText = e.message;
        _resultError = true;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _resultText = errText(e);
        _resultError = true;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final selected = _selected;
    return GlassScaffold(
      appBar: AppBar(
        title: Text(L10n.t('aiops.client.title')),
        actions: [
          IconButton(
            tooltip: L10n.t('common.refresh'),
            onPressed: () {
              setState(() => _loadingConfig = true);
              _loadConfig();
            },
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 40),
        children: [
          PageHeader(
            title: L10n.t('aiops.client.title'),
            subtitle: L10n.t('aiops.client.sub'),
            icon: Icons.cable_rounded,
            accent: Palette.sky,
          ),
          const SizedBox(height: 14),
          SoftCard(
            padding: const EdgeInsets.all(12),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(Icons.language_rounded, size: 18),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    L10n.t('aiops.client.directNote'),
                    style: context.theme.textTheme.bodySmall,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          if (_loadingConfig)
            LoadingState(label: L10n.t('aiops.mcp.loading'))
          else if (_servers.isEmpty)
            EmptyState(
              icon: Icons.cable_rounded,
              title: L10n.t('aiops.client.noneTitle'),
              body: L10n.t('aiops.client.noneBody'),
            )
          else ...[
            DropdownButtonFormField<String>(
              initialValue: selected?.key,
              decoration: InputDecoration(
                labelText: L10n.t('aiops.client.pick'),
              ),
              items: [
                for (final server in _servers)
                  DropdownMenuItem(
                    value: server.key,
                    child: Text(
                      '${server.name} · ${server.isRemote ? 'HTTP' : 'stdio'}',
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
              ],
              onChanged: (key) {
                for (final server in _servers) {
                  if (server.key == key) _selectServer(server);
                }
              },
            ),
            const SizedBox(height: 14),
            if (selected != null && !selected.isRemote)
              SoftCard(
                padding: const EdgeInsets.all(14),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    IconBadge(
                      icon: Icons.terminal_rounded,
                      color: Palette.pine,
                      size: 42,
                      radius: 13,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        L10n.t('aiops.client.localOnly'),
                        style: context.theme.textTheme.bodySmall,
                      ),
                    ),
                  ],
                ),
              ),
            if (selected != null && selected.isRemote) ...[
              Row(
                children: [
                  Expanded(
                    child: Text(
                      selected.summary,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: context.theme.textTheme.bodySmall,
                    ),
                  ),
                  const SizedBox(width: 10),
                  FilledButton.icon(
                    onPressed: _connecting ? null : _loadTools,
                    icon: _connecting
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.download_rounded, size: 18),
                    label: Text(
                      _connecting
                          ? L10n.t('aiops.client.connecting')
                          : L10n.t('aiops.client.load'),
                    ),
                  ),
                ],
              ),
              if (_error != null) ...[
                const SizedBox(height: 12),
                SoftCard(
                  padding: const EdgeInsets.all(12),
                  child: Text(
                    _error!,
                    style: TextStyle(color: Palette.rose, fontSize: 12.5),
                  ),
                ),
              ],
              if (_fetched && _tools.isEmpty && _error == null) ...[
                const SizedBox(height: 12),
                SoftCard(
                  padding: const EdgeInsets.all(14),
                  child: Text(
                    L10n.t('aiops.client.noTools'),
                    style: context.theme.textTheme.bodySmall,
                  ),
                ),
              ],
              if (_tools.isNotEmpty) ...[
                const SizedBox(height: 16),
                Text(
                  L10n.t('aiops.client.tools', {'count': '${_tools.length}'}),
                  style: context.theme.textTheme.titleMedium,
                ),
                const SizedBox(height: 8),
                for (final tool in _tools) ...[
                  SoftCard(
                    padding: const EdgeInsets.all(14),
                    onTap: () => _callTool(tool),
                    child: Row(
                      children: [
                        IconBadge(
                          icon: Icons.build_circle_outlined,
                          color: Palette.sky,
                          size: 38,
                          radius: 12,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                tool.name,
                                style: context.theme.textTheme.titleSmall,
                              ),
                              if (tool.description.isNotEmpty) ...[
                                const SizedBox(height: 3),
                                Text(
                                  tool.description,
                                  maxLines: 3,
                                  overflow: TextOverflow.ellipsis,
                                  style: context.theme.textTheme.bodySmall,
                                ),
                              ],
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        Icon(
                          Icons.play_arrow_rounded,
                          color: context.theme.colorScheme.primary,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 8),
                ],
              ],
            ],
            if (_resultText != null || _resultTitle != null) ...[
              const SizedBox(height: 16),
              SoftCard(
                padding: const EdgeInsets.all(14),
                borderColor: _resultError ? Palette.rose : Palette.sky,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(
                          _resultError
                              ? Icons.error_outline_rounded
                              : Icons.check_circle_outline_rounded,
                          size: 18,
                          color: _resultError ? Palette.rose : Palette.pine,
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            '${L10n.t('aiops.client.result')}'
                            '${_resultTitle == null ? '' : ' · $_resultTitle'}',
                            style: context.theme.textTheme.titleSmall,
                          ),
                        ),
                        IconButton(
                          tooltip: L10n.t('common.copy'),
                          onPressed: _resultText == null
                              ? null
                              : () {
                                  Clipboard.setData(
                                    ClipboardData(text: _resultText!),
                                  );
                                  snack(context, L10n.t('common.copied'));
                                },
                          icon: const Icon(Icons.copy_rounded, size: 18),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    if (_resultText == null)
                      const LinearProgressIndicator(minHeight: 2)
                    else
                      SelectableText(
                        _resultText!,
                        style: const TextStyle(
                          fontFamily: 'monospace',
                          fontSize: 12.5,
                          height: 1.4,
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ],
        ],
      ),
    );
  }
}

class _ToolCallDialog extends StatefulWidget {
  final McpToolInfo tool;

  const _ToolCallDialog({required this.tool});

  @override
  State<_ToolCallDialog> createState() => _ToolCallDialogState();
}

class _ToolCallDialogState extends State<_ToolCallDialog> {
  late final TextEditingController _args;
  String? _error;

  @override
  void initState() {
    super.initState();
    _args = TextEditingController(
      text: const JsonEncoder.withIndent('  ').convert(
        _templateFromSchema(widget.tool.inputSchema),
      ),
    );
  }

  @override
  void dispose() {
    _args.dispose();
    super.dispose();
  }

  static Map<String, dynamic> _templateFromSchema(Map<String, dynamic> schema) {
    final properties = schema['properties'];
    final required = schema['required'];
    final result = <String, dynamic>{};
    if (properties is! Map) return result;
    final requiredSet = required is List
        ? required.map((e) => '$e').toSet()
        : const <String>{};
    properties.forEach((key, value) {
      if (!requiredSet.contains('$key') || value is! Map) return;
      final type = value['type'];
      if (value.containsKey('default')) {
        result['$key'] = value['default'];
      } else if (value['enum'] is List && (value['enum'] as List).isNotEmpty) {
        result['$key'] = (value['enum'] as List).first;
      } else if (type == 'string') {
        result['$key'] = '';
      } else if (type == 'integer' || type == 'number') {
        result['$key'] = 0;
      } else if (type == 'boolean') {
        result['$key'] = false;
      } else if (type == 'array') {
        result['$key'] = [];
      } else if (type == 'object') {
        result['$key'] = <String, dynamic>{};
      }
    });
    return result;
  }

  void _submit() {
    final raw = _args.text.trim().isEmpty ? '{}' : _args.text.trim();
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map) {
        setState(() => _error = L10n.t('aiops.client.invalidJson'));
        return;
      }
      Navigator.of(context).pop(
        decoded.map((key, value) => MapEntry('$key', value)),
      );
    } catch (_) {
      setState(() => _error = L10n.t('aiops.client.invalidJson'));
    }
  }

  @override
  Widget build(BuildContext context) {
    final schema = widget.tool.inputSchema;
    return AlertDialog(
      title: Text(
        L10n.t('aiops.client.callTitle', {'name': widget.tool.name}),
        style: context.theme.textTheme.titleMedium,
      ),
      content: SizedBox(
        width: double.maxFinite,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (widget.tool.description.isNotEmpty) ...[
                Text(
                  widget.tool.description,
                  style: context.theme.textTheme.bodySmall,
                ),
                const SizedBox(height: 10),
              ],
              TextField(
                controller: _args,
                minLines: 4,
                maxLines: 10,
                style: const TextStyle(
                  fontFamily: 'monospace',
                  fontSize: 12.5,
                ),
                decoration: InputDecoration(
                  labelText: L10n.t('aiops.client.args'),
                  errorText: _error,
                ),
              ),
              if (schema.isNotEmpty) ...[
                const SizedBox(height: 10),
                Text(
                  L10n.t('aiops.client.schema'),
                  style: context.theme.textTheme.bodySmall,
                ),
                const SizedBox(height: 4),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: Theme.of(
                      context,
                    ).colorScheme.surfaceContainerHighest.withValues(alpha: 0.4),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: SelectableText(
                    const JsonEncoder.withIndent('  ').convert(schema),
                    style: const TextStyle(
                      fontFamily: 'monospace',
                      fontSize: 10.5,
                      height: 1.35,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(L10n.t('common.cancel')),
        ),
        FilledButton(
          onPressed: _submit,
          child: Text(L10n.t('aiops.client.call')),
        ),
      ],
    );
  }
}
