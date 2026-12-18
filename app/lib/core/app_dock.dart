import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'glass.dart';
import 'l10n.dart';

class _Destination {
  const _Destination(this.icon, this.activeIcon, this.label);

  final IconData icon;
  final IconData activeIcon;
  final String label;
}

/// Tujuan utama yang dipakai bersama oleh dock bawah dan rail samping.
List<_Destination> _mainDestinations() => [
  _Destination(
    Icons.space_dashboard_outlined,
    Icons.space_dashboard_rounded,
    L10n.t('nav.dashboard'),
  ),
  _Destination(Icons.tune_rounded, Icons.tune_rounded, L10n.t('nav.services')),
  _Destination(
    Icons.language_rounded,
    Icons.language_rounded,
    L10n.t('nav.web'),
  ),
  _Destination(
    Icons.folder_outlined,
    Icons.folder_rounded,
    L10n.t('nav.files'),
  ),
  _Destination(
    Icons.auto_awesome_outlined,
    Icons.auto_awesome_rounded,
    L10n.t('nav.ai'),
  ),
];

/// Tinggi visual dock mengambang (tanpa safe area bawah): margin 12 + panel 64.
const double appDockHeight = 76;

/// Menandai apakah dock sedang tampil di bawah layar tab. Saat keyboard
/// terbuka dock disembunyikan, dan Scaffold akar menghapus `viewInsets` dari
/// MediaQuery anak, jadi status ini diteruskan lewat InheritedWidget.
class AppDockScope extends InheritedWidget {
  const AppDockScope({super.key, required this.visible, required super.child});

  final bool visible;

  static bool? maybeVisibleOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<AppDockScope>()?.visible;

  @override
  bool updateShouldNotify(AppDockScope oldWidget) =>
      visible != oldWidget.visible;
}

/// Ruang bawah yang harus disediakan konten tab supaya tidak tertutup dock.
/// Hanya layar di dalam [MainShell] yang punya dock; layar yang dibuka sebagai
/// rute mandiri (mis. AI dari Hermes) tidak perlu ruang tambahan.
///
/// Scaffold akar dengan `extendBody: true` sudah memasukkan tinggi dock
/// (termasuk safe area) ke `MediaQuery.padding.bottom` body, jadi angka itu
/// dipakai langsung agar tidak terhitung dua kali.
double appDockInset(BuildContext context) {
  if (AppDockScope.maybeVisibleOf(context) != true) return 0;
  final reserved = MediaQuery.paddingOf(context).bottom;
  return reserved > 0 ? reserved : appDockHeight;
}

/// Dock bawah mengambang: lima tujuan utama + setelan.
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
    final c = GlassColors.of(context);
    final destinations = _mainDestinations();

    return SafeArea(
      top: false,
      left: false,
      right: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 0, 14, 12),
        child: GlassPanel(
          blur: 24,
          radius: 24,
          padding: const EdgeInsets.symmetric(horizontal: 7),
          child: SizedBox(
            height: 64,
            child: Row(
              children: [
                for (var i = 0; i < destinations.length; i++) ...[
                  Expanded(
                    child: _DockTab(
                      destination: destinations[i],
                      active: i == index,
                      colors: c,
                      onTap: () {
                        HapticFeedback.selectionClick();
                        onDestination(i);
                      },
                    ),
                  ),
                  if (i != destinations.length - 1) const SizedBox(width: 1),
                ],
                Container(
                  width: 1,
                  height: 26,
                  margin: const EdgeInsets.only(left: 3),
                  color: c.track,
                ),
                _DockButton(
                  icon: Icons.settings_rounded,
                  tooltip: L10n.t('settings.title'),
                  colors: c,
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
    required this.colors,
    required this.onTap,
  });

  final _Destination destination;
  final bool active;
  final GlassColors colors;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final style = GlassThemeExt.of(context).style;
    final color = active ? colors.onAccent : colors.fg2;
    return Semantics(
      selected: active,
      button: true,
      label: destination.label,
      child: GestureDetector(
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeOutCubic,
          height: 48,
          margin: const EdgeInsets.symmetric(vertical: 8),
          decoration: BoxDecoration(
            color: active ? colors.accent : Colors.transparent,
            borderRadius: BorderRadius.circular(
              17 * GlassThemeExt.of(context).radiusScale,
            ),
            border: active && style == GlassStyle.glass && !colors.isDark
                ? Border.all(color: Glass.ink, width: 1.5)
                : null,
            boxShadow: active && style == GlassStyle.glass && !colors.isDark
                ? const [BoxShadow(color: Glass.ink, offset: Offset(2, 2))]
                : null,
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                active ? destination.activeIcon : destination.icon,
                size: 18,
                color: color,
              ),
              const SizedBox(height: 2),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  destination.label,
                  maxLines: 1,
                  style: GlassText.body(
                    8.5,
                    weight: FontWeight.w700,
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
    required this.colors,
    required this.onTap,
  });

  final IconData icon;
  final String tooltip;
  final GlassColors colors;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: tooltip,
      child: Tooltip(
        message: tooltip,
        child: GestureDetector(
          onTap: onTap,
          behavior: HitTestBehavior.opaque,
          child: SizedBox(
            width: 42,
            height: 48,
            child: Icon(icon, size: 18, color: colors.fg2),
          ),
        ),
      ),
    );
  }
}

/// Rail samping untuk tablet/foldable/desktop. Menggantikan dock bawah saat
/// lebar layar >= 840 supaya konten punya ruang vertikal penuh.
class AppSideRail extends StatelessWidget {
  const AppSideRail({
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
    final c = GlassColors.of(context);
    final destinations = _mainDestinations();
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 12, 6, 12),
      child: GlassPanel(
        blur: 24,
        radius: 26,
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
        child: SizedBox(
          width: 72,
          child: Column(
            children: [
              for (var i = 0; i < destinations.length; i++)
                Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: _SideRailTab(
                    destination: destinations[i],
                    active: i == index,
                    colors: c,
                    onTap: () {
                      HapticFeedback.selectionClick();
                      onDestination(i);
                    },
                  ),
                ),
              const Spacer(),
              Container(
                width: 36,
                height: 1,
                margin: const EdgeInsets.symmetric(vertical: 8),
                color: c.track,
              ),
              _SideRailButton(
                icon: Icons.settings_rounded,
                tooltip: L10n.t('settings.title'),
                colors: c,
                onTap: onSettings,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SideRailTab extends StatelessWidget {
  const _SideRailTab({
    required this.destination,
    required this.active,
    required this.colors,
    required this.onTap,
  });

  final _Destination destination;
  final bool active;
  final GlassColors colors;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final style = GlassThemeExt.of(context).style;
    final color = active ? colors.onAccent : colors.fg2;
    return Semantics(
      selected: active,
      button: true,
      label: destination.label,
      child: Tooltip(
        message: destination.label,
        child: GestureDetector(
          onTap: onTap,
          behavior: HitTestBehavior.opaque,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            curve: Curves.easeOutCubic,
            height: 58,
            decoration: BoxDecoration(
              color: active ? colors.accent : Colors.transparent,
              borderRadius: BorderRadius.circular(
                18 * GlassThemeExt.of(context).radiusScale,
              ),
              border: active && style == GlassStyle.glass && !colors.isDark
                  ? Border.all(color: Glass.ink, width: 1.5)
                  : null,
              boxShadow: active && style == GlassStyle.glass && !colors.isDark
                  ? const [BoxShadow(color: Glass.ink, offset: Offset(2, 2))]
                  : null,
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  active ? destination.activeIcon : destination.icon,
                  size: 20,
                  color: color,
                ),
                const SizedBox(height: 3),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    destination.label,
                    maxLines: 1,
                    style: GlassText.body(
                      9,
                      weight: FontWeight.w700,
                      color: color,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _SideRailButton extends StatelessWidget {
  const _SideRailButton({
    required this.icon,
    required this.tooltip,
    required this.colors,
    required this.onTap,
  });

  final IconData icon;
  final String tooltip;
  final GlassColors colors;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: tooltip,
      child: Tooltip(
        message: tooltip,
        child: GestureDetector(
          onTap: onTap,
          behavior: HitTestBehavior.opaque,
          child: SizedBox(
            width: 58,
            height: 48,
            child: Icon(icon, size: 20, color: colors.fg2),
          ),
        ),
      ),
    );
  }
}
