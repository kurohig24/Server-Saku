import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/confirm.dart';
import '../core/format.dart';
import '../core/l10n.dart';
import '../core/theme.dart';
import '../core/widgets.dart';
import '../services/ai_context_service.dart';
import '../services/ai_toolkit.dart';
import '../services/ai_usage_service.dart';
import '../services/hermes_api.dart';
import '../state/app_state.dart';
import 'ai_prompt_library_sheet.dart';
import 'ai_chat_screen.dart';
import 'hermes_settings_screen.dart';

class _HermesMessage {
  _HermesMessage(this.isUser, {required this.text, this.loading = false})
    : time = DateTime.now();

  final bool isUser;
  final DateTime time;
  String text;
  bool loading;
  final List<String> activity = [];
}

/// Chat dengan Hermes Agent. Dipilih dari popup agen saat menekan tombol AI.
class HermesChatScreen extends StatefulWidget {
  const HermesChatScreen({
    super.key,
    this.onSwitchAgent,
    this.initialContext = '',
  });

  final VoidCallback? onSwitchAgent;

  /// Ringkasan percakapan dari agen sebelumnya (handoff OpenCode → Hermes).
  final String initialContext;

  @override
  State<HermesChatScreen> createState() => _HermesChatScreenState();
}

class _HermesChatScreenState extends State<HermesChatScreen> {
  final _messages = <_HermesMessage>[];
  final _controller = TextEditingController();
  final _focus = FocusNode();
  final _scroll = ScrollController();
  late final HermesApi _api;
  HermesStatus _status = HermesStatus.missing;
  bool _loading = true;
  bool _busy = false;
  bool _installing = false;
  bool _yolo = false;
  String? _sessionId;
  String? _error;
  String _handoff = '';
  String _serverKey = '';

  @override
  void initState() {
    super.initState();
    final state = context.read<AppState>();
    _api = HermesApi(state.ssh, reconnect: state.reconnect);
    _serverKey =
        state.serverKey ??
        '${state.profile?.host ?? 'unknown'}:${state.profile?.port ?? 22}';
    _handoff = widget.initialContext.trim();
    _loadStatus();
    _loadYolo();
  }

  Future<void> _loadYolo() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() => _yolo = prefs.getBool('hermes_yolo') ?? false);
  }

  @override
  void dispose() {
    _controller.dispose();
    _focus.dispose();
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _loadStatus() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final status = await _api.status();
      if (!mounted) return;
      setState(() {
        _status = status;
        _loading = false;
      });
      if (status.installed && _messages.isEmpty) {
        _messages.add(
          _HermesMessage(
            false,
            text: status.configured
                ? L10n.t('hermes.welcome', {'model': status.model})
                : L10n.t('hermes.needConfig'),
          ),
        );
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = errText(e);
        _loading = false;
      });
    }
  }

  Future<void> _install() async {
    if (_installing) return;
    setState(() => _installing = true);
    final log = ValueNotifier<String>('');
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
          title: Text(L10n.t('hermes.installing')),
          content: SizedBox(
            width: double.maxFinite,
            height: 240,
            child: ValueListenableBuilder<String>(
              valueListenable: log,
              builder: (_, text, __) => Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const LinearProgressIndicator(minHeight: 4),
                  const SizedBox(height: 10),
                  Expanded(
                    child: SingleChildScrollView(
                      reverse: true,
                      child: Text(
                        text.trim().isEmpty
                            ? L10n.t('hermes.installerWaiting')
                            : text,
                        style: const TextStyle(
                          fontFamily: 'monospace',
                          fontSize: 10.5,
                          height: 1.3,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    try {
      final result = await _api.installAndVerify(
        onLog: (text) => log.value = text,
      );
      close();
      final state = context.read<AppState>();
      await state.audit.log(
        'Hermes: install',
        result,
        server: state.serverKey,
        risk: 'warn',
      );
      if (!mounted) return;
      snack(context, result);
      await _loadStatus();
    } catch (e) {
      close();
      if (!mounted) return;
      snack(context, L10n.t('common.failed', {'error': errText(e)}));
    } finally {
      log.dispose();
      if (mounted) setState(() => _installing = false);
    }
  }

  Future<void> _configure() async {
    final model = TextEditingController(text: _status.model);
    final provider = TextEditingController(text: _status.provider);
    final key = TextEditingController();
    var envKey = _envKeyFor(_status.provider);
    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (sheetContext) => StatefulBuilder(
        builder: (sheetContext, setSheetState) => SafeArea(
          child: Padding(
            padding: EdgeInsets.fromLTRB(
              20,
              0,
              20,
              20 + MediaQuery.viewInsetsOf(sheetContext).bottom,
            ),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    L10n.t('hermes.configure'),
                    style: sheetContext.theme.textTheme.titleLarge,
                  ),
                  const SizedBox(height: 6),
                  Text(
                    L10n.t('hermes.configureSub'),
                    style: sheetContext.theme.textTheme.bodySmall,
                  ),
                  const SizedBox(height: 14),
                  TextField(
                    controller: provider,
                    decoration: InputDecoration(
                      labelText: L10n.t('hermes.provider'),
                      hintText: 'openrouter',
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: model,
                    decoration: InputDecoration(
                      labelText: L10n.t('hermes.model'),
                      hintText: 'anthropic/claude-sonnet-4.6',
                    ),
                  ),
                  const SizedBox(height: 10),
                  DropdownButtonFormField<String>(
                    initialValue: envKey,
                    decoration: InputDecoration(
                      labelText: L10n.t('hermes.envKey'),
                    ),
                    items: const [
                      DropdownMenuItem(
                        value: 'OPENROUTER_API_KEY',
                        child: Text('OPENROUTER_API_KEY'),
                      ),
                      DropdownMenuItem(
                        value: 'ANTHROPIC_API_KEY',
                        child: Text('ANTHROPIC_API_KEY'),
                      ),
                      DropdownMenuItem(
                        value: 'OPENAI_API_KEY',
                        child: Text('OPENAI_API_KEY'),
                      ),
                      DropdownMenuItem(
                        value: 'DEEPSEEK_API_KEY',
                        child: Text('DEEPSEEK_API_KEY'),
                      ),
                      DropdownMenuItem(
                        value: 'GOOGLE_API_KEY',
                        child: Text('GOOGLE_API_KEY'),
                      ),
                      DropdownMenuItem(
                        value: 'XAI_API_KEY',
                        child: Text('XAI_API_KEY'),
                      ),
                      DropdownMenuItem(
                        value: 'HF_TOKEN',
                        child: Text('HF_TOKEN'),
                      ),
                    ],
                    onChanged: (value) =>
                        setSheetState(() => envKey = value ?? envKey),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: key,
                    obscureText: true,
                    decoration: InputDecoration(
                      labelText: L10n.t('hermes.apiKey'),
                      helperText: L10n.t('hermes.apiKeyHelp'),
                    ),
                  ),
                  const SizedBox(height: 16),
                  FilledButton.icon(
                    onPressed: () => Navigator.of(sheetContext).pop(true),
                    icon: const Icon(Icons.save_rounded),
                    label: Text(L10n.t('common.save')),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    if (saved == true) {
      try {
        final result = await _api.configure(
          model: model.text,
          provider: provider.text,
          apiKey: key.text,
          envKey: envKey,
        );
        if (!mounted) return;
        snack(context, result);
        await _loadStatus();
      } catch (e) {
        if (!mounted) return;
        snack(context, L10n.t('common.failed', {'error': errText(e)}));
      }
    }
    model.dispose();
    provider.dispose();
    key.dispose();
  }

  static String _envKeyFor(String provider) {
    final value = provider.toLowerCase();
    if (value.contains('anthropic')) return 'ANTHROPIC_API_KEY';
    if (value.contains('openai')) return 'OPENAI_API_KEY';
    if (value.contains('deepseek')) return 'DEEPSEEK_API_KEY';
    if (value.contains('gemini') || value.contains('google')) {
      return 'GOOGLE_API_KEY';
    }
    if (value.contains('xai') || value.contains('grok')) return 'XAI_API_KEY';
    if (value.contains('hugging')) return 'HF_TOKEN';
    return 'OPENROUTER_API_KEY';
  }

  Future<void> _openPromptLibrary() async {
    final prompt = await showAiPromptLibrary(
      context,
      context.read<AppState>().store,
      serverKey: _serverKey,
    );
    if (prompt == null || prompt.trim().isEmpty || !mounted) return;
    final redacted = AiRedactor.redact(prompt);
    if (redacted.count > 0 && mounted) {
      snack(context, L10n.t('ai.redacted', {'count': '${redacted.count}'}));
    }
    _controller.text = redacted.text;
    _controller.selection = TextSelection.collapsed(
      offset: _controller.text.length,
    );
    _focus.requestFocus();
  }

  Future<void> _hopToOpenCode() async {
    final summary = AiCompaction.handoff(
      _messages
          .where((m) => !m.loading && m.text.trim().isNotEmpty)
          .map((m) => (isUser: m.isUser, text: m.text))
          .toList(),
    );
    if (!mounted) return;
    await Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => AiChatScreen(initialContext: summary)),
    );
  }

  Future<void> _send() async {
    final prompt = _controller.text.trim();
    if (prompt.isEmpty || _busy) return;
    if (!_status.installed) {
      snack(context, L10n.t('hermes.notInstalledShort'));
      return;
    }
    if (!_status.configured) {
      await _configure();
      return;
    }
    _controller.clear();
    HapticFeedback.selectionClick();
    final message = _HermesMessage(true, text: prompt);
    final reply = _HermesMessage(false, text: '', loading: true);
    setState(() {
      _messages
        ..add(message)
        ..add(reply);
      _busy = true;
    });
    _scrollToBottom();
    try {
      final redaction = AiRedactor.redact(prompt);
      if (redaction.count > 0 && mounted) {
        snack(context, L10n.t('ai.redacted', {'count': '${redaction.count}'}));
      }
      final contextText = await AiServerContext.build(context.read<AppState>());
      final prefixes = [
        contextText,
        _handoff,
      ].where((value) => value.trim().isNotEmpty).toList();
      final effective = prefixes.isEmpty
          ? redaction.text
          : '${prefixes.join('\n\n')}\n\n${redaction.text}';
      final result = await _api.chat(
        prompt: effective,
        sessionId: _sessionId,
        yolo: _yolo,
        onProgress: (partial) {
          if (!mounted) return;
          setState(() {
            reply
              ..text = partial
              ..loading = true;
          });
          _scrollToBottom();
        },
        onTool: (event) {
          if (!mounted) return;
          final detail = event.detail == null ? '' : ': ${event.detail}';
          setState(() {
            reply.activity.add(
              '${event.finished ? '✓' : '→'} ${event.name}$detail',
            );
          });
        },
      );
      if (!mounted) return;
      setState(() {
        _sessionId = result.sessionId;
        reply
          ..text = result.text
          ..loading = false;
        _handoff = '';
      });
      final state = context.read<AppState>();
      state.audit.log(
        'Hermes: chat',
        prompt.length > 180 ? '${prompt.substring(0, 180)}…' : prompt,
        server: state.serverKey,
        risk: 'safe',
      );
      try {
        await AiUsageService.record(
          store: state.store,
          agent: 'hermes',
          model: _status.model.isEmpty ? 'hermes' : _status.model,
          inputText: effective,
          outputText: result.text,
          sessionId: result.sessionId,
        );
      } catch (_) {}
    } catch (e) {
      if (!mounted) return;
      setState(() {
        reply
          ..text = L10n.t('common.failed', {'error': errText(e)})
          ..loading = false;
      });
    } finally {
      if (mounted) setState(() => _busy = false);
      _scrollToBottom();
    }
  }

  Future<void> _stop() async {
    await _api.stop();
    if (!mounted) return;
    setState(() => _busy = false);
  }

  void _newChat() {
    setState(() {
      _messages.clear();
      _sessionId = null;
      _handoff = '';
      _messages.add(
        _HermesMessage(
          false,
          text: _status.configured
              ? L10n.t('hermes.welcome', {'model': _status.model})
              : L10n.t('hermes.needConfig'),
        ),
      );
    });
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scroll.hasClients) return;
      _scroll.animateTo(
        _scroll.position.maxScrollExtent + 80,
        duration: const Duration(milliseconds: 260),
        curve: Curves.easeOutCubic,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    return GlassScaffold(
      appBar: AppBar(
        title: const Text('Hermes'),
        actions: [
          IconButton(
            tooltip: L10n.t('ai.promptTitle'),
            onPressed: _openPromptLibrary,
            icon: const Icon(Icons.library_books_rounded),
          ),
          IconButton(
            tooltip: L10n.t('agent.handoffOpencode'),
            onPressed: _hopToOpenCode,
            icon: const Icon(Icons.smart_toy_outlined),
          ),
          if (widget.onSwitchAgent != null)
            IconButton(
              tooltip: L10n.t('agent.switch'),
              onPressed: widget.onSwitchAgent,
              icon: const Icon(Icons.swap_horiz_rounded),
            ),
          IconButton(
            tooltip: L10n.t('ai.newChat'),
            onPressed: _newChat,
            icon: const Icon(Icons.add_comment_outlined),
          ),
          IconButton(
            tooltip: L10n.t('hermes.settings'),
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const HermesSettingsScreen()),
            ),
            icon: const Icon(Icons.tune_rounded),
          ),
        ],
      ),
      body: Column(
        children: [
          _statusBanner(),
          Expanded(
            child: ListView.builder(
              controller: _scroll,
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
              itemCount: _messages.length,
              itemBuilder: (context, index) => _bubble(_messages[index]),
            ),
          ),
          _inputBar(),
        ],
      ),
    );
  }

  Widget _statusBanner() {
    if (_loading) {
      return const Padding(
        padding: EdgeInsets.fromLTRB(16, 10, 16, 0),
        child: LinearProgressIndicator(minHeight: 3),
      );
    }
    if (_error != null) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
        child: SoftCard(
          color: Palette.rose.withValues(alpha: 0.12),
          padding: const EdgeInsets.all(12),
          child: Text(
            _error!,
            style: const TextStyle(color: Palette.rose, fontSize: 11.5),
          ),
        ),
      );
    }
    if (!_status.installed) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
        child: SoftCard(
          color: Palette.tangerine.withValues(alpha: 0.12),
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                L10n.t('hermes.notInstalled'),
                style: context.theme.textTheme.titleSmall,
              ),
              const SizedBox(height: 4),
              Text(
                L10n.t('hermes.notInstalledBody'),
                style: context.theme.textTheme.bodySmall,
              ),
              const SizedBox(height: 10),
              FilledButton.icon(
                onPressed: _installing ? null : _install,
                icon: _installing
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.download_rounded),
                label: Text(L10n.t('hermes.install')),
              ),
            ],
          ),
        ),
      );
    }
    return Material(
      color: Palette.lavender.withValues(alpha: 0.12),
      child: InkWell(
        onTap: _configure,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
          child: Row(
            children: [
              const Icon(
                Icons.smart_toy_rounded,
                size: 17,
                color: Palette.lavender,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  _status.configured
                      ? '${_status.model}  •  ${_status.version}'
                      : L10n.t('hermes.needConfigShort'),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    color: Palette.lavender,
                  ),
                ),
              ),
              const Icon(Icons.expand_more_rounded, size: 18),
            ],
          ),
        ),
      ),
    );
  }

  Widget _bubble(_HermesMessage message) {
    final isUser = message.isUser;
    final time =
        '${message.time.hour.toString().padLeft(2, '0')}:'
        '${message.time.minute.toString().padLeft(2, '0')}';
    return Align(
      alignment: isUser ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
        constraints: BoxConstraints(
          maxWidth: MediaQuery.sizeOf(context).width * 0.86,
        ),
        decoration: BoxDecoration(
          color: isUser
              ? Palette.neoYellow
              : (context.isDark ? Palette.surfaceDark : Palette.neoPink),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: context.border.withValues(alpha: 0.5)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (message.activity.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  children: [
                    for (final item in message.activity.take(6))
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 7,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.06),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          item,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontFamily: 'monospace',
                            fontSize: 9.5,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            if (message.loading && message.text.isEmpty)
              const Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SizedBox(
                    width: 13,
                    height: 13,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                  SizedBox(width: 8),
                  Text('Hermes berpikir…', style: TextStyle(fontSize: 11.5)),
                ],
              )
            else
              SelectableText(
                message.text,
                style: const TextStyle(fontSize: 13, height: 1.45),
              ),
            const SizedBox(height: 4),
            Text(time, style: TextStyle(fontSize: 9, color: context.textSoft)),
          ],
        ),
      ),
    );
  }

  Widget _inputBar() {
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 6, 14, 12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Expanded(
              child: TextField(
                controller: _controller,
                focusNode: _focus,
                minLines: 1,
                maxLines: 5,
                textInputAction: TextInputAction.newline,
                decoration: InputDecoration(
                  hintText: L10n.t('hermes.hint'),
                  prefixIcon: const Icon(Icons.auto_awesome_rounded, size: 20),
                ),
              ),
            ),
            const SizedBox(width: 8),
            _busy
                ? IconButton.filled(
                    tooltip: L10n.t('ai.stop'),
                    onPressed: _stop,
                    icon: const Icon(Icons.stop_rounded),
                  )
                : IconButton.filled(
                    tooltip: L10n.t('ai.send'),
                    onPressed: _send,
                    icon: const Icon(Icons.arrow_upward_rounded),
                  ),
          ],
        ),
      ),
    );
  }
}
