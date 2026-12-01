import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/l10n.dart';
import '../core/theme.dart';
import 'widgets.dart';

/// Aksi cepat yang dipanggil dari tombol petir di dock.
enum DockAction { terminal, tools, backup, restart }

class _Destination {
  const _Destination(this.icon, this.activeIcon, this.label);

  final IconData icon;
  final IconData activeIcon;
  final String label;
}

/// Dock bawah mengambang: lima tujuan utama, tombol aksi cepat, dan setelan.
class AppDock extends StatelessWidget {
  const AppDock({
    super.key,
    required this.index,
    required this.onDestination,
    required this.onAction,
    required this.onSettings,
  });

  final int index;
  final ValueChanged<int> onDestination;
  final ValueChanged<DockAction> onAction;
  final VoidCallback onSettings;

  @override
  Widget build(BuildContext context) {
    final destinations = <_Destination>[
      _Destination(Icons.space_dashboard_outlined, Icons.space_dashboard_rounded,
          L10n.t('nav.dashboard')),
      _Destination(Icons.tune_rounded, Icons.tune_rounded, L10n.t('nav.services')),
      _Destination(Icons.language_rounded, Icons.language_rounded, L10n.t('nav.web')),
      _Destination(Icons.folder_outlined, Icons.folder_rounded, L10n.t('nav.files')),
      _Destination(Icons.auto_awesome_outlined, Icons.auto_awesome_rounded,
          L10n.t('nav.ai')),
    ];

    return SafeArea(
      top: false,
      left: false,
      right: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 0, 14, 12),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 7),
          decoration: BoxDecoration(
            color: context.isDark
                ? Palette.surfaceDark.withValues(alpha: 0.96)
                : Colors.white.withValues(alpha: 0.97),
            borderRadius: BorderRadius.circular(28),
            border: Border.all(color: context.border),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: context.isDark ? 0.4 : 0.10),
                blurRadius: 28,
                offset: const Offset(0, 12),
              ),
            ],
          ),
          child: SizedBox(
            height: 60,
            child: Row(
              children: [
                _DockButton(
                  icon: Icons.bolt_rounded,
                  tooltip: L10n.t('dash.quickActions'),
                  onTap: () => _showActions(context),
                ),
                const SizedBox(width: 4),
                for (var i = 0; i < destinations.length; i++) ...[
                  Expanded(
                    child: _DockTab(
                      destination: destinations[i],
                      active: i == index,
                      onTap: () {
                        HapticFeedback.selectionClick();
                        onDestination(i);
                      },
                    ),
                  ),
                  if (i != destinations.length - 1) const SizedBox(width: 2),
                ],
                const SizedBox(width: 4),
                _DockButton(
                  icon: Icons.settings_rounded,
                  tooltip: L10n.t('settings.title'),
                  onTap: () {
                    HapticFeedback.selectionClick();
                    onSettings();
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _showActions(BuildContext context) {
    HapticFeedback.mediumImpact();
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: context.surface,
      shape: RoundedRectangleBorder(
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        side: BorderSide(color: context.border),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                L10n.t('dash.quickActions'),
                style: ctx.theme.textTheme.titleLarge,
              ),
              const SizedBox(height: 3),
              Text(
                L10n.t('dash.quickSub'),
                style: ctx.theme.textTheme.bodySmall?.copyWith(
                  color: ctx.textSoft,
                ),
              ),
              const SizedBox(height: 14),
              _ActionTile(
                icon: Icons.terminal_rounded,
                color: Palette.tangerine,
                label: L10n.t('dash.terminal'),
                subtitle: 'ssh shell',
                onTap: () => _run(ctx, DockAction.terminal),
              ),
              _ActionTile(
                icon: Icons.monitor_heart_rounded,
                color: Palette.sky,
                label: L10n.t('ops.title'),
                subtitle: L10n.t('ops.subtitle'),
                onTap: () => _run(ctx, DockAction.tools),
              ),
              _ActionTile(
                icon: Icons.backup_rounded,
                color: Palette.pine,
                label: L10n.t('dash.backup'),
                subtitle: L10n.t('dash.backupSub'),
                onTap: () => _run(ctx, DockAction.backup),
              ),
              _ActionTile(
                icon: Icons.restart_alt_rounded,
                color: Palette.rose,
                label: L10n.t('dash.restart'),
                subtitle: L10n.t('dash.restartBody'),
                onTap: () => _run(ctx, DockAction.restart),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _run(BuildContext ctx, DockAction action) {
    Navigator.of(ctx).pop();
    onAction(action);
  }
}

class _DockTab extends StatelessWidget {
  const _DockTab({
    required this.destination,
    required this.active,
    required this.onTap,
  });

  final _Destination destination;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = active ? Colors.white : context.textSoft;
    return Semantics(
      selected: active,
      button: true,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOutCubic,
          decoration: BoxDecoration(
            gradient: active ? Palette.brandGradient : null,
            borderRadius: BorderRadius.circular(18),
            boxShadow: active
                ? [
                    BoxShadow(
                      color: Palette.themePreset.accentDeep.withValues(alpha: 0.28),
                      blurRadius: 12,
                      offset: const Offset(0, 4),
                    ),
                  ]
                : null,
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(active ? destination.activeIcon : destination.icon,
                  size: 20, color: color),
              const SizedBox(height: 2),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  destination.label,
                  maxLines: 1,
                  style: TextStyle(
                    fontSize: 9.5,
                    fontWeight: active ? FontWeight.w800 : FontWeight.w600,
                    color: color,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DockButton extends StatelessWidget {
  const _DockButton({
    required this.icon,
    required this.tooltip,
    required this.onTap,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(17),
        child: Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            color: context.isDark
                ? Palette.surfaceDarkAlt
                : Palette.tangerine.withValues(alpha: 0.10),
            borderRadius: BorderRadius.circular(17),
          ),
          child: Icon(icon, size: 20, color: context.text),
        ),
      ),
    );
  }
}

class _ActionTile extends StatelessWidget {
  const _ActionTile({
    required this.icon,
    required this.color,
    required this.label,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final Color color;
  final String label;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(16),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 10),
            child: Row(
              children: [
                IconBadge(icon: icon, color: color),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(label, style: context.theme.textTheme.bodyLarge),
                      Text(
                        subtitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: context.theme.textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
                const Icon(Icons.chevron_right_rounded, size: 20),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
