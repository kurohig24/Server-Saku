import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:dartssh2/dartssh2.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:webview_flutter/webview_flutter.dart';

import '../core/l10n.dart';
import '../core/theme.dart';
import '../core/widgets.dart';
import '../state/app_state.dart';

const _snippets = [
  'htop',
  'top',
  'uptime',
  'df -h',
  'free -h',
  'ss -tulpn | grep LISTEN',
  'journalctl -p err -n 30 --no-pager',
];

class TerminalScreen extends StatefulWidget {
  const TerminalScreen({super.key});

  @override
  State<TerminalScreen> createState() => _TerminalScreenState();
}

class _TerminalScreenState extends State<TerminalScreen> {
  WebViewController? _controller;
  SSHSession? _shell;
  StreamSubscription<Uint8List>? _stdout;
  StreamSubscription<Uint8List>? _stderr;
  final _input = TextEditingController();
  bool _ready = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _prepare();
  }

  Future<void> _prepare() async {
    final controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setBackgroundColor(Palette.inkDeep)
      ..addJavaScriptChannel(
        'Flutter',
        onMessageReceived: (message) => _onBridge(message.message),
      )
      ..setNavigationDelegate(
        NavigationDelegate(
          onPageFinished: (_) => _startShell(),
          onWebResourceError: (error) {
            if (mounted) setState(() => _error = 'WebView: ${error.description}');
          },
        ),
      )
      ..loadFlutterAsset('assets/web/terminal.html');
    if (!mounted) return;
    setState(() => _controller = controller);
  }

  Future<void> _startShell() async {
    if (_shell != null) return;
    try {
      final shell = await context.read<AppState>().ssh.openShell(
            pty: const SSHPtyConfig(width: 80, height: 24),
          );
      _shell = shell;
      _stdout = shell.stdout.listen(_forward);
      _stderr = shell.stderr.listen(_forward);
      if (!mounted) return;
      setState(() => _ready = true);
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = 'Gagal membuka shell: $e');
    }
  }

  void _forward(Uint8List bytes) {
    final encoded = base64Encode(bytes);
    _controller?.runJavaScript('window.termWrite("$encoded")');
  }

  void _onBridge(String message) {
    if (message.startsWith('D:')) {
      final bytes = base64Decode(message.substring(2));
      _shell?.write(bytes);
    } else if (message.startsWith('R:')) {
      final match = RegExp(r'^R:(\d+)x(\d+)$').firstMatch(message);
      if (match != null) {
        final cols = int.tryParse(match.group(1)!) ?? 80;
        final rows = int.tryParse(match.group(2)!) ?? 24;
        _shell?.resizeTerminal(cols, rows);
      }
    }
  }

  void _sendText([String? preset]) {
    final command = (preset ?? _input.text).trim();
    if (command.isEmpty || _shell == null) return;
    _shell!.write(utf8.encode('$command\r'));
    _input.clear();
    setState(() {});
  }

  @override
  void dispose() {
    _stdout?.cancel();
    _stderr?.cancel();
    _shell?.close();
    _input.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(L10n.t('term.title')),
        actions: [
          IconButton(
            tooltip: L10n.t('term.ctrlC'),
            onPressed: () => _shell?.write(Uint8List.fromList([3])),
            icon: const Icon(Icons.front_hand_outlined),
          ),
          IconButton(
            tooltip: L10n.t('term.disconnect'),
            onPressed: () {
              _shell?.close();
              _shell = null;
              setState(() => _ready = false);
            },
            icon: const Icon(Icons.power_settings_new_rounded),
          ),
        ],
      ),
      body: Column(
        children: [
          SizedBox(
            height: 42,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              children: [
                for (final snippet in _snippets)
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ActionChip(
                      label: Text(snippet,
                          style: const TextStyle(
                              fontSize: 11, fontFamily: 'monospace')),
                      onPressed: () => _sendText(snippet),
                    ),
                  ),
              ],
            ),
          ),
          if (_error != null)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Text(_error!, style: const TextStyle(color: Palette.rose)),
            ),
          Expanded(
            child: Container(
              margin: const EdgeInsets.fromLTRB(6, 2, 6, 2),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: Palette.neoBorder, width: 2),
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: _controller == null
                    ? const Center(child: CircularProgressIndicator())
                    : WebViewWidget(controller: _controller!),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(6, 4, 6, 8),
            child: SoftCard(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              child: Row(
                children: [
                  Text(
                    _ready ? '●' : '○',
                    style: TextStyle(
                        color: _ready ? Palette.pine : Palette.rose,
                        fontSize: 18),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      controller: _input,
                      autocorrect: false,
                      enableSuggestions: false,
                      style: const TextStyle(
                          fontFamily: 'monospace', fontSize: 12.5),
                      decoration: InputDecoration(
                        border: InputBorder.none,
                        enabledBorder: InputBorder.none,
                        focusedBorder: InputBorder.none,
                        hintText: L10n.t('term.hint'),
                      ),
                      onSubmitted: (_) => _sendText(),
                    ),
                  ),
                  IconButton(
                    onPressed: _ready ? () => _sendText() : null,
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
