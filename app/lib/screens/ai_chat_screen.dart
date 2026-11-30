import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'package:provider/provider.dart';

import '../core/l10n.dart';
import '../core/theme.dart';
import '../core/widgets.dart';
import '../data/models.dart';
import '../services/opencode_api.dart';
import '../services/remote_file_service.dart';
import '../state/app_state.dart';

List<InlineSpan> _inlineSpans(String text, TextStyle base) {
  final spans = <InlineSpan>[];
  final pattern = RegExp(r'(\*\*[^*]+\*\*|`[^`]+`)');
  var cursor = 0;
  for (final match in pattern.allMatches(text)) {
    if (match.start > cursor) {
      spans.add(TextSpan(text: text.substring(cursor, match.start), style: base));
    }
    final token = match.group(0)!;
    if (token.startsWith('**')) {
      spans.add(TextSpan(
        text: token.substring(2, token.length - 2),
        style: base.copyWith(fontWeight: FontWeight.w800),
      ));
    } else {
      spans.add(TextSpan(
        text: token.substring(1, token.length - 1),
        style: base.copyWith(
          fontFamily: 'monospace',
          backgroundColor: Palette.creamDeep,
        ),
      ));
    }
    cursor = match.end;
  }
  if (cursor < text.length) {
    spans.add(TextSpan(text: text.substring(cursor), style: base));
  }
  return spans;
}

Widget _codeBlock(String code) => Container(
      width: double.infinity,
      margin: const EdgeInsets.symmetric(vertical: 5),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: Palette.creamDeep.withValues(alpha: 0.6),
        borderRadius: BorderRadius.circular(10),
      ),
      child: SelectableText(
        code,
        style: const TextStyle(fontFamily: 'monospace', fontSize: 11.5, height: 1.4),
      ),
    );

/// Perender Markdown ringan: heading, bullet, tebal, `kode`, dan blok kode.
Widget _assistantMarkdown(String text) {
  final base = const TextStyle(color: Palette.ink, fontSize: 13, height: 1.45);
  final widgets = <Widget>[];
  var inCode = false;
  final codeBuffer = <String>[];

  for (final raw in text.split('\n')) {
    final line = raw.trimRight();
    if (line.trim() == '```') {
      if (codeBuffer.isNotEmpty) {
        widgets.add(_codeBlock(codeBuffer.join('\n')));
        codeBuffer.clear();
      }
      inCode = !inCode;
      continue;
    }
    if (inCode) {
      codeBuffer.add(raw);
      continue;
    }
    if (line.trim().isEmpty) {
      widgets.add(const SizedBox(height: 6));
      continue;
    }
    final trimmed = line.trimLeft();
    final heading = trimmed.startsWith('#');
    final bullet = trimmed.startsWith('- ') || trimmed.startsWith('* ');
    final content = heading
        ? trimmed.replaceFirst(RegExp(r'^#+\s*'), '')
        : (bullet ? trimmed.substring(2) : line);
    final style = base.copyWith(
      fontWeight: heading ? FontWeight.w800 : FontWeight.normal,
      fontSize: heading ? 15 : 13,
    );
    widgets.add(
      Padding(
        padding: EdgeInsets.only(left: bullet ? 10 : 0, top: heading ? 4 : 0),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (bullet)
              const Text('•  ',
                  style: TextStyle(color: Palette.tangerineDeep, fontSize: 13)),
            Expanded(
              child: SelectableText.rich(
                TextSpan(style: style, children: _inlineSpans(content, style)),
              ),
            ),
          ],
        ),
      ),
    );
  }
  if (codeBuffer.isNotEmpty) widgets.add(_codeBlock(codeBuffer.join('\n')));
  return Column(crossAxisAlignment: CrossAxisAlignment.start, children: widgets);
}

class _Message {
  final bool isUser;
  final DateTime time;
  String text;
  bool loading;
  final String? model;

  _Message(
    this.isUser, {
    this.text = '',
    this.loading = false,
    this.model,
    DateTime? time,
  }) : time = time ?? DateTime.now();
}

class _OutputFile {
  final String name;
  final String localPath;
  final String remotePath;

  const _OutputFile({
    required this.name,
    required this.localPath,
    required this.remotePath,
  });
}

class AiChatScreen extends StatefulWidget {
  const AiChatScreen({super.key});

  @override
  State<AiChatScreen> createState() => _AiChatScreenState();
}

class _AiChatScreenState extends State<AiChatScreen> {
  final _messages = <_Message>[];
  final _controller = TextEditingController();
  final _scroll = ScrollController();
  late final OpenCodeApi _api;
  late final RemoteFileService _files;
  late final String _serverKey;
  List<AiModel> _models = [];
  AiModel? _selected;
  String? _attachedName;
  Uint8List? _attachedBytes;
  String? _initError;
  bool _initializing = true;
  bool _busy = false;
  String? _remoteSessionId;
  String? _localSessionId;
  List<ChatSession> _sessions = [];
  final List<_OutputFile> _outputs = [];
  final Set<String> _downloaded = {};

  @override
  void initState() {
    super.initState();
    final state = context.read<AppState>();
    _api = OpenCodeApi(state.ssh, reconnect: state.reconnect);
    _files = _api.files;
    _serverKey = state.serverKey ??
        '${state.profile?.host ?? 'unknown'}:${state.profile?.port ?? 22}';
    _loadSessions();
    _messages.add(_Message(false, text: L10n.t('ai.connecting')));
    _init();
  }

  Future<void> _loadSessions() async {
    final sessions = await context.read<AppState>().store.loadChatSessions(_serverKey);
    if (!mounted) return;
    setState(() => _sessions = sessions);
  }

  Future<void> _saveSession() async {
    final id = _localSessionId;
    if (id == null) return;
    final userMessages = _messages.where((m) => m.isUser).toList();
    if (userMessages.isEmpty) return;
    final first = userMessages.first.text.trim();
    final title = first.length > 42 ? '${first.substring(0, 42)}…' : first;
    final session = ChatSession(
      id: id,
      title: title.isEmpty ? 'Percakapan' : title,
      modelKey: _selected?.key ?? '',
      remoteId: _remoteSessionId,
      updated: DateTime.now(),
      messages: _messages
          .where((m) => !m.loading && m.text.trim().isNotEmpty)
          .map((m) => ChatMessage(
                isUser: m.isUser,
                text: m.text,
                time: m.time,
                model: m.model,
              ))
          .toList(),
    );
    final updated = [
      session,
      ..._sessions.where((s) => s.id != id),
    ];
    setState(() => _sessions = updated);
    await context.read<AppState>().store.saveChatSessions(_serverKey, updated);
  }

  Future<void> _init() async {
    try {
      await _api.prepare();
      final models = await _api.models();
      AiModel? preferred;
      for (final m in models) {
        if (m.key == 'google/gemini-3.5-flash-lite') preferred = m;
      }
      if (!mounted) return;
      setState(() {
        _models = models;
        _selected = preferred ?? (models.isNotEmpty ? models.first : null);
        _initializing = false;
        _messages
          ..clear()
          ..add(_Message(
            false,
            text: models.isEmpty
                ? L10n.t('ai.noModels')
                : L10n.t('ai.welcome', {'model': _selected!.label}),
          ));
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _initError = '$e';
        _initializing = false;
        _messages
          ..clear()
          ..add(_Message(false, text: L10n.t('ai.connectFailed', {'error': '$e'})));
      });
    }
  }

  void _newChat() {
    HapticFeedback.selectionClick();
    setState(() {
      _messages
        ..clear()
        ..add(_Message(
          false,
          text: _selected == null
              ? L10n.t('ai.noModels')
              : L10n.t('ai.welcome', {'model': _selected!.label}),
        ));
      _remoteSessionId = null;
      _localSessionId = null;
      _attachedName = null;
      _attachedBytes = null;
    });
  }

  Future<void> _openSession(ChatSession session) async {
    AiModel? model;
    for (final m in _models) {
      if (m.key == session.modelKey) model = m;
    }
    setState(() {
      _selected = model ?? _selected;
      _remoteSessionId = session.remoteId;
      _localSessionId = session.id;
      _messages
        ..clear()
        ..addAll(session.messages.map((m) => _Message(
              m.isUser,
              text: m.text,
              model: m.model,
              time: m.time,
            )));
    });
    _scrollToBottom();
  }

  Future<void> _showHistory() async {
    await _loadSessions();
    if (!mounted) return;
    showModalBottomSheet(
      context: context,
      backgroundColor: context.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) => Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(L10n.t('ai.history'), style: ctx.theme.textTheme.titleLarge),
              const SizedBox(height: 10),
              if (_sessions.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 24),
                  child: Center(child: Text(L10n.t('ai.emptyHistory'))),
                )
              else
                Flexible(
                  child: ListView.builder(
                    shrinkWrap: true,
                    itemCount: _sessions.length,
                    itemBuilder: (ctx, index) {
                      final session = _sessions[index];
                      return ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: const Icon(Icons.chat_bubble_outline_rounded,
                            color: Palette.tangerineDeep),
                        title: Text(session.title,
                            maxLines: 1, overflow: TextOverflow.ellipsis),
                        subtitle: Text(
                          '${session.messages.length} pesan • '
                          '${session.updated.day}/${session.updated.month} '
                          '${session.updated.hour.toString().padLeft(2, '0')}:'
                          '${session.updated.minute.toString().padLeft(2, '0')}',
                        ),
                        trailing: IconButton(
                          tooltip: L10n.t('ai.deleteSession'),
                          icon: const Icon(Icons.delete_outline_rounded,
                              color: Palette.rose),
                          onPressed: () async {
                            final updated = _sessions
                                .where((s) => s.id != session.id)
                                .toList();
                            setState(() => _sessions = updated);
                            await context
                                .read<AppState>()
                                .store
                                .saveChatSessions(_serverKey, updated);
                            setSheetState(() {});
                          },
                        ),
                        onTap: () {
                          Navigator.pop(ctx);
                          _openSession(session);
                        },
                      );
                    },
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _pickModel() async {
    if (_models.isEmpty) return;
    final picked = await showModalBottomSheet<AiModel>(
      context: context,
      backgroundColor: context.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (ctx) => ListView.builder(
        padding: const EdgeInsets.all(20),
        itemCount: _models.length,
        itemBuilder: (context, index) {
          final model = _models[index];
          return ListTile(
            leading: const Icon(Icons.smart_toy_rounded,
                color: Palette.tangerineDeep),
            title: Text(model.label),
            subtitle: Text(model.key),
            selected: model.key == _selected?.key,
            onTap: () => Navigator.pop(ctx, model),
          );
        },
      ),
    );
    if (picked != null && mounted) {
      setState(() => _selected = picked);
    }
  }

  Future<void> _pickFile() async {
    final result = await FilePicker.pickFiles(withData: true);
    final picked = result?.files.single;
    if (picked == null || !mounted) return;
    if (picked.bytes == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('File tidak bisa dibaca. Coba file lain.')),
      );
      return;
    }
    setState(() {
      _attachedName = picked.name;
      _attachedBytes = picked.bytes;
    });
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scroll.hasClients) {
        _scroll.animateTo(
          _scroll.position.maxScrollExtent,
          duration: const Duration(milliseconds: 180),
          curve: Curves.easeOut,
        );
      }
    });
  }

  Future<void> _send() async {
    final prompt = _controller.text.trim();
    if (prompt.isEmpty || _busy || _selected == null || _api.isReady == false) {
      return;
    }
    HapticFeedback.lightImpact();
    final user = _Message(true, text: prompt, model: _selected!.key);
    final assistant = _Message(false, loading: true, model: _selected!.key);
    setState(() {
      _localSessionId ??= '${DateTime.now().millisecondsSinceEpoch}';
      _messages.addAll([user, assistant]);
      _busy = true;
      _controller.clear();
    });
    _scrollToBottom();

    String? remotePath;
    try {
      if (_attachedBytes != null && _attachedName != null) {
        try {
          await _files.uploadBytes(
            _attachedBytes!,
            RemoteFileService.uploadDir,
            _attachedName!,
          );
          remotePath = '${RemoteFileService.uploadDir}/$_attachedName';
        } catch (e) {
          if (mounted) {
            setState(() {
              _messages.add(_Message(false,
                  text: '⚠️ Lampiran gagal di-upload: $e. '
                      'Chat tetap dilanjutkan tanpa lampiran.'));
            });
          }
        }
      }
      final startedAt = DateTime.now();
      final reply = await _api.chat(
        text: prompt,
        model: _selected!,
        uploadedPath: remotePath,
        sessionId: _remoteSessionId,
        onProgress: (partial) {
          if (!mounted) return;
          setState(() {
            assistant.loading = true;
            assistant.text = partial;
          });
          _scrollToBottom();
        },
      );
      if (!mounted) return;
      setState(() {
        assistant.loading = false;
        assistant.text = reply.text;
        _remoteSessionId = reply.sessionId;
      });
      _scrollToBottom();
      await _saveSession();
      await _collectOutputs(since: startedAt);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        assistant.loading = false;
        assistant.text = 'Error: $e';
      });
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
          _attachedName = null;
          _attachedBytes = null;
        });
      }
    }
  }

  Future<void> _collectOutputs({DateTime? since}) async {
    try {
      final outputs = await _files.outputs(since: since);
      if (outputs.isEmpty || !mounted) return;
      final dir = await getApplicationDocumentsDirectory();
      final target = Directory('${dir.path}/serversaku/ai_outputs')
        ..createSync(recursive: true);
      final added = <String>[];
      for (final out in outputs.take(8)) {
        if (_downloaded.contains(out.name)) continue;
        final local = '${target.path}/${out.name}';
        try {
          await _files.downloadFile(out.path, local);
          _downloaded.add(out.name);
          _outputs.add(_OutputFile(
            name: out.name,
            localPath: local,
            remotePath: out.path,
          ));
          added.add(out.name);
        } catch (_) {}
      }
      if (added.isNotEmpty && mounted) {
        setState(() {
          _messages.add(_Message(
            false,
            text: '📥 ${L10n.t('ai.outputs')}: ${added.join(', ')}',
          ));
        });
        _scrollToBottom();
      }
    } catch (_) {}
  }

  Future<void> _showOutputs() async {
    if (_outputs.isEmpty) {
      await _collectOutputs();
    }
    if (!mounted) return;
    showModalBottomSheet(
      context: context,
      backgroundColor: context.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(L10n.t('ai.outputs'), style: ctx.theme.textTheme.titleLarge),
            const SizedBox(height: 10),
            if (_outputs.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 24),
                child: Center(child: Text(L10n.t('common.empty'))),
              )
            else
              Flexible(
                child: ListView.builder(
                  shrinkWrap: true,
                  itemCount: _outputs.length,
                  itemBuilder: (ctx, index) {
                    final file = _outputs[index];
                    return ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: const Icon(Icons.insert_drive_file_rounded,
                          color: Palette.pine),
                      title: Text(file.name,
                          maxLines: 1, overflow: TextOverflow.ellipsis),
                      subtitle: Text(file.remotePath,
                          maxLines: 1, overflow: TextOverflow.ellipsis),
                      onTap: () => _previewOutput(file),
                    );
                  },
                ),
              ),
          ],
        ),
      ),
    );
  }

  Future<void> _previewOutput(_OutputFile file) async {
    final lower = file.name.toLowerCase();
    final isImage = ['.png', '.jpg', '.jpeg', '.gif', '.webp']
        .any(lower.endsWith);
    final isText = ['.txt', '.md', '.json', '.log', '.sh', '.py', '.js', '.ts',
            '.dart', '.php', '.html', '.css', '.sql', '.yaml', '.yml', '.csv']
        .any(lower.endsWith);
    Widget child;
    if (isImage) {
      child = Image.file(File(file.localPath), fit: BoxFit.contain);
    } else if (isText) {
      final text = await File(file.localPath).readAsString();
      child = SelectableText(
        text,
        style: const TextStyle(fontFamily: 'monospace', fontSize: 11.5),
      );
    } else {
      child = Padding(
        padding: const EdgeInsets.all(20),
        child: Text(L10n.t('file.previewUnsupported')),
      );
    }
    if (!mounted) return;
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: context.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(file.name, style: ctx.theme.textTheme.titleLarge),
            const SizedBox(height: 12),
            SizedBox(
              height: 420,
              width: double.infinity,
              child: SingleChildScrollView(child: child),
            ),
          ],
        ),
      ),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    _scroll.dispose();
    _api.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(L10n.t('ai.title')),
        actions: [
          IconButton(
            tooltip: L10n.t('ai.newChat'),
            onPressed: _newChat,
            icon: const Icon(Icons.add_comment_outlined),
          ),
          IconButton(
            tooltip: L10n.t('ai.history'),
            onPressed: _showHistory,
            icon: const Icon(Icons.history_rounded),
          ),
          IconButton(
            tooltip: L10n.t('ai.outputs'),
            onPressed: _showOutputs,
            icon: Badge(
              isLabelVisible: _outputs.isNotEmpty,
              label: Text('${_outputs.length}'),
              child: const Icon(Icons.folder_open_rounded),
            ),
          ),
        ],
      ),
      body: Column(
        children: [
          Material(
            color: Palette.tangerine.withValues(alpha: 0.12),
            child: InkWell(
              onTap: _pickModel,
              child: Padding(
                padding: const EdgeInsets.symmetric(
                    horizontal: 18, vertical: 10),
                child: Row(
                  children: [
                    const Icon(Icons.auto_awesome_rounded,
                        size: 16, color: Palette.tangerineDeep),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        _initializing
                            ? L10n.t('ai.loadingModels')
                            : L10n.t('ai.model', {
                                'model': '${_selected?.label ?? L10n.t('ai.noModel')}'
                                    '  •  ${_selected?.key ?? "-"}',
                              }),
                        style: context.theme.textTheme.bodySmall?.copyWith(
                          color: Palette.tangerineDeep,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    const Icon(Icons.expand_more_rounded, size: 18),
                  ],
                ),
              ),
            ),
          ),
          if (_initError != null)
            Padding(
              padding: const EdgeInsets.all(12),
              child: Text(_initError!,
                  style: const TextStyle(color: Palette.rose, fontSize: 12)),
            ),
          if (_attachedName != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
              child: Chip(
                avatar: const Icon(Icons.attach_file_rounded, size: 16),
                label: Text(
                  _attachedName!,
                  overflow: TextOverflow.ellipsis,
                ),
                onDeleted: () => setState(() {
                  _attachedName = null;
                  _attachedBytes = null;
                }),
              ),
            ),
          Expanded(
            child: ListView.builder(
              controller: _scroll,
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
              itemCount: _messages.length,
              itemBuilder: (context, index) {
                final message = _messages[index];
                final isUser = message.isUser;
                final bubbleColor = isUser
                    ? Palette.neoYellow
                    : (context.isDark ? Palette.surfaceDark : Palette.neoPink);
                final timeText =
                    '${message.time.hour.toString().padLeft(2, '0')}:'
                    '${message.time.minute.toString().padLeft(2, '0')}';
                return Align(
                  alignment:
                      isUser ? Alignment.centerRight : Alignment.centerLeft,
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      maxWidth: MediaQuery.of(context).size.width * 0.86,
                    ),
                    child: Container(
                      margin: const EdgeInsets.symmetric(vertical: 6),
                      padding: const EdgeInsets.all(13),
                      decoration: BoxDecoration(
                        color: bubbleColor,
                        borderRadius: BorderRadius.only(
                          topLeft: const Radius.circular(18),
                          topRight: const Radius.circular(18),
                          bottomLeft: Radius.circular(isUser ? 18 : 4),
                          bottomRight: Radius.circular(isUser ? 4 : 18),
                        ),
                        border: Border.all(color: Palette.neoBorder, width: 2),
                        boxShadow: const [
                          BoxShadow(
                            color: Palette.neoBorder,
                            offset: Offset(4, 4),
                            blurRadius: 0,
                          ),
                        ],
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              CircleAvatar(
                                radius: 13,
                                backgroundColor: Palette.ink,
                                child: Icon(
                                  isUser
                                      ? Icons.person_rounded
                                      : Icons.smart_toy_rounded,
                                  size: 14,
                                  color: Colors.white,
                                ),
                              ),
                              const SizedBox(width: 8),
                              Text(
                                isUser
                                    ? L10n.t('ai.you')
                                    : (_selected?.label ?? 'OpenCode'),
                                style: const TextStyle(
                                  color: Palette.ink,
                                  fontWeight: FontWeight.w800,
                                  fontSize: 12,
                                ),
                              ),
                              const SizedBox(width: 8),
                              Text(
                                timeText,
                                style: const TextStyle(
                                  color: Palette.inkSoft,
                                  fontSize: 10,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              if (!isUser &&
                                  !message.loading &&
                                  message.text.isNotEmpty)
                                IconButton(
                                  tooltip: L10n.t('common.copy'),
                                  visualDensity: VisualDensity.compact,
                                  padding: EdgeInsets.zero,
                                  constraints: const BoxConstraints(
                                      minWidth: 26, minHeight: 26),
                                  icon: const Icon(Icons.copy_rounded,
                                      size: 15, color: Palette.inkSoft),
                                  onPressed: () {
                                    Clipboard.setData(
                                        ClipboardData(text: message.text));
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(
                                        content: Text(L10n.t('common.copied')),
                                      ),
                                    );
                                  },
                                ),
                            ],
                          ),
                          const SizedBox(height: 9),
                          isUser
                              ? SelectableText(
                                  message.text,
                                  style: const TextStyle(
                                    color: Palette.ink,
                                    fontSize: 14,
                                    height: 1.45,
                                  ),
                                )
                              : _assistantMarkdown(message.text),
                          if (message.loading)
                            const Padding(
                              padding: EdgeInsets.only(top: 10),
                              child: SizedBox(
                                width: 16,
                                height: 16,
                                child:
                                    CircularProgressIndicator(strokeWidth: 2),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 4, 12, 12),
            child: SoftCard(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
              child: Row(
                children: [
                  IconButton(
                    tooltip: L10n.t('ai.attach'),
                    onPressed: _busy ? null : _pickFile,
                    icon: const Icon(Icons.attach_file_rounded,
                        color: Palette.tangerineDeep),
                  ),
                  Expanded(
                    child: TextField(
                      controller: _controller,
                      enabled: !_busy && _api.isReady,
                      maxLines: 3,
                      minLines: 1,
                      decoration: InputDecoration(
                        hintText: L10n.t('ai.hint'),
                        border: InputBorder.none,
                        enabledBorder: InputBorder.none,
                        focusedBorder: InputBorder.none,
                      ),
                      onSubmitted: (_) => _send(),
                    ),
                  ),
                  _busy
                      ? IconButton(
                          tooltip: L10n.t('ai.stop'),
                          onPressed: () async {
                            await _api.interrupt();
                            if (mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(content: Text(L10n.t('ai.stopping'))),
                              );
                            }
                          },
                          icon: const Icon(Icons.stop_circle_rounded,
                              color: Palette.rose),
                        )
                      : IconButton(
                          tooltip: L10n.t('ai.send'),
                          onPressed: _send,
                          icon: const Icon(Icons.send_rounded,
                              color: Palette.tangerineDeep),
                        ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
