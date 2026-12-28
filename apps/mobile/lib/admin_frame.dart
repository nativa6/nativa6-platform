import 'dart:math' as math;
// ignore_for_file: deprecated_member_use
import 'package:flutter/material.dart';

/// Moldura animada exclusiva da conta ADM oficial do Nativa6.
class Nativa6AdminFrame extends StatefulWidget {
  const Nativa6AdminFrame({
    super.key,
    required this.child,
    this.size = 144,
  });

  final Widget child;
  final double size;

  @override
  State<Nativa6AdminFrame> createState() => _Nativa6AdminFrameState();
}

class _Nativa6AdminFrameState extends State<Nativa6AdminFrame>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 3600),
  )..repeat();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final size = widget.size;
    return SizedBox(
      width: size,
      height: size,
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, _) => Stack(
          clipBehavior: Clip.none,
          alignment: Alignment.center,
          children: [
            CustomPaint(
              size: Size.square(size),
              painter: _AdminFramePainter(_controller.value),
            ),
            Positioned(
              left: size * .205,
              right: size * .205,
              top: size * .205,
              bottom: size * .205,
              child: ClipOval(child: widget.child),
            ),
          ],
        ),
      ),
    );
  }
}

class _AdminFramePainter extends CustomPainter {
  _AdminFramePainter(this.progress);
  final double progress;

  static const violet = Color(0xFF9D35FF);
  static const deepPurple = Color(0xFF3B087D);
  static const gold = Color(0xFFFFD66B);
  static const paleGold = Color(0xFFFFF0B5);

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width;
    final center = Offset(s / 2, s / 2);
    final radius = s * .335;
    final pulse = .72 + .28 * math.sin(progress * math.pi * 2);

    final glow = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = s * .065
      ..color = violet.withValues(alpha: .22 + .18 * pulse)
      ..maskFilter = MaskFilter.blur(BlurStyle.normal, s * .045);
    canvas.drawCircle(center, radius, glow);

    final ring = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = s * .038
      ..shader = const SweepGradient(
        colors: [paleGold, violet, Color(0xFFE9B8FF), gold, deepPurple, paleGold],
      ).createShader(Rect.fromCircle(center: center, radius: radius));
    canvas.drawCircle(center, radius, ring);

    final inner = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = s * .012
      ..color = Colors.white.withValues(alpha: .82);
    canvas.drawCircle(center, radius - s * .026, inner);

    _drawWing(canvas, s, true, pulse);
    _drawWing(canvas, s, false, pulse);
    _drawCrown(canvas, s, center);
    _drawPlaque(canvas, s);

    // Reflexo luminoso que percorre a borda continuamente.
    final angle = progress * math.pi * 2 - math.pi / 2;
    final glintPoint = Offset(
      center.dx + math.cos(angle) * radius,
      center.dy + math.sin(angle) * radius,
    );
    canvas.drawCircle(
      glintPoint,
      s * .035,
      Paint()
        ..color = Colors.white.withValues(alpha: .85)
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, s * .025),
    );

    for (var i = 0; i < 6; i++) {
      final a = progress * math.pi * 2 + i * math.pi / 3;
      final p = Offset(
        center.dx + math.cos(a) * s * .445,
        center.dy + math.sin(a) * s * .445,
      );
      final starPaint = Paint()
        ..color = paleGold.withValues(alpha: .45 + .5 * pulse)
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, s * .012);
      canvas.drawCircle(p, s * .012, starPaint);
      canvas.drawLine(
        p.translate(-s * .018, 0),
        p.translate(s * .018, 0),
        starPaint,
      );
      canvas.drawLine(
        p.translate(0, -s * .018),
        p.translate(0, s * .018),
        starPaint,
      );
    }
  }

  void _drawWing(Canvas canvas, double s, bool left, double pulse) {
    canvas.save();
    if (!left) {
      canvas.translate(s, 0);
      canvas.scale(-1, 1);
    }
    final path = Path()
      ..moveTo(s * .20, s * .43)
      ..cubicTo(s * .035, s * .34, s * .045, s * .17, s * .18, s * .075)
      ..cubicTo(s * .15, s * .20, s * .31, s * .23, s * .34, s * .34)
      ..cubicTo(s * .29, s * .31, s * .25, s * .35, s * .20, s * .43)
      ..close();
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.fill
        ..shader = LinearGradient(
          colors: [deepPurple, violet.withValues(alpha: .9), const Color(0xFF170827)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ).createShader(Rect.fromLTWH(s * .05, s * .06, s * .32, s * .38)),
    );
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = s * .012
        ..color = gold.withValues(alpha: .8 * pulse),
    );
    for (var i = 0; i < 4; i++) {
      final feather = Path()
        ..moveTo(s * (.17 + i * .025), s * (.14 + i * .055))
        ..quadraticBezierTo(
          s * (.10 + i * .018), s * (.19 + i * .06),
          s * (.19 + i * .025), s * (.27 + i * .045),
        );
      canvas.drawPath(
        feather,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = s * .012
          ..strokeCap = StrokeCap.round
          ..color = const Color(0xFFE9B8FF).withValues(alpha: .85),
      );
    }
    canvas.restore();
  }

  void _drawCrown(Canvas canvas, double s, Offset center) {
    final crown = Path()
      ..moveTo(s * .34, s * .205)
      ..lineTo(s * .31, s * .105)
      ..lineTo(s * .405, s * .16)
      ..lineTo(s * .50, s * .045)
      ..lineTo(s * .595, s * .16)
      ..lineTo(s * .69, s * .105)
      ..lineTo(s * .66, s * .205)
      ..close();
    canvas.drawPath(
      crown,
      Paint()
        ..shader = const LinearGradient(
          colors: [paleGold, gold, Color(0xFFB66B12)],
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
        ).createShader(Rect.fromLTWH(s * .3, s * .04, s * .4, s * .18)),
    );
    canvas.drawPath(
      crown,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = s * .012
        ..color = const Color(0xFFFFF4C8),
    );
    canvas.drawCircle(Offset(s * .5, s * .105), s * .025,
        Paint()..color = violet);
  }

  void _drawPlaque(Canvas canvas, double s) {
    final rect = Rect.fromLTWH(s * .27, s * .765, s * .46, s * .17);
    final rrect = RRect.fromRectAndRadius(rect, Radius.circular(s * .045));
    canvas.drawRRect(
      rrect,
      Paint()
        ..color = const Color(0xFF13091F)
        ..style = PaintingStyle.fill,
    );
    canvas.drawRRect(
      rrect,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = s * .014
        ..shader = const LinearGradient(
          colors: [paleGold, gold, violet, paleGold],
        ).createShader(rect),
    );
    final painter = TextPainter(
      text: TextSpan(
        text: 'ADM',
        style: TextStyle(
          fontSize: s * .105,
          fontWeight: FontWeight.w900,
          letterSpacing: s * .008,
          foreground: Paint()
            ..shader = const LinearGradient(
              colors: [Colors.white, gold, Color(0xFFE7A72F)],
            ).createShader(rect),
          shadows: [
            Shadow(color: violet.withValues(alpha: .9), blurRadius: s * .025),
          ],
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout(maxWidth: rect.width);
    painter.paint(
      canvas,
      Offset(rect.center.dx - painter.width / 2,
          rect.center.dy - painter.height / 2 - s * .006),
    );
  }

  @override
  bool shouldRepaint(covariant _AdminFramePainter oldDelegate) =>
      oldDelegate.progress != progress;
}
