import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/l10n.dart';
import '../core/theme.dart';
import 'widgets.dart';

/// Aksi cepat yang dipanggil dari tombol petir di dock.
enum DockAction { terminal, backup, restart }

class _Destination {
  const _Destination(this.icon, this.label);

  final IconData icon;
  final String label;
}

/// Dock bawah bergaya neobrutalisme: lima tujuan utama, tombol aksi cepat,
/// dan tombol setelan yang terpisah dari daftar tab.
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
      _Destination(Icons.space_dashboard_rounded, L10n.t('nav.dashboard')),
      _Destination(Icons.tune_rounded, L10n.t('nav.services')),
      _Destination(Icons.web_rounded, L10n.t('nav.web')),
      _Destination(Icons.folder_rounded, L10n.t('nav.files')),
      _Destination(Icons.smart_toy_rounded, L10n.t('nav.ai')),
    ];

    // BottomNavigationBar menambahkan viewPadding.bottom secara internal;
    // dock kustom perlu melakukan hal yang sama agar tidak tertutup gesture bar.
    return SafeArea(
      top: false,
      left: false,
      right: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 0, 12, 10),
        child: SoftCard(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 7),
          radius: 26,
          child: SizedBox(
            height: 62,
            child: Row(
              children: [
                _DockButton(
                  icon: Icons.bolt_rounded,
                  tooltip: L10n.t('dash.quickActions'),
                  color: Palette.tangerineDeep,
                  onTap: () => _showActions(context),
                ),
                const SizedBox(width: 6),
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
                const SizedBox(width: 6),
                _DockButton(
                  icon: Icons.settings_rounded,
                  tooltip: L10n.t('settings.title'),
                  color: context.isDark ? Palette.cream : Palette.ink,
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
        borderRadius: const BorderRadius.vertical(top: Radius.circular(26)),
        side: BorderSide(
          color: context.isDark ? Palette.cream : Palette.neoBorder,
          width: 2.5,
        ),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                L10n.t('dash.quickActions'),
                style: ctx.theme.textTheme.titleLarge,
              ),
              const SizedBox(height: 4),
              Text(
                L10n.t('dash.quickSub'),
                style: ctx.theme.textTheme.bodySmall?.copyWith(
                  color: ctx.textSoft,
                ),
              ),
              const SizedBox(height: 14),
              _ActionTile(
                icon: Icons.terminal_rounded,
                color: Palette.tangerineDeep,
                label: L10n.t('dash.terminal'),
                onTap: () => _run(ctx, DockAction.terminal),
              ),
              _ActionTile(
                icon: Icons.backup_rounded,
                color: Palette.pine,
                label: L10n.t('dash.backup'),
                onTap: () => _run(ctx, DockAction.backup),
              ),
              _ActionTile(
                icon: Icons.restart_alt_rounded,
                color: Palette.rose,
                label: L10n.t('dash.restart'),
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
    final color = active ? Palette.ink : context.textSoft;
    return Semantics(
      selected: active,
      button: true,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOutBack,
          decoration: BoxDecoration(
            color: active ? Palette.tangerine : Colors.transparent,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: active
                  ? (context.isDark ? Palette.cream : Palette.neoBorder)
                  : Colors.transparent,
              width: 2,
            ),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(destination.icon, size: 21, color: color),
              const SizedBox(height: 2),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  destination.label,
                  maxLines: 1,
                  style: TextStyle(
                    fontSize: 10.5,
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
    required this.color,
    required this.onTap,
  });

  final IconData icon;
  final String tooltip;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          width: 46,
          height: 46,
          decoration: BoxDecoration(
            color: Palette.tangerine.withValues(alpha: 0.16),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: context.isDark ? Palette.cream : Palette.neoBorder,
              width: 2,
            ),
          ),
          child: Icon(icon, size: 21, color: color),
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
    required this.onTap,
  });

  final IconData icon;
  final Color color;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: CircleAvatar(
        backgroundColor: color.withValues(alpha: 0.16),
        child: Icon(icon, color: color, size: 20),
      ),
      title: Text(label, style: context.theme.textTheme.bodyLarge),
      trailing: const Icon(Icons.chevron_right_rounded),
      onTap: onTap,
    );
  }
}
