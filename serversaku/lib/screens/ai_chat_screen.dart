import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'package:provider/provider.dart';

import '../core/app_dock.dart';
import '../core/glass.dart';
import '../core/tab_scope.dart';
import '../core/format.dart';
import '../core/l10n.dart';
import '../core/pin_prompt.dart';
import '../core/theme.dart';
import '../core/widgets.dart';
import '../data/models.dart';
import '../services/ai_context_service.dart';
import '../services/ai_slash_commands.dart';
import '../services/ai_toolkit.dart';
import '../services/ai_usage_service.dart';
import '../services/opencode_api.dart';
import '../services/platform_service.dart';
import '../services/remote_file_service.dart';
import '../services/tts_service.dart';
import '../state/app_state.dart';
import '../core/confirm.dart';
import 'ai_prompt_library_sheet.dart';
import 'ai_rich_cards.dart';
import 'hermes_chat_screen.dart';
import 'cron_screen.dart';
import 'logs_screen.dart';

const _presetKeys = ['default', 'sysadmin', 'short', 'steps'];

List<InlineSpan> _inlineSpans(
  String text,
  TextStyle base, {
  required bool dark,
}) {
  final spans = <InlineSpan>[];
  final pattern = RegExp(r'(\*\*[^*]+\*\*|__[^_]+__|`[^`]+`|\*[^*\n]+\*)');
  var cursor = 0;
  for (final match in pattern.allMatches(text)) {
    if (match.start > cursor) {
      spans.add(
        TextSpan(text: text.substring(cursor, match.start), style: base),
      );
    }
    final token = match.group(0)!;
    if (token.startsWith('**') || token.startsWith('__')) {
      spans.add(
        TextSpan(
          text: token.substring(2, token.length - 2),
          style: base.copyWith(fontWeight: FontWeight.w800),
        ),
      );
    } else if (token.startsWith('`')) {
      spans.add(
        TextSpan(
          text: token.substring(1, token.length - 1),
          style: base.copyWith(
            fontFamily: 'monospace',
            backgroundColor: dark ? Palette.surfaceDarkAlt : Palette.creamDeep,
          ),
        ),
      );
    } else {
      spans.add(
        TextSpan(
          text: token.substring(1, token.length - 1),
          style: base.copyWith(fontStyle: FontStyle.italic),
        ),
      );
    }
    cursor = match.end;
  }
  if (cursor < text.length) {
    spans.add(TextSpan(text: text.substring(cursor), style: base));
  }
  return spans;
}

TextStyle _codeStyle(bool dark) => TextStyle(
  fontFamily: 'monospace',
  fontSize: 11.5,
  height: 1.5,
  color: dark ? Palette.cream : Palette.ink,
);

final _codePattern = RegExp(
  r'''(#[^\n]*|//[^\n]*|/\*[\s\S]*?\*/)|("(?:[^"\\]|\\.)*"|'(?:[^'\\]|\\.)*')|\b(if|else|elif|for|while|return|function|const|let|var|class|import|from|def|async|await|sudo|systemctl|apt|get|cd|ls|cat|grep|echo|export|mkdir|rm|docker|nginx|chmod|chown|curl|wget|tail|head|sed|awk|pgrep|pkill|nohup)\b''',
);

List<TextSpan> _codeSpans(String code, {required bool dark}) {
  final spans = <TextSpan>[];
  var cursor = 0;
  for (final match in _codePattern.allMatches(code)) {
    if (match.start > cursor) {
      spans.add(TextSpan(text: code.substring(cursor, match.start)));
    }
    final comment = match.group(1);
    final string = match.group(2);
    final keyword = match.group(3);
    if (comment != null) {
      spans.add(
        TextSpan(
          text: comment,
          style: TextStyle(
            color: dark ? const Color(0xFF9A8F84) : Palette.inkSoft,
            fontStyle: FontStyle.italic,
          ),
        ),
      );
    } else if (string != null) {
      spans.add(
        TextSpan(
          text: string,
          style: TextStyle(
            color: dark ? Palette.neoGreen : Palette.pine,
            fontWeight: FontWeight.w700,
          ),
        ),
      );
    } else if (keyword != null) {
      spans.add(
        TextSpan(
          text: keyword,
          style: TextStyle(
            color: dark ? Palette.neoYellow : Palette.tangerineDeep,
            fontWeight: FontWeight.w800,
          ),
        ),
      );
    }
    cursor = match.end;
  }
  if (cursor < code.length) {
    spans.add(TextSpan(text: code.substring(cursor)));
  }
  return spans;
}

class _CodeBlock extends StatelessWidget {
  const _CodeBlock(this.code, this.language, {required this.dark});

  final String code;
  final String language;
  final bool dark;

  @override
  Widget build(BuildContext context) {
    final label = language.isEmpty ? L10n.t('ai.code') : language;
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.symmetric(vertical: 6),
      decoration: BoxDecoration(
        color: dark
            ? Palette.surfaceDarkAlt
            : Palette.creamDeep.withValues(alpha: 0.55),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: dark ? const Color(0xFF574E46) : Palette.neoBorder,
          width: 1.5,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.fromLTRB(10, 5, 5, 5),
            decoration: BoxDecoration(
              border: Border(
                bottom: BorderSide(
                  color: dark ? const Color(0xFF574E46) : Palette.neoBorder,
                  width: 1.5,
                ),
              ),
            ),
            child: Row(
              children: [
                Icon(
                  Icons.code_rounded,
                  size: 14,
                  color: dark ? Palette.neoYellow : Palette.tangerineDeep,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    label,
                    style: TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w800,
                      color: dark ? const Color(0xFFB8ADA0) : Palette.inkSoft,
                    ),
                  ),
                ),
                InkWell(
                  borderRadius: BorderRadius.circular(8),
                  onTap: () {
                    Clipboard.setData(ClipboardData(text: code));
                    snack(context, L10n.t('common.copied'));
                  },
                  child: Padding(
                    padding: const EdgeInsets.all(4),
                    child: Icon(
                      Icons.copy_rounded,
                      size: 15,
                      color: dark ? const Color(0xFFB8ADA0) : Palette.inkSoft,
                    ),
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(10),
            child: SelectableText.rich(
              TextSpan(
                style: _codeStyle(dark),
                children: _codeSpans(code, dark: dark),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

Widget _markdownText(String text, TextStyle base, {required bool dark}) =>
    SelectableText.rich(
      TextSpan(
        style: base,
        children: _inlineSpans(text, base, dark: dark),
      ),
    );

bool _isTableStart(List<String> lines, int index) {
  if (index + 1 >= lines.length) return false;
  final header = lines[index].trim();
  final separator = lines[index + 1].trim();
  if (!header.contains('|')) return false;
  return RegExp(r'^\|?[\s:|-]+\|[\s:|-]*$').hasMatch(separator) &&
      separator.contains('-');
}

List<String> _tableCells(String line) {
  var value = line.trim();
  if (value.startsWith('|')) value = value.substring(1);
  if (value.endsWith('|')) value = value.substring(0, value.length - 1);
  return value.split('|').map((e) => e.trim()).toList();
}

Widget _markdownTable(List<List<String>> rows, {required bool dark}) {
  if (rows.isEmpty) return const SizedBox.shrink();
  final columns = rows.map((r) => r.length).reduce((a, b) => a > b ? a : b);
  return SingleChildScrollView(
    scrollDirection: Axis.horizontal,
    child: Container(
      margin: const EdgeInsets.symmetric(vertical: 6),
      decoration: BoxDecoration(
        border: Border.all(
          color: dark ? const Color(0xFF574E46) : Palette.neoBorder,
          width: 1.5,
        ),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Table(
        defaultColumnWidth: const IntrinsicColumnWidth(),
        border: TableBorder.all(
          color: dark ? const Color(0xFF574E46) : Palette.neoBorder,
          width: 1,
        ),
        children: [
          for (var r = 0; r < rows.length; r++)
            TableRow(
              decoration: r == 0
                  ? BoxDecoration(
                      color: dark
                          ? const Color(0xFF5A4A16)
                          : Palette.neoYellow.withValues(alpha: 0.55),
                    )
                  : null,
              children: [
                for (var c = 0; c < columns; c++)
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 6,
                    ),
                    child: Text(
                      c < rows[r].length ? rows[r][c] : '',
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: r == 0
                            ? FontWeight.w800
                            : FontWeight.normal,
                        color: dark ? Palette.cream : Palette.ink,
                      ),
                    ),
                  ),
              ],
            ),
        ],
      ),
    ),
  );
}

/// Perintah SSH yang diusulkan AI dalam mode Copilot.
class _CommandProposal {
  final String command;
  final String note;
  final String risk;

  const _CommandProposal({
    required this.command,
    this.note = '',
    this.risk = 'low',
  });
}

String _detectRisk(String command) => AiCommandGuard.detectRisk(command);

int _riskRank(String risk) => AiCommandGuard.riskRank(risk);

_CommandProposal? _parseCommandProposal(String raw, String language) {
  final lang = language.toLowerCase().trim();
  if (lang == 'serversaku-command' || lang == 'serversaku') {
    try {
      final decoded = jsonDecode(raw.trim());
      if (decoded is Map<String, dynamic>) {
        final cmd = (decoded['command'] as String? ?? '').trim();
        if (cmd.isNotEmpty) {
          final claimed = (decoded['risk'] as String? ?? 'low').toLowerCase();
          final detected = _detectRisk(cmd);
          return _CommandProposal(
            command: cmd,
            note: decoded['note'] as String? ?? '',
            risk: _riskRank(claimed) > _riskRank(detected) ? claimed : detected,
          );
        }
      }
    } catch (_) {
      final line = raw
          .split('\n')
          .firstWhere((l) => l.trim().isNotEmpty, orElse: () => '');
      if (line.trim().isNotEmpty) {
        return _CommandProposal(command: line.trim(), risk: _detectRisk(line));
      }
    }
    return null;
  }
  if (['bash', 'sh', 'shell', 'console', 'text'].contains(lang)) {
    final lines = raw
        .split('\n')
        .map((l) => l.trim())
        .where((l) => l.isNotEmpty && !l.startsWith('#'))
        .toList();
    if (lines.length == 1) {
      return _CommandProposal(
        command: lines.first,
        risk: _detectRisk(lines.first),
      );
    }
  }
  return null;
}

/// Kartu kaya dari blok berpagar khusus. Null berarti bukan blok terstruktur
/// dan pemanggil harus memakai blok kode biasa.
Widget? _structuredBlock(
  String language,
  String raw, {
  required bool dark,
  Future<void> Function(String command)? onRun,
  Future<AiStepOutcome> Function(AiPlanStep step)? onRunStep,
  void Function(AiStructuredAction action)? onAction,
}) {
  final lang = language.toLowerCase().trim();
  switch (lang) {
    case 'serversaku-plan':
    case 'plan':
      final plan = parseAiPlan(raw);
      if (plan == null || onRunStep == null) return null;
      return AiPlanCard(plan: plan, dark: dark, onRun: onRunStep);
    case 'serversaku-command':
    case 'command':
      final proposal = _parseCommandProposal(raw, 'serversaku-command');
      if (proposal == null || onRun == null) return null;
      return _CommandCard(
        proposal: proposal,
        dark: dark,
        onRun: () => onRun(proposal.command),
      );
    case 'serversaku-action':
    case 'action':
      final action = parseAiAction(raw);
      if (action == null) return null;
      return AiActionCard(
        action: action,
        dark: dark,
        onOpen: () {
          if (onAction != null) {
            onAction(action);
          } else if (onRun != null && action.target.isNotEmpty) {
            onRun(action.target);
          }
        },
      );
    case 'serversaku-table':
    case 'table':
      final table = parseAiTable(raw);
      if (table == null) return null;
      return AiTableCard(data: table, dark: dark);
    case 'serversaku-diff':
    case 'diff':
      final parsed = _parseDiff(raw);
      return AiDiffCard(path: parsed.$1, diff: parsed.$2, dark: dark);
    default:
      return null;
  }
}

(String, String) _parseDiff(String raw) {
  try {
    final decoded = jsonDecode(raw.trim());
    if (decoded is Map<String, dynamic>) {
      final diff = (decoded['diff'] as String? ?? '').trim();
      if (diff.isNotEmpty) {
        return ((decoded['path'] as String? ?? '').trim(), diff);
      }
    }
  } catch (_) {
    // Bukan JSON: anggap seluruh blok sebagai diff mentah.
  }
  return ('', raw.trim());
}

class _CommandCard extends StatelessWidget {
  const _CommandCard({
    required this.proposal,
    required this.dark,
    required this.onRun,
  });

  final _CommandProposal proposal;
  final bool dark;
  final VoidCallback onRun;

  @override
  Widget build(BuildContext context) {
    final risk = proposal.risk;
    final color = risk == 'high'
        ? Palette.rose
        : risk == 'medium'
        ? Palette.neoYellow
        : Palette.neoGreen;
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.symmetric(vertical: 6),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: dark ? Palette.surfaceDarkAlt : Palette.creamSoft,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color, width: 2),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.terminal_rounded, size: 15, color: color),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  L10n.t('ai.agentProposal'),
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w800,
                    color: dark ? Palette.cream : Palette.ink,
                  ),
                ),
              ),
              InkWell(
                borderRadius: BorderRadius.circular(8),
                onTap: () {
                  Clipboard.setData(ClipboardData(text: proposal.command));
                  snack(context, L10n.t('common.copied'));
                },
                child: Tooltip(
                  message: L10n.t('ai.commandCopy'),
                  child: Padding(
                    padding: const EdgeInsets.all(4),
                    child: Icon(
                      Icons.copy_rounded,
                      size: 15,
                      color: dark ? const Color(0xFFB8ADA0) : Palette.inkSoft,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 2),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.25),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  L10n.t(
                    'ai.commandRisk.${risk == 'medium'
                        ? 'medium'
                        : risk == 'high'
                        ? 'high'
                        : 'low'}',
                  ),
                  style: TextStyle(
                    fontSize: 9.5,
                    fontWeight: FontWeight.w800,
                    color: dark ? Palette.cream : Palette.ink,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          SelectableText(
            proposal.command,
            style: _codeStyle(dark).copyWith(fontSize: 11.5),
          ),
          if (proposal.note.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              proposal.note,
              style: TextStyle(
                fontSize: 10.5,
                color: dark ? const Color(0xFFB8ADA0) : Palette.inkSoft,
              ),
            ),
          ],
          const SizedBox(height: 8),
          Align(
            alignment: Alignment.centerRight,
            child: FilledButton.icon(
              onPressed: onRun,
              icon: const Icon(Icons.play_arrow_rounded, size: 16),
              label: Text(L10n.t('ai.commandRun')),
              style: FilledButton.styleFrom(
                backgroundColor: color,
                foregroundColor: Palette.ink,
                minimumSize: const Size(0, 34),
                padding: const EdgeInsets.symmetric(horizontal: 12),
                textStyle: const TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Perender Markdown ringan: heading, bullet, nomor, tabel, kutipan,
/// tebal/miring, `kode`, dan blok kode dengan label bahasa.
Widget _assistantMarkdown(
  String text, {
  required bool dark,
  bool copilot = false,
  Future<void> Function(String command)? onRun,
  Future<AiStepOutcome> Function(AiPlanStep step)? onRunStep,
  void Function(AiStructuredAction action)? onAction,
}) {
  final base = TextStyle(
    color: dark ? Palette.cream : Palette.ink,
    fontSize: 13,
    height: 1.45,
  );
  final nodes = <Widget>[];
  final lines = text.split('\n');
  final paragraph = <String>[];
  var inCode = false;
  var language = '';
  final code = <String>[];

  void flushParagraph() {
    if (paragraph.isEmpty) return;
    nodes.add(_markdownText(paragraph.join(' '), base, dark: dark));
    paragraph.clear();
  }

  var index = 0;
  while (index < lines.length) {
    final line = lines[index];
    final trimmed = line.trim();

    if (trimmed.startsWith('```')) {
      flushParagraph();
      if (!inCode) {
        inCode = true;
        language = trimmed.substring(3).trim();
        code.clear();
      } else {
        final structured = _structuredBlock(
          language,
          code.join('\n'),
          dark: dark,
          onRun: onRun,
          onRunStep: onRunStep,
          onAction: onAction,
        );
        final proposal = structured == null && copilot
            ? _parseCommandProposal(code.join('\n'), language)
            : null;
        if (structured != null) {
          nodes.add(structured);
        } else if (proposal != null && onRun != null) {
          nodes.add(
            _CommandCard(
              proposal: proposal,
              dark: dark,
              onRun: () => onRun(proposal.command),
            ),
          );
        } else {
          nodes.add(_CodeBlock(code.join('\n'), language, dark: dark));
        }
        inCode = false;
      }
      index++;
      continue;
    }
    if (inCode) {
      code.add(line);
      index++;
      continue;
    }
    if (trimmed.isEmpty) {
      flushParagraph();
      nodes.add(const SizedBox(height: 6));
      index++;
      continue;
    }
    if (_isTableStart(lines, index)) {
      flushParagraph();
      final rows = <List<String>>[_tableCells(lines[index])];
      index += 2;
      while (index < lines.length && lines[index].contains('|')) {
        rows.add(_tableCells(lines[index]));
        index++;
      }
      nodes.add(_markdownTable(rows, dark: dark));
      continue;
    }
    if (RegExp(r'^(---|\*\*\*|___)$').hasMatch(trimmed)) {
      flushParagraph();
      nodes.add(
        Divider(
          height: 14,
          color: dark ? const Color(0xFF574E46) : Palette.creamDeep,
        ),
      );
      index++;
      continue;
    }
    if (trimmed.startsWith('#')) {
      flushParagraph();
      final level = RegExp(r'^#+').firstMatch(trimmed)?.group(0)?.length ?? 1;
      final content = trimmed.replaceFirst(RegExp(r'^#+\s*'), '');
      nodes.add(
        Padding(
          padding: const EdgeInsets.only(top: 6, bottom: 2),
          child: _markdownText(
            content,
            base.copyWith(
              fontWeight: FontWeight.w800,
              fontSize: level <= 2 ? 16 : 14.5,
            ),
            dark: dark,
          ),
        ),
      );
      index++;
      continue;
    }
    if (trimmed.startsWith('> ')) {
      flushParagraph();
      nodes.add(
        Container(
          margin: const EdgeInsets.symmetric(vertical: 4),
          padding: const EdgeInsets.fromLTRB(10, 4, 6, 4),
          decoration: const BoxDecoration(
            border: Border(
              left: BorderSide(color: Palette.tangerine, width: 3),
            ),
          ),
          child: _markdownText(
            trimmed.substring(2),
            base.copyWith(
              fontStyle: FontStyle.italic,
              color: dark ? const Color(0xFFB8ADA0) : Palette.inkSoft,
            ),
            dark: dark,
          ),
        ),
      );
      index++;
      continue;
    }
    final bullet = trimmed.startsWith('- ') || trimmed.startsWith('* ');
    final numbered = RegExp(r'^\d+[.)]\s+').hasMatch(trimmed);
    if (bullet || numbered) {
      flushParagraph();
      final content = bullet
          ? trimmed.substring(2)
          : trimmed.replaceFirst(RegExp(r'^\d+[.)]\s+'), '');
      final marker = bullet
          ? '•  '
          : '${RegExp(r'^\d+').firstMatch(trimmed)?.group(0)}.  ';
      nodes.add(
        Padding(
          padding: const EdgeInsets.only(left: 8, top: 1, bottom: 1),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                marker,
                style: TextStyle(
                  color: dark ? Palette.neoYellow : Palette.tangerineDeep,
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                ),
              ),
              Expanded(child: _markdownText(content, base, dark: dark)),
            ],
          ),
        ),
      );
      index++;
      continue;
    }
    paragraph.add(trimmed);
    index++;
  }
  if (inCode) {
    final structured = _structuredBlock(
      language,
      code.join('\n'),
      dark: dark,
      onRun: onRun,
      onRunStep: onRunStep,
      onAction: onAction,
    );
    final proposal = structured == null && copilot
        ? _parseCommandProposal(code.join('\n'), language)
        : null;
    if (structured != null) {
      nodes.add(structured);
    } else if (proposal != null && onRun != null) {
      nodes.add(
        _CommandCard(
          proposal: proposal,
          dark: dark,
          onRun: () => onRun(proposal.command),
        ),
      );
    } else {
      nodes.add(_CodeBlock(code.join('\n'), language, dark: dark));
    }
  }
  flushParagraph();
  return Column(crossAxisAlignment: CrossAxisAlignment.start, children: nodes);
}

enum _MsgAction { copy, speak, regenerate, edit, delete, log }

enum _OutputKind { image, video, pdf, text, doc }

_OutputKind _kindFor(String name) {
  final lower = name.toLowerCase();
  if (['.png', '.jpg', '.jpeg', '.gif', '.webp', '.bmp'].any(lower.endsWith)) {
    return _OutputKind.image;
  }
  if (['.mp4', '.webm', '.mov', '.mkv', '.avi'].any(lower.endsWith)) {
    return _OutputKind.video;
  }
  if (lower.endsWith('.pdf')) return _OutputKind.pdf;
  if ([
    '.txt',
    '.md',
    '.json',
    '.log',
    '.sh',
    '.py',
    '.js',
    '.ts',
    '.dart',
    '.php',
    '.html',
    '.css',
    '.sql',
    '.yaml',
    '.yml',
    '.csv',
    '.xml',
  ].any(lower.endsWith)) {
    return _OutputKind.text;
  }
  return _OutputKind.doc;
}

String _formatBytes(int? size) {
  if (size == null || size <= 0) return '—';
  if (size < 1024) return '$size B';
  if (size < 1024 * 1024) return '${(size / 1024).toStringAsFixed(1)} KB';
  return '${(size / (1024 * 1024)).toStringAsFixed(1)} MB';
}

String _kindLabel(_OutputKind kind) => L10n.t('ai.outputKind.${kind.name}');

IconData _kindIcon(_OutputKind kind) {
  switch (kind) {
    case _OutputKind.image:
      return Icons.image_rounded;
    case _OutputKind.video:
      return Icons.video_file_rounded;
    case _OutputKind.pdf:
      return Icons.picture_as_pdf_rounded;
    case _OutputKind.text:
      return Icons.description_rounded;
    case _OutputKind.doc:
      return Icons.file_present_rounded;
  }
}

/// Label, ikon, dan warna untuk setiap fase kerja AI.
String _phaseLabel(AiPhase phase) {
  switch (phase) {
    case AiPhase.thinking:
      return L10n.t('ai.phase.thinking');
    case AiPhase.uploading:
      return L10n.t('ai.phase.uploading');
    case AiPhase.reading:
      return L10n.t('ai.phase.reading');
    case AiPhase.writing:
      return L10n.t('ai.phase.writing');
    case AiPhase.building:
      return L10n.t('ai.phase.building');
    case AiPhase.running:
      return L10n.t('ai.phase.running');
  }
}

IconData _phaseIcon(AiPhase phase) {
  switch (phase) {
    case AiPhase.thinking:
      return Icons.psychology_rounded;
    case AiPhase.uploading:
      return Icons.cloud_upload_rounded;
    case AiPhase.reading:
      return Icons.menu_book_rounded;
    case AiPhase.writing:
      return Icons.edit_note_rounded;
    case AiPhase.building:
      return Icons.construction_rounded;
    case AiPhase.running:
      return Icons.terminal_rounded;
  }
}

Color _phaseColor(AiPhase phase) {
  switch (phase) {
    case AiPhase.thinking:
      return Palette.lavender;
    case AiPhase.uploading:
      return Palette.sky;
    case AiPhase.reading:
      return Palette.neoBlue;
    case AiPhase.writing:
      return Palette.mint;
    case AiPhase.building:
      return Palette.tangerineDeep;
    case AiPhase.running:
      return Palette.rose;
  }
}

/// Indikator fase kerja asisten: titik berdenyut, label fase, dan durasi.
/// Timer berjalan sendiri supaya daftar chat tidak perlu di-rebuild tiap detik.
class _PhaseStatus extends StatefulWidget {
  const _PhaseStatus({
    required this.phase,
    required this.startedAt,
    this.onTap,
  });

  final AiPhase phase;
  final DateTime startedAt;
  final VoidCallback? onTap;

  @override
  State<_PhaseStatus> createState() => _PhaseStatusState();
}

class _PhaseStatusState extends State<_PhaseStatus>
    with SingleTickerProviderStateMixin {
  late final Timer _ticker;
  late final AnimationController _pulse;

  @override
  void initState() {
    super.initState();
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted && isCurrentTab(context)) setState(() {});
    });
    _pulse = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1100),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _ticker.cancel();
    _pulse.dispose();
    super.dispose();
  }

  String get _label => _phaseLabel(widget.phase);

  IconData get _icon => _phaseIcon(widget.phase);

  @override
  Widget build(BuildContext context) {
    final dark = context.isDark;
    final seconds = DateTime.now().difference(widget.startedAt).inSeconds;
    final accent = dark ? Palette.tangerine : Palette.tangerineDeep;
    final bg = dark ? const Color(0xFF3A322B) : const Color(0xFFF4E7D2);
    final line = dark ? const Color(0xFF5B4C3D) : const Color(0xFFE2CFB2);
    final content = Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          AnimatedBuilder(
            animation: _pulse,
            builder: (context, child) {
              final size = 7 + _pulse.value * 3;
              return Container(
                width: size,
                height: size,
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: 0.6 + _pulse.value * 0.4),
                  shape: BoxShape.circle,
                ),
              );
            },
          ),
          const SizedBox(width: 8),
          Icon(_icon, size: 13, color: accent),
          const SizedBox(width: 5),
          Text(
            _label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w800,
              color: dark ? Palette.cream : Palette.ink,
            ),
          ),
          const SizedBox(width: 6),
          Text(
            '$seconds s',
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: dark ? const Color(0xFFB8ADA0) : Palette.inkSoft,
            ),
          ),
          if (widget.onTap != null) ...[
            const SizedBox(width: 6),
            Icon(
              Icons.article_outlined,
              size: 13,
              color: dark ? const Color(0xFFB8ADA0) : Palette.inkSoft,
            ),
          ],
        ],
      ),
    );
    if (widget.onTap == null) {
      return Container(
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: line),
        ),
        child: content,
      );
    }
    return Material(
      color: bg,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(999),
        side: BorderSide(color: line),
      ),
      child: InkWell(
        onTap: widget.onTap,
        borderRadius: BorderRadius.circular(999),
        child: content,
      ),
    );
  }
}

/// Sheet log proses AI: daftar fase + detail aktivitas yang sedang/sedang berlangsung.
class _PhaseLogSheet extends StatefulWidget {
  const _PhaseLogSheet({required this.message, required this.modelLabel});

  final _Message message;
  final String modelLabel;

  @override
  State<_PhaseLogSheet> createState() => _PhaseLogSheetState();
}

class _PhaseLogSheetState extends State<_PhaseLogSheet> {
  final Set<int> _expandedRows = <int>{};

  bool _isExpanded(int index) => _expandedRows.contains(index);

  void _toggleRow(int index) {
    setState(() {
      if (_expandedRows.contains(index)) {
        _expandedRows.remove(index);
      } else {
        _expandedRows.add(index);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final events = widget.message.log.value;
    final live = widget.message.loading;
    final phaseColor = _phaseColor(widget.message.phase);
    final phaseLabel = _phaseLabel(widget.message.phase);
    final phaseIcon = _phaseIcon(widget.message.phase);
    final elapsed = DateTime.now().difference(widget.message.time).inSeconds;
    final box = Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(18, 8, 18, 18),
      decoration: BoxDecoration(
        color: context.surfaceAlt,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: context.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              CircleAvatar(
                radius: 13,
                backgroundColor: phaseColor,
                child: Icon(phaseIcon, size: 13, color: Colors.white),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      L10n.t('ai.phaseLog'),
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: context.text,
                      ),
                    ),
                    Text(
                      '${L10n.t('ai.model')} • $phaseLabel — ${live ? L10n.t('ai.phaseLogLive', {'seconds': elapsed.toString()}) : L10n.t('ai.phaseLogDone')}',
                      style: context.theme.textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
              if (live)
                SizedBox(
                  width: 13,
                  height: 13,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: phaseColor,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 10),
          if (events.isEmpty)
            Expanded(
              child: Center(
                child: Text(
                  L10n.t('ai.phaseLogEmpty'),
                  style: context.theme.textTheme.bodySmall,
                ),
              ),
            )
          else
            Expanded(
              child: ListView.separated(
                padding: EdgeInsets.zero,
                itemCount: events.length,
                itemBuilder: (context, index) {
                  final event = events[events.length - 1 - index];
                  final color = _phaseColor(event.phase);
                  final detail = event.detail;
                  final expanded = _isExpanded(index);
                  return Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: context.isDark
                          ? const Color(0xFF3A322B)
                          : const Color(0xFFF4E7D2),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            GestureDetector(
                              behavior: HitTestBehavior.opaque,
                              onTap: () => _toggleRow(index),
                              child: Icon(
                                _phaseIcon(event.phase),
                                size: 12,
                                color: color,
                              ),
                            ),
                            const SizedBox(width: 6),
                            Text(
                              _phaseLabel(event.phase),
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w800,
                                color: context.text,
                              ),
                            ),
                            if (event.tool != null) ...[
                              const SizedBox(width: 6),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 5,
                                  vertical: 1,
                                ),
                                decoration: BoxDecoration(
                                  color: color.withValues(alpha: 0.18),
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: Text(
                                  event.tool!,
                                  style: TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w700,
                                    color: color,
                                  ),
                                ),
                              ),
                            ],
                            const Spacer(),
                            Text(
                              '${event.time.difference(widget.message.time).inSeconds}s',
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w700,
                                color: context.textSoft,
                              ),
                            ),
                          ],
                        ),
                        if (detail != null && detail.trim().isNotEmpty) ...[
                          const SizedBox(height: 4),
                          SelectableText(
                            detail,
                            maxLines: expanded ? null : 8,
                            style: TextStyle(
                              fontFamily: 'monospace',
                              fontSize: 10.5,
                              height: 1.35,
                              color: context.textSoft,
                            ),
                          ),
                        ],
                      ],
                    ),
                  );
                },
                separatorBuilder: (context, index) => const SizedBox(height: 8),
              ),
            ),
          const SizedBox(height: 8),
          Text(
            L10n.t('ai.phaseLogHint'),
            style: context.theme.textTheme.bodySmall,
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
    return ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.78,
      ),
      child: box,
    );
  }
}

class _Message {
  final bool isUser;
  final DateTime time;
  String text;
  bool loading;
  AiPhase phase;
  final String? model;
  Duration? elapsed;
  int tokens = 0;

  /// Riwayat fase & detail aktivitas untuk panel log proses.
  final ValueNotifier<List<AiPhaseEvent>> log = ValueNotifier(const []);

  /// File hasil yang dihasilkan bersamaan dengan pesan ini.
  List<_OutputFile> outputs = const [];

  _Message(
    this.isUser, {
    this.text = '',
    this.loading = false,
    this.phase = AiPhase.thinking,
    this.model,
    DateTime? time,
  }) : time = time ?? DateTime.now();

  void addPhaseEvent(AiPhaseEvent event) {
    phase = event.phase;
    final list = [...log.value];
    if (list.isEmpty) {
      list.add(event);
    } else {
      final last = list.last;
      final samePhase = last.phase == event.phase && last.tool == event.tool;
      final compact =
          event.phase == AiPhase.writing ||
          event.phase == AiPhase.thinking ||
          event.phase == AiPhase.uploading;
      if (compact && samePhase) {
        // Tulis ulang entri terakhir agar log tidak penuh potongan kecil.
        list[list.length - 1] = event;
      } else if (!(samePhase && last.detail == event.detail)) {
        list.add(event);
      }
    }
    if (list.length > 120) list.removeRange(0, list.length - 120);
    log.value = list;
  }
}

class _OutputFile {
  final String name;
  final String localPath;
  final String remotePath;
  final int? size;
  final _OutputKind kind;
  final String? thumbPath;
  final String? publicLocation;

  const _OutputFile({
    required this.name,
    required this.localPath,
    required this.remotePath,
    this.size,
    _OutputKind? kind,
    this.thumbPath,
    this.publicLocation,
  }) : kind = kind ?? _OutputKind.doc;

  bool get isSaved => publicLocation != null && publicLocation!.isNotEmpty;

  String get publicPath => '${L10n.t('ai.outputFolder')}/$name';

  _OutputFile copyWith({String? thumbPath, String? publicLocation}) =>
      _OutputFile(
        name: name,
        localPath: localPath,
        remotePath: remotePath,
        size: size,
        kind: kind,
        thumbPath: thumbPath ?? this.thumbPath,
        publicLocation: publicLocation ?? this.publicLocation,
      );
}

/// Kartu pratinjau file hasil AI. Dipakai di bubble chat dan di sheet daftar
/// output. [compact] menampilkan pratinjau ringkas di dalam bubble.
class _OutputCard extends StatelessWidget {
  const _OutputCard({
    required this.file,
    required this.onOpen,
    required this.onSave,
    this.compact = false,
  });

  final _OutputFile file;
  final VoidCallback onOpen;
  final VoidCallback onSave;
  final bool compact;

  Widget _thumb(BuildContext context) {
    final previewPath = file.thumbPath ?? file.localPath;
    final canPreviewImage =
        file.kind == _OutputKind.image ||
        ((file.kind == _OutputKind.video || file.kind == _OutputKind.pdf) &&
            file.thumbPath != null);
    if (canPreviewImage && File(previewPath).existsSync()) {
      return Stack(
        fit: StackFit.expand,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: Image.file(
              File(previewPath),
              fit: BoxFit.cover,
              errorBuilder: (_, __, ___) => Icon(_kindIcon(file.kind)),
            ),
          ),
          if (file.kind == _OutputKind.video)
            const Center(
              child: Icon(
                Icons.play_circle_fill_rounded,
                color: Colors.white,
                size: 30,
              ),
            ),
        ],
      );
    }
    return Icon(_kindIcon(file.kind), size: 26, color: Palette.tangerineDeep);
  }

  Widget _body() {
    switch (file.kind) {
      case _OutputKind.image:
        return ClipRRect(
          borderRadius: BorderRadius.circular(10),
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: compact ? 170 : 360,
              maxWidth: double.infinity,
            ),
            child: Image.file(
              File(file.localPath),
              fit: BoxFit.cover,
              errorBuilder: (_, __, ___) => Text(L10n.t('ai.outputNoPreview')),
            ),
          ),
        );
      case _OutputKind.video:
      case _OutputKind.pdf:
        if (file.thumbPath != null && File(file.thumbPath!).existsSync()) {
          return Stack(
            alignment: Alignment.center,
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxHeight: 320),
                  child: Image.file(
                    File(file.thumbPath!),
                    width: double.infinity,
                    fit: BoxFit.cover,
                  ),
                ),
              ),
              Container(
                decoration: const BoxDecoration(
                  color: Palette.ink,
                  shape: BoxShape.circle,
                ),
                padding: const EdgeInsets.all(8),
                child: const Icon(
                  Icons.play_arrow_rounded,
                  color: Colors.white,
                  size: 28,
                ),
              ),
            ],
          );
        }
        return Padding(
          padding: const EdgeInsets.all(10),
          child: Text(L10n.t('ai.outputNoPreview')),
        );
      case _OutputKind.text:
        return FutureBuilder<String>(
          future: File(file.localPath).readAsString(),
          builder: (context, snapshot) {
            if (!snapshot.hasData) {
              return const Padding(
                padding: EdgeInsets.all(8),
                child: SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
              );
            }
            final text = snapshot.data!.trim();
            final shown = text.length > 1200
                ? '${text.substring(0, 1200)}…'
                : text;
            return Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: Palette.creamDeep.withValues(alpha: 0.5),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: Palette.neoBorder, width: 1.5),
              ),
              child: SelectableText(
                shown.isEmpty ? '—' : shown,
                maxLines: compact ? 5 : 14,
                style: const TextStyle(
                  fontFamily: 'monospace',
                  fontSize: 11.5,
                  height: 1.45,
                ),
              ),
            );
          },
        );
      case _OutputKind.doc:
        return Padding(
          padding: const EdgeInsets.all(10),
          child: Row(
            children: [
              Icon(
                _kindIcon(file.kind),
                size: 30,
                color: Palette.tangerineDeep,
              ),
              const SizedBox(width: 10),
              Expanded(child: Text(L10n.t('ai.outputNoPreview'))),
            ],
          ),
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(top: 8),
      decoration: BoxDecoration(
        color: context.isDark ? Palette.surfaceDarkAlt : Palette.creamSoft,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Palette.neoBorder, width: 1.5),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(8, 8, 8, 4),
            child: Row(
              children: [
                SizedBox(width: 38, height: 38, child: _thumb(context)),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        file.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 12,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${_kindLabel(file.kind)} • ${_formatBytes(file.size)}'
                        ' • ${file.publicPath}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 10,
                          color: Palette.inkSoft,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          GestureDetector(
            onTap: onOpen,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: _body(),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(6, 4, 6, 6),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                TextButton.icon(
                  onPressed: onOpen,
                  icon: const Icon(Icons.open_in_new_rounded, size: 15),
                  label: Text(L10n.t('ai.outputOpen')),
                  style: TextButton.styleFrom(
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    minimumSize: const Size(0, 32),
                    foregroundColor: Palette.tangerineDeep,
                    textStyle: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                TextButton.icon(
                  onPressed: onSave,
                  icon: Icon(
                    file.isSaved
                        ? Icons.download_done_rounded
                        : Icons.download_rounded,
                    size: 15,
                  ),
                  label: Text(
                    file.isSaved
                        ? L10n.t('ai.outputSaved')
                        : L10n.t('ai.outputDownload'),
                  ),
                  style: TextButton.styleFrom(
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    minimumSize: const Size(0, 32),
                    foregroundColor: Palette.pine,
                    textStyle: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class AiChatScreen extends StatefulWidget {
  const AiChatScreen({
    super.key,
    this.initialContext = '',
    this.initialPrompt = '',
  });

  /// Ringkasan percakapan dari agen sebelumnya (handoff OpenCode ↔ Hermes).
  final String initialContext;

  /// Teks yang langsung terisi di kolom kirim. Tidak dikirim otomatis.
  final String initialPrompt;

  @override
  State<AiChatScreen> createState() => _AiChatScreenState();
}

class _AiChatScreenState extends State<AiChatScreen> {
  final _messages = <_Message>[];
  final _controller = TextEditingController();
  final _focus = FocusNode();
  final _scroll = ScrollController();
  final _tts = TtsService();
  late final OpenCodeApi _api;
  late final RemoteFileService _files;
  late final String _serverKey;
  List<AiModel> _models = [];
  AiModel? _selected;
  String? _attachedName;
  Uint8List? _attachedBytes;
  String? _initError;
  bool _initializing = true;
  bool _healthBusy = false;
  bool _busy = false;
  String _preset = 'default';
  String _effort = 'medium';
  bool _copilot = false;
  String _note = '';
  String? _remoteSessionId;
  String? _localSessionId;
  List<ChatSession> _sessions = [];
  final List<_OutputFile> _outputs = [];
  final Set<String> _downloaded = {};
  bool _contextEnabled = true;
  List<String> _guardrails = const [];
  String _compaction = '';
  String _handoff = '';

  bool get _canRunStructured => _copilot;

  @override
  void initState() {
    super.initState();
    final state = context.read<AppState>();
    _api = OpenCodeApi(state.ssh, reconnect: state.reconnect);
    _files = _api.files;
    _serverKey =
        state.serverKey ??
        '${state.profile?.host ?? 'unknown'}:${state.profile?.port ?? 22}';
    _handoff = widget.initialContext.trim();
    if (widget.initialPrompt.trim().isNotEmpty) {
      _controller.text = widget.initialPrompt.trim();
    }
    _loadSessions();
    _loadServerNote();
    _loadAiPrefs();
    _messages.add(_Message(false, text: L10n.t('ai.connecting')));
    // Pastikan folder output ada di file manager sebelum file pertama tiba.
    PlatformService.ensureOutputFolder();
    _init();
  }

  Future<void> _loadAiPrefs() async {
    final store = context.read<AppState>().store;
    final contextEnabled = await store.loadAiContextEnabled();
    final guardrails = await store.loadGuardrailPatterns();
    if (!mounted) return;
    setState(() {
      _contextEnabled = contextEnabled;
      _guardrails = guardrails;
    });
  }

  Future<void> _loadSessions() async {
    final sessions = await context.read<AppState>().store.loadChatSessions(
      _serverKey,
    );
    if (!mounted) return;
    setState(() => _sessions = sessions);
  }

  Future<void> _loadServerNote() async {
    final note = await context.read<AppState>().store.loadServerNote(
      _serverKey,
    );
    if (!mounted) return;
    setState(() => _note = note);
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
      preset: _preset,
      effort: _effort,
      copilot: _copilot,
      summary: _compaction,
      messages: _messages
          .where((m) => !m.loading && m.text.trim().isNotEmpty)
          .map(
            (m) => ChatMessage(
              isUser: m.isUser,
              text: m.text,
              time: m.time,
              model: m.model,
            ),
          )
          .toList(),
    );
    final updated = [session, ..._sessions.where((s) => s.id != id)];
    setState(() => _sessions = updated);
    await context.read<AppState>().store.saveChatSessions(_serverKey, updated);
  }

  Future<void> _init({bool restartMessages = false}) async {
    if (restartMessages) {
      setState(() {
        _initializing = true;
        _initError = null;
        _messages
          ..clear()
          ..add(_Message(false, text: L10n.t('ai.connecting')));
      });
    }
    final preferredKey =
        context.read<AppState>().profile?.defaultModel.trim() ?? '';
    try {
      await _api.prepare();
      final models = await _api.models();
      AiModel? preferred;
      for (final m in models) {
        if (preferredKey.isNotEmpty && m.key == preferredKey) {
          preferred = m;
        }
      }
      if (preferred == null) {
        for (final m in models) {
          if (m.key == 'google/gemini-3.5-flash-lite') preferred = m;
        }
      }
      if (!mounted) return;
      setState(() {
        _models = models;
        _selected = preferred ?? (models.isNotEmpty ? models.first : null);
        _initializing = false;
        _initError = null;
        _messages
          ..clear()
          ..add(
            _Message(
              false,
              text: models.isEmpty
                  ? L10n.t('ai.noModels')
                  : L10n.t('ai.welcome', {'model': _selected!.label}),
            ),
          );
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _initError = errText(e);
        _initializing = false;
        _models = [];
        _selected = null;
        _messages
          ..clear()
          ..add(
            _Message(
              false,
              text: L10n.t('ai.connectFailed', {'error': errText(e)}),
            ),
          );
      });
    }
  }

  Future<void> _retryInit() async {
    await _init(restartMessages: true);
  }

  Future<void> _restartOpenCode() async {
    if (_healthBusy) return;
    setState(() => _healthBusy = true);
    try {
      await _api.restartServer();
      await _init(restartMessages: true);
      if (!mounted) return;
      snack(context, L10n.t('ai.restartDone'));
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _initError = errText(e);
        _initializing = false;
        _healthBusy = false;
      });
      snack(context, L10n.t('ai.restartFailed', {'error': errText(e)}));
    } finally {
      if (mounted) setState(() => _healthBusy = false);
    }
  }

  void _newChat() {
    HapticFeedback.selectionClick();
    setState(() {
      _messages
        ..clear()
        ..add(
          _Message(
            false,
            text: _selected == null
                ? L10n.t('ai.noModels')
                : L10n.t('ai.welcome', {'model': _selected!.label}),
          ),
        );
      _remoteSessionId = null;
      _localSessionId = null;
      _attachedName = null;
      _attachedBytes = null;
      _compaction = '';
      _handoff = '';
    });
  }

  Future<void> _openSession(ChatSession session) async {
    AiModel? model;
    for (final m in _models) {
      if (m.key == session.modelKey) model = m;
    }
    setState(() {
      _selected = model ?? _selected;
      _preset = session.preset;
      _effort = session.effort;
      _copilot = session.copilot;
      _remoteSessionId = session.remoteId;
      _localSessionId = session.id;
      _compaction = session.summary;
      _messages
        ..clear()
        ..addAll(
          session.messages.map(
            (m) =>
                _Message(m.isUser, text: m.text, model: m.model, time: m.time),
          ),
        );
    });
    _scrollToBottom();
  }

  Future<void> _showHistory() async {
    await _loadSessions();
    if (!mounted) return;
    var query = '';
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: context.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) {
          final filtered = _sessions.where((s) {
            if (query.isEmpty) return true;
            final needle = query.toLowerCase();
            return s.title.toLowerCase().contains(needle) ||
                s.messages.any((m) => m.text.toLowerCase().contains(needle));
          }).toList();
          return Padding(
            padding: EdgeInsets.fromLTRB(
              16,
              16,
              16,
              24 + MediaQuery.viewInsetsOf(ctx).bottom,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        L10n.t('ai.history'),
                        style: ctx.theme.textTheme.titleLarge,
                      ),
                    ),
                    IconButton(
                      tooltip: L10n.t('ai.export'),
                      onPressed: _exportChat,
                      icon: const Icon(Icons.ios_share_rounded),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                TextField(
                  onChanged: (value) =>
                      setSheetState(() => query = value.trim()),
                  decoration: InputDecoration(
                    hintText: L10n.t('ai.searchHistory'),
                    prefixIcon: const Icon(Icons.search_rounded),
                    isDense: true,
                  ),
                ),
                const SizedBox(height: 10),
                if (_sessions.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 24),
                    child: Center(child: Text(L10n.t('ai.emptyHistory'))),
                  )
                else if (filtered.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 24),
                    child: Center(child: Text(L10n.t('ai.noResults'))),
                  )
                else
                  Flexible(
                    child: ListView.builder(
                      shrinkWrap: true,
                      itemCount: filtered.length,
                      itemBuilder: (ctx, index) {
                        final session = filtered[index];
                        return ListTile(
                          contentPadding: EdgeInsets.zero,
                          leading: const Icon(
                            Icons.chat_bubble_outline_rounded,
                            color: Palette.tangerineDeep,
                          ),
                          title: Text(
                            session.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          subtitle: Text(
                            '${session.messages.length} pesan • '
                            '${session.preset == 'default' ? L10n.t('ai.preset.default') : L10n.t('ai.preset.${session.preset}')} • '
                            '${L10n.t('ai.effort.${session.effort}').split(' • ').first}'
                            '${session.copilot ? ' • ${L10n.t('ai.copilot')}' : ''} • '
                            '${session.updated.day}/${session.updated.month} '
                            '${session.updated.hour.toString().padLeft(2, '0')}:'
                            '${session.updated.minute.toString().padLeft(2, '0')}',
                          ),
                          trailing: IconButton(
                            tooltip: L10n.t('ai.deleteSession'),
                            icon: const Icon(
                              Icons.delete_outline_rounded,
                              color: Palette.rose,
                            ),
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
          );
        },
      ),
    );
  }

  Future<void> _pickModel() async {
    if (_models.isEmpty) {
      snack(context, L10n.t('ai.noModels'));
      return;
    }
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
            leading: const Icon(
              Icons.smart_toy_rounded,
              color: Palette.tangerineDeep,
            ),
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

  Future<void> _pickPreset() async {
    final picked = await showModalBottomSheet<String>(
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
            Text(
              L10n.t('ai.presetTitle'),
              style: ctx.theme.textTheme.titleLarge,
            ),
            const SizedBox(height: 8),
            for (final key in _presetKeys)
              RadioListTile<String>(
                value: key,
                groupValue: _preset,
                contentPadding: EdgeInsets.zero,
                title: Text(L10n.t('ai.preset.$key')),
                subtitle: Text(L10n.t('ai.presetHint.$key')),
                onChanged: (value) => Navigator.pop(ctx, value),
              ),
          ],
        ),
      ),
    );
    if (picked != null && mounted) {
      setState(() => _preset = picked);
      await _saveSession();
    }
  }

  String get _presetPrompt =>
      _preset == 'default' ? '' : L10n.t('ai.presetPrompt.$_preset');

  String get _effortPrompt => L10n.t('ai.effortPrompt.$_effort');

  String get _copilotPrompt => _copilot
      ? '${L10n.t('ai.copilotPrompt')}\n${L10n.t('ai.copilotStructured')}'
      : '';

  Future<void> _pickEffort() async {
    final picked = await showModalBottomSheet<String>(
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
            Text(
              L10n.t('ai.effortTitle'),
              style: ctx.theme.textTheme.titleLarge,
            ),
            const SizedBox(height: 8),
            for (final key in ['low', 'medium', 'high'])
              RadioListTile<String>(
                value: key,
                groupValue: _effort,
                contentPadding: EdgeInsets.zero,
                title: Text(L10n.t('ai.effort.$key')),
                subtitle: Text(L10n.t('ai.effortHint.$key')),
                onChanged: (value) => Navigator.pop(ctx, value),
              ),
          ],
        ),
      ),
    );
    if (picked != null && mounted) {
      setState(() => _effort = picked);
      await _saveSession();
    }
  }

  Future<void> _toggleCopilot() async {
    setState(() => _copilot = !_copilot);
    if (_copilot) _toast(L10n.t('ai.copilotHint'));
    await _saveSession();
  }

  Future<void> _editNote() async {
    final controller = TextEditingController(text: _note);
    final saved = await confirmRisk(
      context,
      title: L10n.t('ai.noteTitle'),
      cancelLabel: L10n.t('common.cancel'),
      confirmLabel: L10n.t('common.save'),
      destructive: false,
      bodyWidget: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(L10n.t('ai.noteHint'), style: context.theme.textTheme.bodySmall),
          const SizedBox(height: 12),
          TextField(
            controller: controller,
            autofocus: true,
            maxLines: 5,
            maxLength: 1200,
            decoration: InputDecoration(
              hintText: 'Production VPS, jangan restart nginx…',
              fillColor: context.surfaceAlt,
            ),
          ),
        ],
      ),
    );
    if (saved != true || !mounted) return;
    final note = controller.text.trim();
    await context.read<AppState>().store.saveServerNote(_serverKey, note);
    setState(() => _note = note);
    _toast(L10n.t('ai.noteSaved'));
  }

  Future<void> _runCommand(String command) async {
    if (_busy) {
      _toast(L10n.t('common.busy'));
      return;
    }
    final blocked = AiCommandGuard.blockReason(
      command,
      extraPatterns: _guardrails,
    );
    if (blocked != null) {
      _toast(L10n.t('ai.commandBlockedPattern', {'pattern': blocked}));
      await context.read<AppState>().audit.log(
        'AI guardrail: blokir',
        command,
        server: _serverKey,
        risk: 'danger',
      );
      return;
    }
    final risk = _detectRisk(command);
    final confirmed = await confirmRisk(
      context,
      title: L10n.t('ai.commandConfirm'),
      body: risk == 'low'
          ? L10n.t('ai.commandConfirmSafe', {'command': command})
          : L10n.t('ai.commandConfirmBody', {'command': command}),
      confirmLabel: L10n.t('ai.commandRun'),
      destructive: false,
    );
    if (confirmed != true || !mounted) return;
    if (risk == 'high') {
      final pinOk = await confirmWithPin(
        context,
        title: L10n.t('ai.commandPinTitle'),
        body: L10n.t('ai.commandPinBody'),
      );
      if (!pinOk || !mounted) return;
    }
    context.read<AppState>().audit.log(
      'AI: jalankan perintah',
      command,
      server: _serverKey,
      risk: risk == 'low' ? 'warn' : 'danger',
    );
    setState(() {
      _busy = true;
      _messages.add(_Message(true, text: '\$ $command'));
    });
    _scrollToBottom();
    final result = _Message(false, loading: true, phase: AiPhase.running);
    result.addPhaseEvent(
      AiPhaseEvent(AiPhase.running, tool: 'bash', detail: command),
    );
    setState(() => _messages.add(result));
    try {
      final output = await _api.runCommand(command);
      String verification = '';
      final verify = AiCommandGuard.verificationCommand(command);
      if (verify != null && verify.trim() != command.trim()) {
        try {
          final verifyOutput = await _api.runCommand(verify);
          final passed = AiCommandGuard.verificationPassed(
            verify,
            verifyOutput,
          );
          verification =
              '\n\n'
              '${L10n.t(passed ? 'ai.verifyPassed' : 'ai.verifyFailed')}\n\n'
              '```text\n$verifyOutput\n```';
        } catch (e) {
          verification =
              '\n\n'
              '${L10n.t('ai.verifyFailed')}\n\n```text\n${errText(e)}\n```';
        }
      }
      if (!mounted) return;
      setState(() {
        result.loading = false;
        result.text =
            '${L10n.t('ai.commandDone')}\n\n```text\n$output\n```$verification';
      });
      _scrollToBottom();
      await _saveSession();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        result.loading = false;
        result.text = L10n.t('ai.commandFailed', {'error': errText(e)});
      });
      _scrollToBottom();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// Menjalankan satu langkah rencana AI dengan konfirmasi per langkah.
  Future<AiStepOutcome> _runPlanStep(AiPlanStep step) async {
    if (!mounted) {
      return const AiStepOutcome(ok: false, output: 'Widget tidak aktif');
    }
    final blocked = AiCommandGuard.blockReason(
      step.command,
      extraPatterns: _guardrails,
    );
    if (blocked != null) {
      return AiStepOutcome(
        ok: false,
        output: L10n.t('ai.commandBlockedPattern', {'pattern': blocked}),
      );
    }
    final risk = AiCommandGuard.detectRisk(step.command);
    final confirmed = await confirmRisk(
      context,
      title: L10n.t('ai.commandConfirm'),
      body: risk == 'low'
          ? L10n.t('ai.commandConfirmSafe', {'command': step.command})
          : L10n.t('ai.commandConfirmBody', {'command': step.command}),
      confirmLabel: L10n.t('ai.commandRun'),
      destructive: false,
    );
    if (confirmed != true || !mounted) {
      return AiStepOutcome(ok: false, output: L10n.t('common.cancel'));
    }
    if (risk == 'high') {
      final pinOk = await confirmWithPin(
        context,
        title: L10n.t('ai.commandPinTitle'),
        body: L10n.t('ai.commandPinBody'),
      );
      if (!pinOk || !mounted) {
        return AiStepOutcome(ok: false, output: L10n.t('common.cancel'));
      }
    }
    context.read<AppState>().audit.log(
      'AI plan: ${step.label}',
      step.command,
      server: _serverKey,
      risk: risk == 'low' ? 'warn' : 'danger',
    );
    try {
      final output = await _api.runCommand(step.command);
      final verify = AiCommandGuard.verificationCommand(step.command);
      if (verify != null && verify.trim() != step.command.trim()) {
        try {
          final verifyOutput = await _api.runCommand(verify);
          final passed = AiCommandGuard.verificationPassed(
            verify,
            verifyOutput,
          );
          return AiStepOutcome(
            ok: passed,
            output:
                '${output.trim()}\n\n'
                '${L10n.t(passed ? 'ai.verifyPassed' : 'ai.verifyFailed')}'
                '${verifyOutput.trim().isEmpty ? '' : '\n${verifyOutput.trim()}'}',
          );
        } catch (e) {
          return AiStepOutcome(
            ok: false,
            output:
                '${output.trim()}\n\n${L10n.t('ai.verifyFailed')}: ${errText(e)}',
          );
        }
      }
      return AiStepOutcome(ok: true, output: output.trim());
    } catch (e) {
      return AiStepOutcome(ok: false, output: errText(e));
    }
  }

  void _openAction(AiStructuredAction action) {
    final target = action.target.trim();
    switch (action.kind) {
      case 'playbook':
      case 'playbooks':
        Navigator.of(context).pushNamed('/ops/playbooks');
      case 'cron':
        Navigator.of(
          context,
        ).push(MaterialPageRoute(builder: (_) => const CronScreen()));
      case 'log':
      case 'logs':
        Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) =>
                LogsScreen(initialUnit: target.isEmpty ? null : target),
          ),
        );
      case 'disk':
        Navigator.of(context).pushNamed('/ops/disk');
      case 'services':
        Navigator.of(context).pushNamed('/services');
      case 'files':
        Navigator.of(context).pushNamed('/files');
      case 'web':
        Navigator.of(context).pushNamed('/web');
      case 'terminal':
        if (target.isNotEmpty) {
          _runCommand(target);
        } else {
          Navigator.of(context).pushNamed('/terminal');
        }
      default:
        snack(
          context,
          target.isEmpty ? action.label : '${action.label}: $target',
        );
    }
  }

  Future<void> _maybeCompact() async {
    if (_messages.length < 32) return;
    final history = _messages
        .where((m) => !m.loading && m.text.trim().isNotEmpty)
        .map((m) => (isUser: m.isUser, text: m.text))
        .toList();
    final summary = AiCompaction.summarize(history, keepRecent: 10);
    if (summary.isEmpty) return;
    final keep = _messages.sublist(_messages.length - 10);
    setState(() {
      _compaction = summary;
      _messages
        ..clear()
        ..addAll(keep);
      _remoteSessionId = null;
    });
    await _saveSession();
    if (mounted) snack(context, L10n.t('ai.compacted'));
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

  Future<void> _editGuardrails() async {
    final state = context.read<AppState>();
    final loaded = await state.store.loadGuardrailPatterns();
    if (!mounted) return;
    final controller = TextEditingController(text: loaded.join('\n'));
    final saved = await confirmRisk(
      context,
      title: L10n.t('ai.guardTitle'),
      cancelLabel: L10n.t('common.cancel'),
      confirmLabel: L10n.t('common.save'),
      destructive: false,
      bodyWidget: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            L10n.t('ai.guardHint'),
            style: context.theme.textTheme.bodySmall,
          ),
          const SizedBox(height: 10),
          TextField(
            controller: controller,
            autofocus: true,
            minLines: 4,
            maxLines: 8,
            style: const TextStyle(fontFamily: 'monospace', fontSize: 12),
            decoration: InputDecoration(
              hintText: 'rm -rf /var/www\nshutdown -h now',
            ),
          ),
        ],
      ),
    );
    if (saved != true || !mounted) return;
    final patterns = controller.text
        .split('\n')
        .map((line) => line.trim())
        .where((line) => line.isNotEmpty)
        .toList();
    await state.store.saveGuardrailPatterns(patterns);
    setState(() => _guardrails = patterns);
    await state.audit.log(
      'AI guardrail: ubah pola',
      patterns.isEmpty ? 'kosong' : patterns.join(', '),
      server: _serverKey,
      risk: 'warn',
    );
    if (mounted) snack(context, L10n.t('common.saved'));
  }

  Future<void> _toggleContext() async {
    final state = context.read<AppState>();
    final next = !_contextEnabled;
    await state.store.saveAiContextEnabled(next);
    if (!mounted) return;
    setState(() => _contextEnabled = next);
    _toast(L10n.t(next ? 'ai.contextOnHint' : 'ai.contextOffHint'));
  }

  Future<void> _askAllServers() async {
    final controller = TextEditingController();
    final question = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(L10n.t('ai.crossTitle')),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(L10n.t('ai.crossHint'), style: ctx.theme.textTheme.bodySmall),
            const SizedBox(height: 10),
            TextField(
              controller: controller,
              autofocus: true,
              minLines: 2,
              maxLines: 4,
              decoration: InputDecoration(hintText: L10n.t('ai.crossExample')),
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
            child: Text(L10n.t('ai.crossAsk')),
          ),
        ],
      ),
    );
    controller.dispose();
    if (question == null || question.isEmpty || !mounted) return;
    final state = context.read<AppState>();
    final snapshot = await AiCrossServerContext.build(state);
    if (!mounted) return;
    if (snapshot.isEmpty) {
      snack(context, L10n.t('ai.crossEmpty'));
      return;
    }
    await _sendPrompt('$snapshot\n\n$question');
  }

  Future<void> _handoffToHermes() async {
    final summary = AiCompaction.handoff(
      _messages
          .where((m) => !m.loading && m.text.trim().isNotEmpty)
          .map((m) => (isUser: m.isUser, text: m.text))
          .toList(),
    );
    if (!mounted) return;
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => HermesChatScreen(initialContext: summary),
      ),
    );
  }

  Future<void> _pickFile() async {
    final result = await FilePicker.pickFiles(withData: true);
    final picked = result?.files.single;
    if (picked == null || !mounted) return;
    if (picked.bytes == null) {
      snack(context, 'File tidak bisa dibaca. Coba file lain.');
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

  Future<void> _showPhaseLog(_Message message) async {
    final modelLabel = _selected?.label ?? 'OpenCode';
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      backgroundColor: context.surface,
      builder: (ctx) =>
          _PhaseLogSheet(message: message, modelLabel: modelLabel),
    );
  }

  int get _tokenEstimate =>
      _messages.fold<int>(0, (sum, m) => sum + (m.text.length / 4).ceil());

  String get _tokenLabel {
    final tokens = _tokenEstimate;
    if (tokens >= 1000) return '${(tokens / 1000).toStringAsFixed(1)}k';
    return '$tokens';
  }

  Future<void> _send() async {
    final prompt = _controller.text.trim();
    if (prompt.isEmpty) return;
    if (AiSlashCommands.looksLikeSlash(prompt)) {
      final invocation = AiSlashCommands.parse(prompt);
      if (invocation != null) {
        _controller.clear();
        _focus.unfocus();
        await _runSlash(invocation);
        return;
      }
    }
    _controller.clear();
    _focus.unfocus();
    await _sendPrompt(prompt);
  }

  IconData _slashIcon(String name) => switch (name) {
    AiSlashCommands.cekDisk => Icons.storage_rounded,
    AiSlashCommands.restartNginx => Icons.restart_alt_rounded,
    AiSlashCommands.lihatLog => Icons.article_rounded,
    AiSlashCommands.laporan => Icons.summarize_rounded,
    _ => Icons.help_outline_rounded,
  };

  String _slashHelpText() {
    final lines = <String>[L10n.t('ai.slash.helpTitle'), ''];
    for (final command in AiSlashCommands.all) {
      lines.add('- `${command.usage}` — ${L10n.t(command.descKey)}');
    }
    return lines.join('\n');
  }

  void _appendSlashPair(String userText, String replyText) {
    HapticFeedback.lightImpact();
    setState(() {
      _localSessionId ??= '${DateTime.now().millisecondsSinceEpoch}';
      _messages.add(_Message(true, text: userText));
      _messages.add(_Message(false, text: replyText));
    });
    _scrollToBottom();
    unawaited(_saveSession());
  }

  Future<void> _runSlash(AiSlashInvocation invocation) async {
    if (_busy) {
      _toast(L10n.t('common.busy'));
      return;
    }
    final def = AiSlashCommands.find(invocation.name);
    if (def == null) {
      _appendSlashPair(
        invocation.raw,
        '${L10n.t('ai.slash.unknown', {'name': invocation.name})}\n\n'
        '${_slashHelpText()}',
      );
      return;
    }
    switch (def.name) {
      case AiSlashCommands.bantuan:
        _appendSlashPair(invocation.raw, _slashHelpText());
      case AiSlashCommands.restartNginx:
        final command = 'systemctl restart nginx';
        final payload = jsonEncode({
          'command': command,
          'risk': AiCommandGuard.detectRisk(command),
          'note': L10n.t('ai.slash.restartNote'),
        });
        _appendSlashPair(
          invocation.raw,
          '${L10n.t('ai.slash.restartProposal')}\n\n'
          '```serversaku-command\n$payload\n```',
        );
      case AiSlashCommands.cekDisk:
        await _runSlashReadOnly(
          invocation,
          AiSlashCommands.diskCommand,
          title: L10n.t('ai.slash.diskTitle'),
          doneKey: 'ai.slash.diskDone',
        );
      case AiSlashCommands.lihatLog:
        final unit = AiSlashCommands.safeUnit(
          invocation.trimmedArg.isEmpty ? 'nginx' : invocation.trimmedArg,
        );
        if (unit == null) {
          _toast(L10n.t('ai.slash.logUsage'));
          return;
        }
        await _runSlashReadOnly(
          invocation,
          AiSlashCommands.logCommand(unit),
          title: L10n.t('ai.slash.logTitle', {'unit': unit}),
          doneKey: 'ai.slash.logDone',
        );
      case AiSlashCommands.laporan:
        await _runSlashReport(invocation);
      default:
        _appendSlashPair(invocation.raw, _slashHelpText());
    }
  }

  Future<void> _runSlashReadOnly(
    AiSlashInvocation invocation,
    String command, {
    required String title,
    required String doneKey,
  }) async {
    HapticFeedback.lightImpact();
    setState(() {
      _localSessionId ??= '${DateTime.now().millisecondsSinceEpoch}';
      _messages.add(_Message(true, text: invocation.raw));
      _busy = true;
    });
    final result = _Message(false, loading: true, phase: AiPhase.running);
    result.addPhaseEvent(
      AiPhaseEvent(AiPhase.running, tool: 'bash', detail: command),
    );
    setState(() => _messages.add(result));
    _scrollToBottom();
    try {
      final output = await _api.runCommand(command);
      final redacted = AiRedactor.redact(output.trim());
      if (!mounted) return;
      setState(() {
        result.loading = false;
        result.text =
            '**$title**\n\n${L10n.t(doneKey)}\n\n'
            '```text\n${redacted.text.isEmpty ? '—' : redacted.text}\n```';
      });
      _scrollToBottom();
      await _saveSession();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        result.loading = false;
        result.text = L10n.t('ai.slash.failed', {'error': errText(e)});
      });
      _scrollToBottom();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _runSlashReport(AiSlashInvocation invocation) async {
    final state = context.read<AppState>();
    HapticFeedback.lightImpact();
    setState(() {
      _localSessionId ??= '${DateTime.now().millisecondsSinceEpoch}';
      _messages.add(_Message(true, text: invocation.raw));
      _busy = true;
    });
    final result = _Message(false, loading: true, phase: AiPhase.running);
    result.addPhaseEvent(
      AiPhaseEvent(AiPhase.running, tool: 'context', detail: 'laporan server'),
    );
    setState(() => _messages.add(result));
    _scrollToBottom();
    try {
      final report = await AiServerContext.buildReport(state);
      if (!mounted) return;
      setState(() {
        result.loading = false;
        result.text = report;
      });
      _scrollToBottom();
      await _saveSession();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        result.loading = false;
        result.text = L10n.t('ai.slash.failed', {'error': errText(e)});
      });
      _scrollToBottom();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _showSlashCommands() async {
    final picked = await showModalBottomSheet<AiSlashCommandDef>(
      context: context,
      backgroundColor: context.surface,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                L10n.t('ai.slash.buttonTitle'),
                style: ctx.theme.textTheme.titleLarge,
              ),
              const SizedBox(height: 2),
              Text(
                L10n.t('ai.slash.buttonHint'),
                style: ctx.theme.textTheme.bodySmall,
              ),
              const SizedBox(height: 10),
              for (final command in AiSlashCommands.all)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(
                    _slashIcon(command.name),
                    color: Palette.tangerineDeep,
                  ),
                  title: Text(
                    command.usage,
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 13,
                    ),
                  ),
                  subtitle: Text(
                    L10n.t(command.descKey),
                    style: ctx.theme.textTheme.bodySmall,
                  ),
                  onTap: () => Navigator.pop(ctx, command),
                ),
            ],
          ),
        ),
      ),
    );
    if (picked == null || !mounted) return;
    final invocation = AiSlashCommands.parse(picked.usage);
    if (invocation != null) await _runSlash(invocation);
  }

  Future<void> _sendPrompt(String prompt) async {
    if (prompt.isEmpty || _busy || _selected == null || _api.isReady == false) {
      if (_selected == null || _api.isReady == false) {
        snack(context, L10n.t('ai.notReady'));
      }
      return;
    }
    HapticFeedback.lightImpact();
    final user = _Message(true, text: prompt, model: _selected!.key);
    final assistant = _Message(false, loading: true, model: _selected!.key);
    setState(() {
      _localSessionId ??= '${DateTime.now().millisecondsSinceEpoch}';
      _messages.addAll([user, assistant]);
      _busy = true;
    });
    _scrollToBottom();

    String? remotePath;
    try {
      if (_attachedBytes != null && _attachedName != null) {
        setState(() {
          assistant.addPhaseEvent(
            AiPhaseEvent(AiPhase.uploading, detail: _attachedName),
          );
        });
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
              _messages.add(
                _Message(
                  false,
                  text:
                      '⚠️ Lampiran gagal di-upload: ${errText(e)}. '
                      'Chat tetap dilanjutkan tanpa lampiran.',
                ),
              );
            });
          }
        }
      }
      final startedAt = DateTime.now();
      final redaction = AiRedactor.redact(prompt);
      if (redaction.count > 0 && mounted) {
        snack(context, L10n.t('ai.redacted', {'count': '${redaction.count}'}));
      }
      var contextText = '';
      if (_contextEnabled) {
        try {
          contextText = await AiServerContext.build(
            context.read<AppState>(),
            note: _note,
          );
        } catch (_) {
          contextText = '';
        }
      }
      final prefixes = [
        _presetPrompt,
        contextText,
        _compaction,
        _handoff,
      ].where((value) => value.trim().isNotEmpty).toList();
      final effective = prefixes.isEmpty
          ? redaction.text
          : '${prefixes.join('\n\n')}\n\n${redaction.text}';
      final reply = await _api.chat(
        text: effective,
        model: _selected!,
        uploadedPath: remotePath,
        sessionId: _remoteSessionId,
        analyzingText: L10n.t('ai.analyzingFile'),
        effortInstruction: _effortPrompt,
        copilotInstruction: _copilotPrompt,
        onProgress: (partial) {
          if (!mounted) return;
          setState(() {
            assistant.loading = true;
            assistant.text = partial;
          });
          _scrollToBottom();
        },
        onPhase: (event) {
          if (!mounted) return;
          setState(() => assistant.addPhaseEvent(event));
        },
      );
      if (!mounted) return;
      setState(() {
        assistant.loading = false;
        assistant.text = reply.text;
        assistant.elapsed = DateTime.now().difference(startedAt);
        assistant.tokens = (reply.text.length / 4).ceil();
        _remoteSessionId = reply.sessionId;
      });
      _scrollToBottom();
      await _saveSession();
      try {
        await AiUsageService.record(
          store: context.read<AppState>().store,
          agent: 'opencode',
          model: _selected?.key ?? '',
          inputText: effective,
          outputText: reply.text,
          sessionId: reply.sessionId,
        );
      } catch (_) {}
      _handoff = '';
      await _maybeCompact();
      final outputs = await _collectOutputs(since: startedAt);
      if (!mounted) return;
      setState(() => assistant.outputs = outputs);
      _scrollToBottom();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        assistant.loading = false;
        assistant.text = 'Error: ${errText(e)}';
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

  Future<void> _onMessageAction(_MsgAction action, int index) async {
    if (index < 0 || index >= _messages.length) return;
    final message = _messages[index];
    switch (action) {
      case _MsgAction.copy:
        Clipboard.setData(ClipboardData(text: message.text));
        snack(context, L10n.t('common.copied'));
      case _MsgAction.speak:
        snack(context, L10n.t('ai.speaking'));
        await _tts.speak(message.text);
      case _MsgAction.regenerate:
        final userIndex = _messages
            .sublist(0, index)
            .lastIndexWhere((m) => m.isUser && !m.loading);
        if (userIndex < 0) return;
        final prompt = _messages[userIndex].text;
        setState(() {
          _messages.removeRange(userIndex, _messages.length);
          _remoteSessionId = null;
          _localSessionId = DateTime.now().millisecondsSinceEpoch.toString();
        });
        await _sendPrompt(prompt);
      case _MsgAction.edit:
        if (!message.isUser) return;
        setState(() {
          _controller.text = message.text;
          _controller.selection = TextSelection.collapsed(
            offset: message.text.length,
          );
          _messages.removeRange(index, _messages.length);
          _remoteSessionId = null;
        });
        _focus.requestFocus();
      case _MsgAction.delete:
        setState(() {
          _messages.removeAt(index);
          if (_messages.isEmpty) {
            _messages.add(_Message(false, text: L10n.t('ai.emptyChat')));
          }
        });
        await _saveSession();
      case _MsgAction.log:
        await _showPhaseLog(message);
    }
  }

  Future<void> _exportChat() async {
    if (_messages.isEmpty) return;
    final buffer = StringBuffer()
      ..writeln('# ServerSaku Chat')
      ..writeln()
      ..writeln('- Server: ${context.read<AppState>().profile?.name ?? '-'}')
      ..writeln('- Model: ${_selected?.key ?? '-'}')
      ..writeln('- Preset: ${L10n.t('ai.preset.$_preset')}')
      ..writeln('- Effort: ${L10n.t('ai.effort.$_effort')}')
      ..writeln(
        '- ${L10n.t('ai.copilot')}: '
        '${_copilot ? L10n.t('common.enabled') : L10n.t('common.disabled')}',
      )
      ..writeln('- Catatan server: ${_note.isEmpty ? '-' : _note}')
      ..writeln('- Diekspor: ${DateTime.now().toIso8601String()}')
      ..writeln()
      ..writeln('---');
    for (final message in _messages) {
      if (message.loading || message.text.trim().isEmpty) continue;
      final time =
          '${message.time.hour.toString().padLeft(2, '0')}:'
          '${message.time.minute.toString().padLeft(2, '0')}';
      buffer
        ..writeln()
        ..writeln('## ${message.isUser ? L10n.t('ai.you') : 'AI'} — $time')
        ..writeln()
        ..writeln(message.text);
    }
    try {
      final path = await FilePicker.saveFile(
        dialogTitle: L10n.t('ai.export'),
        fileName: 'serversaku-chat-${DateTime.now().millisecondsSinceEpoch}.md',
        bytes: Uint8List.fromList(utf8.encode(buffer.toString())),
      );
      if (!mounted) return;
      snack(
        context,
        path == null ? L10n.t('common.cancel') : L10n.t('ai.exportDone'),
      );
    } catch (e) {
      if (!mounted) return;
      snack(context, L10n.t('common.failed', {'error': errText(e)}));
    }
  }

  void _toast(String text) {
    if (!mounted) return;
    snack(context, text);
  }

  Future<void> _saveOutput(_OutputFile file) async {
    if (file.isSaved) {
      _toast(L10n.t('ai.outputSavedTo', {'path': file.publicPath}));
      return;
    }
    final location = await PlatformService.copyToDownloads(
      file.localPath,
      file.name,
    );
    if (location == null) {
      _toast(L10n.t('ai.outputSaveFailed'));
      return;
    }
    if (!mounted) return;
    setState(() {
      final index = _outputs.indexOf(file);
      if (index >= 0) _outputs[index] = file.copyWith(publicLocation: location);
    });
    _toast(L10n.t('ai.outputSavedTo', {'path': file.publicPath}));
  }

  _OutputFile _fresh(_OutputFile file) {
    final index = _outputs.indexWhere((f) => f.name == file.name);
    return index >= 0 ? _outputs[index] : file;
  }

  Future<void> _openOutput(_OutputFile file) async {
    var target = _fresh(file);
    if (!target.isSaved) {
      await _saveOutput(target);
      target = _fresh(file);
    }
    if (!mounted) return;
    final location = target.isSaved ? target.publicLocation! : target.localPath;
    final opened = await PlatformService.openFile(location, name: target.name);
    if (!opened) _toast(L10n.t('ai.outputSaveFailed'));
  }

  Future<List<_OutputFile>> _collectOutputs({DateTime? since}) async {
    final collected = <_OutputFile>[];
    try {
      await PlatformService.ensureOutputFolder();
      final outputs = await _files.outputs(since: since);
      if (outputs.isEmpty || !mounted) return collected;
      final dir = await getApplicationDocumentsDirectory();
      final target = Directory('${dir.path}/serversaku/ai_outputs')
        ..createSync(recursive: true);
      for (final out in outputs.take(8)) {
        if (_downloaded.contains(out.name)) continue;
        final local = '${target.path}/${out.name}';
        try {
          await _files.downloadFile(out.path, local);
          _downloaded.add(out.name);
          final kind = _kindFor(out.name);
          String? thumb;
          if (kind == _OutputKind.video) {
            thumb = await PlatformService.videoThumbnail(local);
          } else if (kind == _OutputKind.pdf) {
            thumb = await PlatformService.pdfThumbnail(local);
          }
          final location = await PlatformService.copyToDownloads(
            local,
            out.name,
          );
          final file = _OutputFile(
            name: out.name,
            localPath: local,
            remotePath: out.path,
            size: out.size,
            kind: kind,
            thumbPath: thumb,
            publicLocation: location,
          );
          collected.add(file);
          if (!mounted) return collected;
          setState(() => _outputs.add(file));
        } catch (_) {}
      }
      if (collected.isNotEmpty && mounted) _scrollToBottom();
    } catch (_) {}
    return collected;
  }

  Future<void> _showOutputs() async {
    if (_outputs.isEmpty) {
      await _collectOutputs();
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
        padding: EdgeInsets.fromLTRB(
          16,
          16,
          16,
          24 + MediaQuery.viewInsetsOf(ctx).bottom,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    L10n.t('ai.outputs'),
                    style: ctx.theme.textTheme.titleLarge,
                  ),
                ),
                if (_outputs.isNotEmpty)
                  TextButton.icon(
                    onPressed: () async {
                      for (final file in _outputs) {
                        await _saveOutput(file);
                      }
                    },
                    icon: const Icon(Icons.download_rounded, size: 16),
                    label: Text(L10n.t('ai.outputDownloads')),
                  ),
              ],
            ),
            const SizedBox(height: 2),
            Text(
              L10n.t('ai.outputFolder'),
              style: ctx.theme.textTheme.bodySmall?.copyWith(
                color: Palette.tangerineDeep,
              ),
            ),
            const SizedBox(height: 8),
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
                    return _OutputCard(
                      file: file,
                      compact: false,
                      onOpen: () => _openOutput(file),
                      onSave: () => _saveOutput(file),
                    );
                  },
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _outputPreview(List<_OutputFile> files) {
    if (files.isEmpty) return const SizedBox.shrink();
    return Column(
      children: [
        for (final file in files)
          _OutputCard(
            file: file,
            compact: true,
            onOpen: () => _openOutput(file),
            onSave: () => _saveOutput(file),
          ),
      ],
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    _focus.dispose();
    _scroll.dispose();
    _tts.dispose();
    _api.dispose();
    super.dispose();
  }

  Widget _bannerChip({
    required IconData icon,
    required String label,
    required VoidCallback onTap,
    bool active = false,
  }) {
    final c = GlassColors.of(context);
    final fg = active ? Glass.ink : c.fg2;
    return InkWell(
      borderRadius: BorderRadius.circular(999),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
        decoration: BoxDecoration(
          color: active
              ? Glass.lime
              : (c.isDark
                    ? Colors.white.withValues(alpha: 0.06)
                    : Colors.white.withValues(alpha: 0.62)),
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: active
                ? (c.isDark ? Glass.lime : Glass.ink)
                : (c.isDark ? c.hairline : c.edge),
            width: active && !c.isDark ? 1.2 : 1,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 13, color: fg),
            const SizedBox(width: 5),
            Text(
              label,
              style: TextStyle(
                fontSize: 10.5,
                fontWeight: FontWeight.w800,
                color: fg,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _modelBanner() {
    final c = GlassColors.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: c.isDark
            ? Colors.white.withValues(alpha: 0.04)
            : Colors.white.withValues(alpha: 0.42),
        border: Border(
          bottom: BorderSide(color: c.isDark ? c.hairline : c.edge),
        ),
      ),
      child: Column(
        children: [
          InkWell(
            onTap: _pickModel,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
              child: Row(
                children: [
                  Icon(Icons.auto_awesome_rounded, size: 16, color: c.fg2),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      _initializing
                          ? L10n.t('ai.loadingModels')
                          : L10n.t('ai.model', {
                              'model':
                                  '${_selected?.label ?? L10n.t('ai.noModel')}'
                                  '  •  ${_selected?.key ?? "-"}',
                            }),
                      style: context.theme.textTheme.bodySmall?.copyWith(
                        color: c.fg2,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  Text(
                    '~$_tokenLabel ${L10n.t('ai.tokens')}',
                    style: TextStyle(fontSize: 10, color: c.fg3),
                  ),
                  const SizedBox(width: 4),
                  const Icon(Icons.expand_more_rounded, size: 18),
                ],
              ),
            ),
          ),
          LinearProgressIndicator(
            value: (_tokenEstimate / 128000).clamp(0.0, 1.0),
            minHeight: 3,
            backgroundColor: c.track,
            color: Glass.lime,
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 4, 14, 4),
            child: Wrap(
              spacing: 8,
              runSpacing: 5,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                _bannerChip(
                  icon: Icons.tune_rounded,
                  label:
                      '${L10n.t('ai.preset')}: ${L10n.t('ai.preset.$_preset')}',
                  onTap: _pickPreset,
                ),
                _bannerChip(
                  icon: Icons.bolt_rounded,
                  label:
                      '${L10n.t('ai.effort')}: ${L10n.t('ai.effort.$_effort').split(' • ').first}',
                  onTap: _pickEffort,
                  active: _effort == 'high',
                ),
                _bannerChip(
                  icon: Icons.terminal_rounded,
                  label: _copilot
                      ? L10n.t('ai.copilotOn')
                      : L10n.t('ai.copilot'),
                  onTap: _toggleCopilot,
                  active: _copilot,
                ),
                _bannerChip(
                  icon: Icons.note_alt_rounded,
                  label: _note.isEmpty
                      ? L10n.t('ai.note')
                      : L10n.t('ai.noteActive'),
                  onTap: _editNote,
                  active: _note.isNotEmpty,
                ),
                _bannerChip(
                  icon: Icons.public_rounded,
                  label: _contextEnabled
                      ? L10n.t('ai.contextOn')
                      : L10n.t('ai.context'),
                  onTap: _toggleContext,
                  active: _contextEnabled,
                ),
                _bannerChip(
                  icon: Icons.shield_rounded,
                  label: _guardrails.isEmpty
                      ? L10n.t('ai.guard')
                      : '${L10n.t('ai.guard')} (${_guardrails.length})',
                  onTap: _editGuardrails,
                  active: _guardrails.isNotEmpty,
                ),
                _bannerChip(
                  icon: Icons.library_books_rounded,
                  label: L10n.t('ai.promptTitle'),
                  onTap: _openPromptLibrary,
                ),
                _bannerChip(
                  icon: Icons.dns_rounded,
                  label: L10n.t('ai.cross'),
                  onTap: _askAllServers,
                ),
                Text(
                  '${_messages.where((m) => !m.loading).length} ${L10n.t('ai.messages')}',
                  style: TextStyle(fontSize: 10, color: c.fg3),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _healthBanner() {
    final empty = !_initializing && _models.isEmpty;
    if (_initError == null && !empty) return const SizedBox.shrink();
    final message = _initError ?? L10n.t('ai.noModelsHint');
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 2),
      child: SoftCard(
        color: Palette.rose.withValues(alpha: 0.12),
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(
                  Icons.warning_amber_rounded,
                  size: 18,
                  color: Palette.rose,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    L10n.t('ai.healthTitle'),
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 13,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              message,
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 11, color: context.textSoft),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                OutlinedButton(
                  onPressed: _healthBusy ? null : _retryInit,
                  child: Text(L10n.t('common.retry')),
                ),
                const SizedBox(width: 8),
                FilledButton(
                  onPressed: _healthBusy ? null : _restartOpenCode,
                  child: _healthBusy
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : Text(L10n.t('ai.restartOpenCode')),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _quickPrompts() {
    const items = [
      ('disk', Icons.storage_rounded),
      ('nginx', Icons.dns_rounded),
      ('security', Icons.shield_rounded),
      ('docker', Icons.inventory_2_rounded),
    ];
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 2, 12, 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            L10n.t('ai.quickTitle'),
            style: TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.w800,
              color: context.textSoft,
            ),
          ),
          const SizedBox(height: 6),
          SizedBox(
            height: 38,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 0),
              children: [
                for (final (key, icon) in items)
                  Padding(
                    padding: const EdgeInsets.only(right: 7),
                    child: Material(
                      color: context.isDark
                          ? Colors.white.withValues(alpha: 0.06)
                          : Colors.white.withValues(alpha: 0.62),
                      borderRadius: BorderRadius.circular(11),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(11),
                        onTap: _busy
                            ? null
                            : () => _sendPrompt(L10n.t('ai.quickPrompt.$key')),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 11,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(11),
                            border: Border.all(
                              color: context.isDark
                                  ? Colors.white.withValues(alpha: 0.14)
                                  : Colors.white,
                            ),
                          ),
                          child: Center(
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(icon, size: 14, color: context.textSoft),
                                const SizedBox(width: 6),
                                Flexible(
                                  child: Text(
                                    L10n.t('ai.quick.$key'),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      height: 1.1,
                                      fontWeight: FontWeight.w700,
                                      color: _busy
                                          ? context.textSoft
                                          : context.text,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return GlassScaffold(
      appBar: AppBar(
        title: Text(L10n.t('ai.title')),
        actions: [
          IconButton(
            tooltip: L10n.t('agent.switch'),
            onPressed: _handoffToHermes,
            icon: const Icon(Icons.swap_horiz_rounded),
          ),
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
            tooltip: L10n.t('ai.export'),
            onPressed: _exportChat,
            icon: const Icon(Icons.ios_share_rounded),
          ),
          IconButton(
            tooltip: L10n.t('settings.outputFolder'),
            onPressed: () async {
              final ok = await PlatformService.ensureOutputFolder();
              _toast(
                ok
                    ? L10n.t('ai.outputFolderReady')
                    : L10n.t('ai.outputSaveFailed'),
              );
            },
            icon: const Icon(Icons.create_new_folder_rounded),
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
          _modelBanner(),
          _healthBanner(),
          if (_attachedName != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
              child: Chip(
                avatar: const Icon(Icons.attach_file_rounded, size: 16),
                label: Text(_attachedName!, overflow: TextOverflow.ellipsis),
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
                final c = GlassColors.of(context);
                final timeText =
                    '${message.time.hour.toString().padLeft(2, '0')}:'
                    '${message.time.minute.toString().padLeft(2, '0')}';
                final elapsed = message.elapsed;
                return Align(
                  alignment: isUser
                      ? Alignment.centerRight
                      : Alignment.centerLeft,
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      maxWidth: MediaQuery.of(context).size.width * 0.86,
                    ),
                    child: Container(
                      margin: const EdgeInsets.symmetric(vertical: 6),
                      padding: const EdgeInsets.all(13),
                      decoration: BoxDecoration(
                        color: isUser
                            ? Glass.lime
                            : (c.isDark
                                  ? Colors.white.withValues(alpha: 0.07)
                                  : Colors.white.withValues(alpha: 0.74)),
                        borderRadius: BorderRadius.only(
                          topLeft: const Radius.circular(18),
                          topRight: const Radius.circular(18),
                          bottomLeft: Radius.circular(isUser ? 18 : 4),
                          bottomRight: Radius.circular(isUser ? 4 : 18),
                        ),
                        border: Border.all(
                          color: isUser
                              ? Glass.ink
                              : (c.isDark ? c.hairline : c.edge),
                          width: isUser ? 1.4 : 1,
                        ),
                        boxShadow: isUser
                            ? [
                                BoxShadow(
                                  color: Glass.ink.withValues(
                                    alpha: c.isDark ? 0.55 : 0.22,
                                  ),
                                  offset: const Offset(0, 3),
                                  blurRadius: 0,
                                ),
                              ]
                            : [
                                BoxShadow(
                                  color: Colors.black.withValues(
                                    alpha: c.isDark ? 0.35 : 0.07,
                                  ),
                                  offset: const Offset(0, 10),
                                  blurRadius: 24,
                                  spreadRadius: -12,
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
                              Flexible(
                                child: Text(
                                  isUser
                                      ? L10n.t('ai.you')
                                      : (_selected?.label ?? 'OpenCode'),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: isUser || !context.isDark
                                        ? Palette.ink
                                        : Palette.cream,
                                    fontWeight: FontWeight.w800,
                                    fontSize: 12,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 6),
                              Text(
                                elapsed == null
                                    ? timeText
                                    : '$timeText • ${(elapsed.inMilliseconds / 1000).toStringAsFixed(1)}s',
                                style: TextStyle(
                                  color: isUser || !context.isDark
                                      ? Palette.inkSoft
                                      : const Color(0xFFB8ADA0),
                                  fontSize: 10,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              if (!message.loading && message.text.isNotEmpty)
                                PopupMenuButton<_MsgAction>(
                                  tooltip: L10n.t('common.more'),
                                  padding: EdgeInsets.zero,
                                  iconSize: 18,
                                  constraints: const BoxConstraints(
                                    minWidth: 26,
                                    minHeight: 26,
                                  ),
                                  icon: Icon(
                                    Icons.more_horiz_rounded,
                                    size: 18,
                                    color: isUser || !context.isDark
                                        ? Palette.inkSoft
                                        : const Color(0xFFB8ADA0),
                                  ),
                                  onSelected: (action) =>
                                      _onMessageAction(action, index),
                                  itemBuilder: (ctx) => [
                                    PopupMenuItem(
                                      value: _MsgAction.copy,
                                      child: Text(L10n.t('common.copy')),
                                    ),
                                    if (!isUser)
                                      PopupMenuItem(
                                        value: _MsgAction.speak,
                                        child: Text(L10n.t('ai.speak')),
                                      ),
                                    if (!isUser)
                                      PopupMenuItem(
                                        value: _MsgAction.regenerate,
                                        child: Text(L10n.t('ai.regenerate')),
                                      ),
                                    if (!isUser && message.log.value.isNotEmpty)
                                      PopupMenuItem(
                                        value: _MsgAction.log,
                                        child: Text(L10n.t('ai.phaseAction')),
                                      ),
                                    if (isUser)
                                      PopupMenuItem(
                                        value: _MsgAction.edit,
                                        child: Text(L10n.t('ai.editSend')),
                                      ),
                                    PopupMenuItem(
                                      value: _MsgAction.delete,
                                      child: Text(L10n.t('common.delete')),
                                    ),
                                  ],
                                ),
                            ],
                          ),
                          const SizedBox(height: 9),
                          if (!isUser && message.loading)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 8),
                              child: _PhaseStatus(
                                phase: message.phase,
                                startedAt: message.time,
                                onTap: () => _showPhaseLog(message),
                              ),
                            ),
                          isUser
                              ? SelectableText(
                                  message.text,
                                  style: const TextStyle(
                                    color: Palette.ink,
                                    fontSize: 14,
                                    height: 1.45,
                                  ),
                                )
                              : _assistantMarkdown(
                                  message.text,
                                  dark: context.isDark,
                                  copilot: _copilot,
                                  onRun: _runCommand,
                                  onRunStep: _canRunStructured
                                      ? _runPlanStep
                                      : null,
                                  onAction: _openAction,
                                ),
                          if (!isUser) _outputPreview(message.outputs),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
          if (!_busy && _messages.every((m) => !m.isUser)) _quickPrompts(),
          ValueListenableBuilder<TextEditingValue>(
            valueListenable: _controller,
            builder: (context, value, _) {
              if (_busy) return const SizedBox.shrink();
              final suggestions = AiSlashCommands.suggest(value.text);
              if (suggestions.isEmpty) return const SizedBox.shrink();
              return Padding(
                padding: const EdgeInsets.fromLTRB(14, 4, 14, 2),
                child: SizedBox(
                  height: 36,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: suggestions.length,
                    separatorBuilder: (_, _) => const SizedBox(width: 7),
                    itemBuilder: (context, index) {
                      final command = suggestions[index];
                      return Material(
                        color: context.isDark
                            ? Colors.white.withValues(alpha: 0.06)
                            : Colors.white.withValues(alpha: 0.62),
                        borderRadius: BorderRadius.circular(11),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(11),
                          onTap: () {
                            _controller.text = command.usage;
                            _controller.selection = TextSelection.collapsed(
                              offset: _controller.text.length,
                            );
                            _focus.requestFocus();
                          },
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 11,
                              vertical: 6,
                            ),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(11),
                              border: Border.all(
                                color: context.isDark
                                    ? Colors.white.withValues(alpha: 0.14)
                                    : Colors.white,
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  _slashIcon(command.name),
                                  size: 14,
                                  color: context.textSoft,
                                ),
                                const SizedBox(width: 6),
                                Text(
                                  command.usage,
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w800,
                                    color: context.text,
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
              );
            },
          ),
          Padding(
            padding: EdgeInsets.fromLTRB(12, 4, 12, 12 + appDockInset(context)),
            child: SoftCard(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
              child: Row(
                children: [
                  IconButton(
                    tooltip: L10n.t('ai.slash.button'),
                    onPressed: _busy ? null : _showSlashCommands,
                    icon: Icon(Icons.bolt_rounded, color: context.textSoft),
                  ),
                  IconButton(
                    tooltip: L10n.t('ai.attach'),
                    onPressed: _busy ? null : _pickFile,
                    icon: Icon(
                      Icons.attach_file_rounded,
                      color: context.textSoft,
                    ),
                  ),
                  Expanded(
                    child: TextField(
                      controller: _controller,
                      focusNode: _focus,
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
                              snack(context, L10n.t('ai.stopping'));
                            }
                          },
                          icon: const Icon(
                            Icons.stop_circle_rounded,
                            color: Palette.rose,
                          ),
                        )
                      : IconButton(
                          tooltip: L10n.t('ai.send'),
                          onPressed: _send,
                          icon: Icon(
                            Icons.send_rounded,
                            color: context.isDark ? Glass.lime : Glass.ink,
                          ),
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
