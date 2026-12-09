import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/l10n.dart';
import '../core/theme.dart';
import '../core/widgets.dart';
import '../core/confirm.dart';

/// Pilihan agen AI yang tersedia di ServerSaku.
enum AiAgent { opencode, hermes }

extension AiAgentInfo on AiAgent {
  String get id => this == AiAgent.hermes ? 'hermes' : 'opencode';

  String get label => this == AiAgent.hermes ? 'Hermes' : 'OpenCode';

  IconData get icon => this == AiAgent.hermes
      ? Icons.smart_toy_rounded
      : Icons.auto_awesome_rounded;

  Color get color => this == AiAgent.hermes
      ? Palette.lavender
      : Palette.tangerineDeep;

  String get subtitle => this == AiAgent.hermes
      ? L10n.t('agent.hermesSub')
      : L10n.t('agent.opencodeSub');

  static AiAgent? fromId(String? value) {
    if (value == 'hermes') return AiAgent.hermes;
    if (value == 'opencode') return AiAgent.opencode;
    return null;
  }
}

abstract final class AgentPrefs {
  static const _agentKey = 'ai_agent';
  static const _askKey = 'ai_agent_ask';

  static Future<AiAgent?> saved() async {
    final prefs = await SharedPreferences.getInstance();
    return AiAgentInfo.fromId(prefs.getString(_agentKey));
  }

  static Future<bool> ask() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_askKey) ?? true;
  }

  static Future<void> save(AiAgent agent, {required bool ask}) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_agentKey, agent.id);
    await prefs.setBool(_askKey, ask);
  }

  static Future<void> saveAgent(AiAgent agent) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_agentKey, agent.id);
  }

  static Future<void> setAsk(bool ask) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_askKey, ask);
  }
}

/// Tampilkan popup pemilih agen. [force] selalu menampilkan popup meskipun
/// pengguna mematikan pertanyaan dan sudah punya agen default.
Future<AiAgent?> chooseAiAgent(
  BuildContext context, {
  bool force = false,
}) async {
  final remembered = await AgentPrefs.saved();
  final ask = await AgentPrefs.ask();
  if (!force && !ask && remembered != null) return remembered;

  if (!context.mounted) return null;
  var remember = ask;
  final selected = await showModalBottomSheet<AiAgent>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (sheetContext) => StatefulBuilder(
      builder: (sheetContext, setSheetState) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                L10n.t('agent.chooseTitle'),
                style: sheetContext.theme.textTheme.titleLarge,
              ),
              const SizedBox(height: 6),
              Text(
                L10n.t('agent.chooseBody'),
                style: sheetContext.theme.textTheme.bodySmall,
              ),
              const SizedBox(height: 16),
              for (final agent in AiAgent.values) ...[
                _AgentTile(
                  agent: agent,
                  onTap: () => Navigator.of(sheetContext).pop(agent),
                ),
                const SizedBox(height: 10),
              ],
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                value: remember,
                onChanged: (value) => setSheetState(() => remember = value),
                title: Text(
                  L10n.t('settings.aiPicker'),
                  style: const TextStyle(fontSize: 13),
                ),
                subtitle: Text(
                  L10n.t('settings.aiPickerSub'),
                  style: const TextStyle(fontSize: 11),
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
  if (selected == null) return null;
  await AgentPrefs.save(selected, ask: remember);
  if (context.mounted) {
    snack(context, L10n.t('agent.remembered'));
  }
  return selected;
}

class _AgentTile extends StatelessWidget {
  const _AgentTile({required this.agent, required this.onTap});

  final AiAgent agent;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return SoftCard(
      padding: const EdgeInsets.all(14),
      onTap: onTap,
      child: Row(
        children: [
          IconBadge(
            icon: agent.icon,
            color: agent.color,
            size: 46,
            radius: 15,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  agent.label,
                  style: context.theme.textTheme.titleSmall,
                ),
                const SizedBox(height: 2),
                Text(
                  agent.subtitle,
                  style: context.theme.textTheme.bodySmall,
                ),
              ],
            ),
          ),
          Icon(
            Icons.chevron_right_rounded,
            color: context.textSoft,
          ),
        ],
      ),
    );
  }
}
