import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'glass.dart';
import 'l10n.dart';
import 'theme.dart';

/// Scaffold berlatar kaca: bloom dirender sekali di belakang seluruh isi
/// (termasuk app bar), lalu Scaffold dibiarkan transparan.
class GlassScaffold extends StatelessWidget {
  const GlassScaffold({
    super.key,
    this.appBar,
    this.body,
    this.floatingActionButton,
    this.floatingActionButtonLocation,
    this.bottomNavigationBar,
    this.bottomSheet,
    this.drawer,
    this.endDrawer,
    this.backgroundColor,
    this.resizeToAvoidBottomInset,
    this.extendBody = false,
    this.extendBodyBehindAppBar = false,
    this.persistentFooterButtons,
    this.blooms = GlassBloom.dashboard,
  });

  final PreferredSizeWidget? appBar;
  final Widget? body;
  final Widget? floatingActionButton;
  final FloatingActionButtonLocation? floatingActionButtonLocation;
  final Widget? bottomNavigationBar;
  final Widget? bottomSheet;
  final Widget? drawer;
  final Widget? endDrawer;
  final Color? backgroundColor;
  final bool? resizeToAvoidBottomInset;
  final bool extendBody;
  final bool extendBodyBehindAppBar;
  final List<Widget>? persistentFooterButtons;
  final GlassBloom blooms;

  @override
  Widget build(BuildContext context) {
    return GlassBackground(
      blooms: blooms,
      child: Scaffold(
        backgroundColor: backgroundColor ?? Colors.transparent,
        appBar: appBar,
        body: body,
        floatingActionButton: floatingActionButton,
        floatingActionButtonLocation: floatingActionButtonLocation,
        bottomNavigationBar: bottomNavigationBar,
        bottomSheet: bottomSheet,
        drawer: drawer,
        endDrawer: endDrawer,
        resizeToAvoidBottomInset: resizeToAvoidBottomInset,
        extendBody: extendBody,
        extendBodyBehindAppBar: extendBodyBehindAppBar,
        persistentFooterButtons: persistentFooterButtons,
      ),
    );
  }
}

/// Kartu kaca: dipakai hampir semua layar. Tint opsional untuk kartu status
/// (mis. merah muda saat gagal) tanpa kehilangan material kacanya.
class SoftCard extends StatefulWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final Color? color;
  final Gradient? gradient;
  final Color? borderColor;
  final VoidCallback? onTap;
  final double radius;
  final bool shadow;
  final double borderWidth;
  final double blur;

  /// Menampilkan bingkai aksen saat kartu sedang dipilih (master-detail).
  final bool selected;

  const SoftCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.color,
    this.gradient,
    this.borderColor,
    this.onTap,
    this.radius = 20,
    this.shadow = true,
    this.borderWidth = 1,
    this.blur = 0,
    this.selected = false,
  });

  @override
  State<SoftCard> createState() => _SoftCardState();
}

class _SoftCardState extends State<SoftCard> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final card = GlassPanel(
      padding: widget.padding,
      radius: widget.radius,
      blur: widget.blur,
      tint: widget.color,
      borderColor: widget.selected
          ? GlassColors.of(context).accent
          : widget.borderColor,
      borderWidth: widget.selected ? 1.8 : widget.borderWidth,
      shadow: widget.shadow,
      gradient: widget.gradient,
      shadows: GlassColors.of(context).softShadow,
      child: widget.child,
    );
    if (widget.onTap == null) {
      return RepaintBoundary(child: card);
    }
    return Semantics(
      button: true,
      selected: widget.selected,
      child: GestureDetector(
        onTapDown: (_) => setState(() => _pressed = true),
        onTapUp: (_) => setState(() => _pressed = false),
        onTapCancel: () => setState(() => _pressed = false),
        onTap: () {
          HapticFeedback.selectionClick();
          widget.onTap!();
        },
        child: AnimatedScale(
          scale: _pressed ? 0.975 : 1,
          duration: const Duration(milliseconds: 130),
          curve: Curves.easeOut,
          child: RepaintBoundary(child: card),
        ),
      ),
    );
  }
}

/// Kartu gradasi pekat untuk hero/CTA yang butuh kontras tinggi.
class GradientCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final Gradient? gradient;
  final double radius;
  final VoidCallback? onTap;

  const GradientCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(18),
    this.gradient,
    this.radius = 22,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final content = Container(
      padding: padding,
      decoration: BoxDecoration(
        gradient: gradient ?? Palette.brandGradient,
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(color: Glass.ink, width: 1.4),
        boxShadow: [
          BoxShadow(
            color: Glass.ink.withValues(alpha: 0.22),
            blurRadius: 26,
            spreadRadius: -16,
            offset: const Offset(0, 14),
          ),
        ],
      ),
      child: child,
    );
    if (onTap == null) return content;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () {
          HapticFeedback.selectionClick();
          onTap!();
        },
        borderRadius: BorderRadius.circular(radius),
        child: content,
      ),
    );
  }
}

/// Judul bagian: tanda stabilo kecil + judul display.
class SectionHeader extends StatelessWidget {
  final String title;
  final String? subtitle;
  final Widget? action;

  const SectionHeader({
    super.key,
    required this.title,
    this.subtitle,
    this.action,
  });

  @override
  Widget build(BuildContext context) {
    final c = GlassColors.of(context);
    final style = GlassThemeExt.of(context).style;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Container(
          width: 5,
          height: 17,
          margin: const EdgeInsets.only(right: 9),
          decoration: BoxDecoration(
            color: c.accent,
            borderRadius: BorderRadius.circular(999),
            border: style == GlassStyle.glass
                ? Border.all(color: Glass.ink, width: 1)
                : null,
          ),
        ),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: Theme.of(context).textTheme.titleLarge),
              if (subtitle != null) ...[
                const SizedBox(height: 3),
                Text(
                  subtitle!,
                  style: Theme.of(
                    context,
                  ).textTheme.bodySmall?.copyWith(color: c.fg2),
                ),
              ],
            ],
          ),
        ),
        if (action != null) action!,
      ],
    );
  }
}

/// Header halaman dengan badge ikon tinta, judul besar, dan deskripsi singkat.
class PageHeader extends StatelessWidget {
  final String title;
  final String? subtitle;
  final String? eyebrow;
  final IconData? icon;
  final List<Widget> actions;
  final Color? accent;

  const PageHeader({
    super.key,
    required this.title,
    this.subtitle,
    this.eyebrow,
    this.icon,
    this.actions = const [],
    this.accent,
  });

  @override
  Widget build(BuildContext context) {
    final c = GlassColors.of(context);
    final style = GlassThemeExt.of(context).style;
    final badgeBg = c.isDark
        ? c.accent
        : (style == GlassStyle.glass ? c.fg : c.accent);
    final badgeFg = c.isDark
        ? c.onAccent
        : (style == GlassStyle.glass ? c.accent : c.onAccent);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (icon != null) ...[
          Container(
            width: 46,
            height: 46,
            decoration: BoxDecoration(
              color: badgeBg,
              borderRadius: BorderRadius.circular(
                15 * GlassThemeExt.of(context).radiusScale,
              ),
              border: style == GlassStyle.glass
                  ? Border.all(color: badgeBg, width: 1.4)
                  : null,
              boxShadow: [
                BoxShadow(
                  color: Glass.ink.withValues(alpha: c.isDark ? 0.55 : 0.20),
                  blurRadius: 18,
                  spreadRadius: -10,
                  offset: const Offset(0, 9),
                ),
              ],
            ),
            child: Icon(icon, color: badgeFg, size: 22),
          ),
          const SizedBox(width: 13),
        ],
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (eyebrow != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 2),
                  child: Text(
                    eyebrow!.toUpperCase(),
                    style: GlassText.body(
                      9.5,
                      weight: FontWeight.w700,
                      color: c.fg3,
                      letterSpacing: 1.8,
                    ),
                  ),
                ),
              Text(
                title,
                style: Theme.of(context).textTheme.displaySmall?.copyWith(
                  fontSize: 27,
                  letterSpacing: -1,
                ),
              ),
              if (subtitle != null) ...[
                const SizedBox(height: 4),
                Text(
                  subtitle!,
                  style: Theme.of(
                    context,
                  ).textTheme.bodySmall?.copyWith(height: 1.45, color: c.fg2),
                ),
              ],
            ],
          ),
        ),
        if (actions.isNotEmpty) ...[const SizedBox(width: 8), ...actions],
      ],
    );
  }
}

/// Tombol ikon kaca bulat (mis. refresh di header halaman).
class GlassIconButton extends StatelessWidget {
  const GlassIconButton({
    super.key,
    required this.icon,
    required this.onPressed,
    this.tooltip,
    this.size = 38,
    this.iconSize = 18,
  });

  final Widget icon;
  final VoidCallback? onPressed;
  final String? tooltip;
  final double size;
  final double iconSize;

  @override
  Widget build(BuildContext context) {
    final c = GlassColors.of(context);
    return IconButton(
      onPressed: onPressed,
      tooltip: tooltip,
      icon: icon,
      iconSize: iconSize,
      style: IconButton.styleFrom(
        backgroundColor: c.isDark
            ? Colors.white.withValues(alpha: 0.07)
            : Colors.white.withValues(alpha: 0.62),
        foregroundColor: c.fg,
        disabledForegroundColor: c.fg3,
        side: BorderSide(color: c.isDark ? c.hairline : c.edge),
        minimumSize: Size(size, size),
        maximumSize: Size(size, size),
        padding: EdgeInsets.zero,
        shape: const CircleBorder(),
      ),
    );
  }
}

class IconBadge extends StatelessWidget {
  final IconData icon;
  final Color color;
  final double size;
  final double radius;

  const IconBadge({
    super.key,
    required this.icon,
    required this.color,
    this.size = 40,
    this.radius = 13,
  });

  @override
  Widget build(BuildContext context) {
    final c = GlassColors.of(context);
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: color.withValues(alpha: c.isDark ? 0.22 : 0.16),
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(
          color: color.withValues(alpha: c.isDark ? 0.30 : 0.22),
        ),
      ),
      child: Icon(icon, color: color, size: size * 0.52),
    );
  }
}

class StatusPill extends StatelessWidget {
  final String status;

  const StatusPill(this.status, {super.key});

  @override
  Widget build(BuildContext context) {
    final c = GlassColors.of(context);
    final active = status == 'active';
    final unknown = status == 'unknown' || status.isEmpty;
    final color = active
        ? (c.isDark ? Glass.mint : Glass.green)
        : unknown
        ? c.fg2
        : Glass.pink;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: c.isDark ? 0.18 : 0.13),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: color.withValues(alpha: 0.4)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 6,
            height: 6,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
          const SizedBox(width: 6),
          Text(
            active
                ? L10n.t('common.online')
                : unknown
                ? '—'
                : L10n.t('common.offline'),
            style: TextStyle(
              color: color,
              fontWeight: FontWeight.w800,
              fontSize: 10.5,
            ),
          ),
        ],
      ),
    );
  }
}

class MeterBar extends StatelessWidget {
  final double value;
  final Color color;
  final double height;

  const MeterBar(this.value, this.color, {super.key, this.height = 7});

  @override
  Widget build(BuildContext context) {
    final c = GlassColors.of(context);
    final pct = value.clamp(0, 100).toDouble();
    return ClipRRect(
      borderRadius: BorderRadius.circular(999),
      child: LinearProgressIndicator(
        value: pct / 100,
        minHeight: height,
        backgroundColor: c.track,
        color: color,
      ),
    );
  }
}

class EmptyState extends StatelessWidget {
  final IconData icon;
  final String title;
  final String? body;
  final Widget? action;
  final Color? color;

  const EmptyState({
    super.key,
    required this.icon,
    required this.title,
    this.body,
    this.action,
    this.color,
  });

  @override
  Widget build(BuildContext context) {
    final c = GlassColors.of(context);
    final tint = color ?? c.fg2;
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 40),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            IconBadge(icon: icon, color: tint, size: 62, radius: 22),
            const SizedBox(height: 16),
            Text(
              title,
              textAlign: TextAlign.center,
              style: context.theme.textTheme.titleMedium,
            ),
            if (body != null) ...[
              const SizedBox(height: 6),
              Text(
                body!,
                textAlign: TextAlign.center,
                style: context.theme.textTheme.bodySmall,
              ),
            ],
            if (action != null) ...[const SizedBox(height: 16), action!],
          ],
        ),
      ),
    );
  }
}

class LoadingState extends StatelessWidget {
  final String? label;

  const LoadingState({super.key, this.label});

  @override
  Widget build(BuildContext context) {
    final c = GlassColors.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              width: 26,
              height: 26,
              child: CircularProgressIndicator(
                strokeWidth: 2.6,
                color: c.isDark ? c.accent : c.fg,
              ),
            ),
            if (label != null) ...[
              const SizedBox(height: 14),
              Text(label!, style: context.theme.textTheme.bodySmall),
            ],
          ],
        ),
      ),
    );
  }
}

/// Chip filter dengan state aktif yang jelas.
class FilterPill extends StatelessWidget {
  final String label;
  final bool active;
  final VoidCallback onTap;
  final IconData? icon;
  final Color? color;

  const FilterPill({
    super.key,
    required this.label,
    required this.active,
    required this.onTap,
    this.icon,
    this.color,
  });

  @override
  Widget build(BuildContext context) {
    final c = GlassColors.of(context);
    final style = GlassThemeExt.of(context).style;
    final tint = color ?? c.accent;
    final fg = active ? (color != null ? Glass.ink : c.onAccent) : c.fg2;
    return AnimatedContainer(
      duration: const Duration(milliseconds: 180),
      decoration: BoxDecoration(
        color: active
            ? tint
            : (c.isDark
                  ? Colors.white.withValues(alpha: 0.07)
                  : Colors.white.withValues(alpha: 0.60)),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(
          color: active
              ? (style == GlassStyle.glass && !c.isDark
                    ? Glass.ink
                    : Colors.transparent)
              : (c.isDark ? c.hairline : c.edge),
          width: active && style == GlassStyle.glass && !c.isDark ? 1.2 : 1,
        ),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () {
            HapticFeedback.selectionClick();
            onTap();
          },
          borderRadius: BorderRadius.circular(999),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 8),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (icon != null) ...[
                  Icon(icon, size: 14, color: fg),
                  const SizedBox(width: 5),
                ],
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w800,
                    color: fg,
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

class MiniStat extends StatelessWidget {
  final String label;
  final String value;
  final Color color;
  final IconData? icon;

  const MiniStat({
    super.key,
    required this.label,
    required this.value,
    required this.color,
    this.icon,
  });

  @override
  Widget build(BuildContext context) {
    final c = GlassColors.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
      decoration: BoxDecoration(
        color: color.withValues(alpha: c.isDark ? 0.18 : 0.11),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.28)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 13, color: color),
            const SizedBox(width: 5),
          ],
          Text(
            label,
            style: TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w700,
              color: c.fg2,
            ),
          ),
          const SizedBox(width: 6),
          Text(
            value,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w800,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}

/// Grid diagonal halus untuk hero card.
class GridTexture extends CustomPainter {
  final Color color;
  final double size;

  const GridTexture({required this.color, this.size = 26});

  @override
  void paint(Canvas canvas, Size canvasSize) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 1;
    for (double x = 0; x < canvasSize.width; x += size) {
      canvas.drawLine(Offset(x, 0), Offset(x, canvasSize.height), paint);
    }
    for (double y = 0; y < canvasSize.height; y += size) {
      canvas.drawLine(Offset(0, y), Offset(canvasSize.width, y), paint);
    }
  }

  @override
  bool shouldRepaint(covariant GridTexture old) =>
      old.color != color || old.size != size;
}

/// Placeholder shimmer ringan untuk skeleton loader.
class Skeleton extends StatefulWidget {
  final double width;
  final double height;
  final double radius;

  const Skeleton({
    super.key,
    this.width = double.infinity,
    this.height = 14,
    this.radius = 8,
  });

  @override
  State<Skeleton> createState() => _SkeletonState();
}

class _SkeletonState extends State<Skeleton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1100),
  )..repeat(reverse: true);

  late final Animation<double> _alpha = Tween<double>(
    begin: 0.45,
    end: 1.0,
  ).animate(CurvedAnimation(parent: _controller, curve: Curves.easeInOut));

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = GlassColors.of(context);
    return AnimatedBuilder(
      animation: _alpha,
      builder: (context, _) {
        return Container(
          width: widget.width,
          height: widget.height,
          decoration: BoxDecoration(
            color: (c.isDark ? Colors.white : Glass.ink).withValues(
              alpha: _alpha.value * (c.isDark ? 0.10 : 0.08),
            ),
            borderRadius: BorderRadius.circular(widget.radius),
          ),
        );
      },
    );
  }
}

/// Kartu skeleton yang mimikri `SoftCard`.
class SkeletonCard extends StatelessWidget {
  final int lines;
  final EdgeInsetsGeometry padding;

  const SkeletonCard({
    super.key,
    this.lines = 3,
    this.padding = const EdgeInsets.all(16),
  });

  @override
  Widget build(BuildContext context) {
    return SoftCard(
      padding: padding,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Skeleton(width: 40, height: 40, radius: 13),
              const SizedBox(width: 12),
              Expanded(child: Skeleton(width: 120, height: 14, radius: 6)),
              const Skeleton(width: 56, height: 18, radius: 999),
            ],
          ),
          for (var i = 0; i < lines; i++) ...[
            const SizedBox(height: 10),
            Skeleton(width: i.isEven ? 220 : 160, height: 12, radius: 6),
          ],
        ],
      ),
    );
  }
}
