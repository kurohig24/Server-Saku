import 'package:flutter/material.dart';

import '../core/l10n.dart';
import '../core/theme.dart';
import '../core/widgets.dart';
import 'agent_skills_screen.dart';
import 'agent_supervision_screen.dart';
import 'agent_tasks_screen.dart';
import 'ai_usage_screen.dart';
import 'mcp_client_screen.dart';
import 'mcp_manager_screen.dart';

/// Pusat fitur AI Ops: MCP, supervisi agen, pemakaian model, skill, dan
/// tugas agen terjadwal.
class AiOpsScreen extends StatelessWidget {
  const AiOpsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final entries = <_AiOpsEntry>[
      _AiOpsEntry(
        icon: Icons.hub_rounded,
        color: Palette.lavender,
        title: L10n.t('aiops.mcp.title'),
        subtitle: L10n.t('aiops.mcp.sub'),
        builder: (_) => const McpManagerScreen(),
      ),
      _AiOpsEntry(
        icon: Icons.cable_rounded,
        color: Palette.sky,
        title: L10n.t('aiops.client.title'),
        subtitle: L10n.t('aiops.client.sub'),
        builder: (_) => const McpClientScreen(),
      ),
      _AiOpsEntry(
        icon: Icons.visibility_rounded,
        color: Palette.tangerine,
        title: L10n.t('aiops.agents.title'),
        subtitle: L10n.t('aiops.agents.sub'),
        builder: (_) => const AgentSupervisionScreen(),
      ),
      _AiOpsEntry(
        icon: Icons.insights_rounded,
        color: Palette.pine,
        title: L10n.t('aiops.usage.title'),
        subtitle: L10n.t('aiops.usage.sub'),
        builder: (_) => const AiUsageScreen(),
      ),
      _AiOpsEntry(
        icon: Icons.auto_stories_rounded,
        color: Palette.mint,
        title: L10n.t('aiops.skills.title'),
        subtitle: L10n.t('aiops.skills.sub'),
        builder: (_) => const AgentSkillsScreen(),
      ),
      _AiOpsEntry(
        icon: Icons.schedule_send_rounded,
        color: Palette.peach,
        title: L10n.t('aiops.tasks.title'),
        subtitle: L10n.t('aiops.tasks.sub'),
        builder: (_) => const AgentTasksScreen(),
      ),
    ];
    return GlassScaffold(
      appBar: AppBar(title: Text(L10n.t('aiops.title'))),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 40),
        children: [
          PageHeader(
            eyebrow: 'local-first · ssh',
            title: L10n.t('aiops.title'),
            subtitle: L10n.t('aiops.subtitle'),
            icon: Icons.auto_awesome_motion_rounded,
            accent: Palette.lavender,
          ),
          const SizedBox(height: 20),
          for (final entry in entries) ...[
            SoftCard(
              padding: const EdgeInsets.all(16),
              onTap: () => Navigator.of(
                context,
              ).push(MaterialPageRoute(builder: entry.builder)),
              child: Row(
                children: [
                  IconBadge(
                    icon: entry.icon,
                    color: entry.color,
                    size: 50,
                    radius: 17,
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          entry.title,
                          style: context.theme.textTheme.titleMedium,
                        ),
                        const SizedBox(height: 3),
                        Text(
                          entry.subtitle,
                          style: context.theme.textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Icon(
                    Icons.chevron_right_rounded,
                    color: context.theme.colorScheme.onSurfaceVariant,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
          ],
        ],
      ),
    );
  }
}

class _AiOpsEntry {
  final IconData icon;
  final Color color;
  final String title;
  final String subtitle;
  final WidgetBuilder builder;

  const _AiOpsEntry({
    required this.icon,
    required this.color,
    required this.title,
    required this.subtitle,
    required this.builder,
  });
}
