import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/l10n.dart';
import '../core/theme.dart';
import '../core/widgets.dart';
import '../services/opencode_api.dart';
import '../state/app_state.dart';

/// Ruangan agen AI ringan: dirender di device dengan CustomPainter.
/// Sumber aktivitas = `AiPhaseEvent` dari OpenCode yang sudah ada.
class OpsRoomScreen extends StatefulWidget {
  const OpsRoomScreen({super.key});

  @override
  State<OpsRoomScreen> createState() => _OpsRoomScreenState();
}

class _OpsRoomScreenState extends State<OpsRoomScreen> {
  Timer? _ticker;
  int _tick = 0;

  @override
  void initState() {
    super.initState();
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      setState(() => _tick++);
    });
  }

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final event = state.aiPhase.value;
    final idle = event == null ||
        DateTime.now().difference(event.time) > const Duration(seconds: 30);
    final phase = idle ? null : event.phase;
    final phaseLabel = phase == null
        ? L10n.t('opsRoom.idle')
        : L10n.t('ai.phase.${phase.name}');
    final elapsed = event == null
        ? 0
        : DateTime.now().difference(event.time).inSeconds;

    return Scaffold(
      appBar: AppBar(
        title: Text(L10n.t('opsRoom.title')),
        actions: [
          IconButton(
            tooltip: L10n.t('nav.ai'),
            onPressed: () => Navigator.of(context).pushNamed('/ai'),
            icon: const Icon(Icons.chat_bubble_outline_rounded),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 40),
        children: [
          PageHeader(
            eyebrow: 'OpenCode • SSH',
            title: L10n.t('opsRoom.title'),
            subtitle: L10n.t('opsRoom.subtitle'),
            icon: Icons.apartment_rounded,
            accent: Palette.tangerine,
          ),
          const SizedBox(height: 18),
          SoftCard(
            padding: const EdgeInsets.all(6),
            radius: 24,
            child: AspectRatio(
              aspectRatio: 4 / 3,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(18),
                child: CustomPaint(
                  painter: _OpsRoomPainter(phase: phase, tick: _tick),
                  child: const SizedBox.expand(),
                ),
              ),
            ),
          ),
          const SizedBox(height: 14),
          SoftCard(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                IconBadge(
                  icon: idle
                      ? Icons.hourglass_empty_rounded
                      : Icons.bolt_rounded,
                  color: idle ? Palette.inkSoft : Palette.tangerine,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        phaseLabel,
                        style: context.theme.textTheme.titleMedium,
                      ),
                      const SizedBox(height: 2),
                      Text(
                        idle
                            ? L10n.t('opsRoom.idleSub')
                            : (event.detail ?? event.tool ?? L10n.t('opsRoom.working')),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: context.theme.textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
                if (!idle)
                  Text(
                    L10n.t('opsRoom.elapsed', {'s': '$elapsed'}),
                    style: context.theme.textTheme.bodySmall?.copyWith(
                      fontWeight: FontWeight.w800,
                      color: Palette.tangerineDeep,
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          SectionHeader(
            title: L10n.t('opsRoom.legend'),
            subtitle: L10n.t('opsRoom.legendSub'),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final p in AiPhase.values)
                _PhaseChip(phase: p, active: p == phase),
            ],
          ),
          const SizedBox(height: 18),
          FilledButton.icon(
            onPressed: () => Navigator.of(context).pushNamed('/ai'),
            icon: const Icon(Icons.auto_awesome_rounded),
            label: Text(L10n.t('opsRoom.openAi')),
          ),
        ],
      ),
    );
  }
}

class _PhaseChip extends StatelessWidget {
  final AiPhase phase;
  final bool active;

  const _PhaseChip({required this.phase, required this.active});

  @override
  Widget build(BuildContext context) {
    final color = active ? Palette.tangerine : Palette.inkSoft;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: active ? 0.18 : 0.07),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Text(
        L10n.t('ai.phase.${phase.name}'),
        style: TextStyle(
          fontSize: 11,
          fontWeight: active ? FontWeight.w800 : FontWeight.w600,
          color: color,
        ),
      ),
    );
  }
}

class _OpsRoomPainter extends CustomPainter {
  final AiPhase? phase;
  final int tick;

  const _OpsRoomPainter({this.phase, required this.tick});

  @override
  bool shouldRepaint(covariant _OpsRoomPainter old) =>
      old.phase != phase || old.tick != tick;

  @override
  void paint(Canvas canvas, Size size) {
    final bg = Paint()..color = const Color(0xFFFDF7EC);
    canvas.drawRect(Offset.zero & size, bg);

    final tw = size.width / 8.5;
    final th = tw * 0.50;
    final center = Offset(size.width / 2, size.height * 0.54);
    Offset iso(double x, double y) => Offset(
          center.dx + (x - y) * tw * 0.5,
          center.dy + (x + y) * th * 0.5,
        );

    Path quad(double x, double y, double w, double d) {
      final p0 = iso(x, y);
      final p1 = iso(x + w, y);
      final p2 = iso(x + w, y + d);
      final p3 = iso(x, y + d);
      return Path()
        ..moveTo(p0.dx, p0.dy)
        ..lineTo(p1.dx, p1.dy)
        ..lineTo(p2.dx, p2.dy)
        ..lineTo(p3.dx, p3.dy)
        ..close();
    }

    void tile(double x, double y, Color color) {
      final paint = Paint()
        ..color = color
        ..style = PaintingStyle.fill;
      canvas.drawPath(quad(x, y, 1, 1), paint);
      canvas.drawPath(
        quad(x, y, 1, 1),
        Paint()
          ..color = const Color(0x1A26221F)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 0.6,
      );
    }

    // Lantai isometrik.
    for (var x = -3; x <= 3; x++) {
      for (var y = -2; y <= 2; y++) {
        tile(
          x.toDouble(),
          y.toDouble(),
          ((x + y).isEven)
              ? const Color(0xFFF7ECDA)
              : const Color(0xFFF2E2CB),
        );
      }
    }

    void box(double x, double y, double w, double d, double h, Color top) {
      final up = Offset(0, -h);
      final p1 = iso(x + w, y);
      final p2 = iso(x + w, y + d);
      final p3 = iso(x, y + d);
      final face = Paint()..color = Color.lerp(top, const Color(0xFF26221F), 0.22)!;
      final side = Paint()..color = Color.lerp(top, const Color(0xFF26221F), 0.36)!;
      canvas.drawPath(
        Path()
          ..moveTo(p1.dx, p1.dy)
          ..lineTo(p2.dx, p2.dy)
          ..lineTo(p2.dx + up.dx, p2.dy + up.dy)
          ..lineTo(p1.dx + up.dx, p1.dy + up.dy)
          ..close(),
        side,
      );
      canvas.drawPath(
        Path()
          ..moveTo(p3.dx, p3.dy)
          ..lineTo(p2.dx, p2.dy)
          ..lineTo(p2.dx + up.dx, p2.dy + up.dy)
          ..lineTo(p3.dx + up.dx, p3.dy + up.dy)
          ..close(),
        face,
      );
      final topPath = quad(x, y, w, d).shift(up);
      canvas.drawPath(topPath, Paint()..color = top);
    }

    // Meja kerja & rak server.
    box(0, 0, 1.6, 1.0, tw * 0.30, const Color(0xFFF0A868));
    box(-2.4, -1, 0.9, 1.4, tw * 0.55, const Color(0xFF5BA8E8));
    box(2.0, -1, 1.0, 1.2, tw * 0.42, const Color(0xFF2F6153));

    void agent(double x, double y, bool active, double bob) {
      final p = iso(x, y);
      final scale = tw / 26;
      final color = active ? const Color(0xFFC96A1E) : const Color(0xFF6B6158);
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset(p.dx, p.dy + 1),
          width: 15 * scale,
          height: 6 * scale,
        ),
        Paint()..color = const Color(0x2626221F),
      );
      final head = Offset(p.dx, p.dy - 24 * scale + bob);
      canvas.drawCircle(head, 4.6 * scale, Paint()..color = color);
      final body = Paint()
        ..color = color
        ..strokeWidth = 2.4 * scale
        ..strokeCap = StrokeCap.round;
      canvas.drawLine(
        Offset(p.dx, head.dy + 5 * scale),
        Offset(p.dx, p.dy - 8 * scale + bob),
        body,
      );
      canvas.drawLine(
        Offset(p.dx - 6 * scale, head.dy + 10 * scale),
        Offset(p.dx + 6 * scale, head.dy + 10 * scale),
        body,
      );
      canvas.drawLine(
        Offset(p.dx, p.dy - 8 * scale + bob),
        Offset(p.dx - 5 * scale, p.dy),
        body,
      );
      canvas.drawLine(
        Offset(p.dx, p.dy - 8 * scale + bob),
        Offset(p.dx + 5 * scale, p.dy),
        body,
      );
      if (active) {
        canvas.drawCircle(
          Offset(head.dx, head.dy - 11 * scale),
          2.6 * scale,
          Paint()..color = const Color(0xFF2F6153),
        );
      }
    }

    final bob = (tick % 2 == 0) ? -1.5 : 1.0;
    agent(-0.4, 1.5, phase == AiPhase.thinking || phase == AiPhase.uploading, bob);
    agent(0.9, 1.2, phase == AiPhase.reading || phase == AiPhase.writing, -bob);
    agent(2.2, 0.9, phase == AiPhase.building || phase == AiPhase.running, bob);
  }
}
