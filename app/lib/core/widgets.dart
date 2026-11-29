import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'l10n.dart';
import 'theme.dart';

class SoftCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final Color? color;
  final VoidCallback? onTap;
  final double radius;

  const SoftCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(20),
    this.color,
    this.onTap,
    this.radius = 16,
  });

  @override
  Widget build(BuildContext context) {
    final borderColor = context.isDark ? Palette.cream : Palette.neoBorder;
    final card = Container(
      padding: padding,
      decoration: BoxDecoration(
        color: color ?? (context.isDark ? Palette.surfaceDark : Colors.white),
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(color: borderColor, width: 2.5),
        boxShadow: [
          BoxShadow(
            color: context.isDark
                ? Colors.black.withValues(alpha: 0.7)
                : Palette.neoBorder,
            offset: const Offset(5, 5),
            blurRadius: 0,
          ),
        ],
      ),
      child: child,
    );
    if (onTap == null) return card;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () {
          HapticFeedback.selectionClick();
          onTap!();
        },
        borderRadius: BorderRadius.circular(radius),
        child: card,
      ),
    );
  }
}

class SectionHeader extends StatelessWidget {
  final String title;
  final String? subtitle;
  final Widget? action;

  const SectionHeader({super.key, required this.title, this.subtitle, this.action});

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: Theme.of(context).textTheme.titleLarge),
              if (subtitle != null) ...[
                const SizedBox(height: 2),
                Text(subtitle!, style: Theme.of(context).textTheme.bodySmall),
              ],
            ],
          ),
        ),
        if (action != null) action!,
      ],
    );
  }
}

class StatusPill extends StatelessWidget {
  final String status;

  const StatusPill(this.status, {super.key});

  @override
  Widget build(BuildContext context) {
    final active = status == 'active';
    final unknown = status == 'unknown' || status.isEmpty;
    final color = active
        ? Palette.pine
        : unknown
            ? Palette.inkSoft
            : Palette.rose;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: context.isDark ? 0.3 : 0.18),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(
          color: context.isDark ? Palette.cream : Palette.neoBorder,
          width: 1.5,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 7,
            height: 7,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
          const SizedBox(width: 7),
          Text(
            active
                ? L10n.t('common.online')
                : unknown
                    ? '—'
                    : L10n.t('common.offline'),
            style: TextStyle(color: color, fontWeight: FontWeight.w800, fontSize: 12),
          ),
        ],
      ),
    );
  }
}

class MeterBar extends StatelessWidget {
  final double value;
  final Color color;

  const MeterBar(this.value, this.color, {super.key});

  @override
  Widget build(BuildContext context) {
    final pct = value.clamp(0, 100).toDouble();
    return ClipRRect(
      borderRadius: BorderRadius.circular(999),
      child: LinearProgressIndicator(
        value: pct / 100,
        minHeight: 8,
        backgroundColor: context.isDark
            ? Colors.white.withValues(alpha: 0.09)
            : Palette.creamDeep.withValues(alpha: 0.7),
        color: color,
      ),
    );
  }
}

/// Grid diagonal halus seperti hero meowslim.id.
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
