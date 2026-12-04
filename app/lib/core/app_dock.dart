import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/l10n.dart';
import '../core/theme.dart';

class _Destination {
  const _Destination(this.icon, this.activeIcon, this.label);

  final IconData icon;
  final IconData activeIcon;
  final String label;
}

/// Dock bawah mengambang: enam tujuan utama + setelan.
class AppDock extends StatelessWidget {
  const AppDock({
    super.key,
    required this.index,
    required this.onDestination,
    required this.onSettings,
  });

  final int index;
  final ValueChanged<int> onDestination;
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
      _Destination(Icons.apartment_outlined, Icons.apartment_rounded,
          L10n.t('nav.opsRoom')),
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
    return Semantics(
      button: true,
      label: tooltip,
      child: Tooltip(
        message: tooltip,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(16),
          child: Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: context.isDark
                  ? Palette.surfaceDarkAlt
                  : Palette.tangerine.withValues(alpha: 0.10),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Icon(icon, size: 20, color: context.text),
          ),
        ),
      ),
    );
  }
}
