import 'dart:math' as math;
import 'package:flutter/material.dart';

/// IP-SL emblem: a heraldic shield in the colours of the Sierra Leone flag
/// (green hills, white band, blue sea) guarding a lightbulb whose filament is a
/// keyhole — "ideas, protected". Drawn as vectors so it is crisp at any size.
class LogoMark extends StatelessWidget {
  final double size;
  const LogoMark({super.key, this.size = 40});
  @override
  Widget build(BuildContext context) =>
      SizedBox(width: size, height: size * 1.16, child: CustomPaint(painter: _LogoPainter()));
}

class _LogoPainter extends CustomPainter {
  static const green = Color(0xFF0E7A4F), greenDeep = Color(0xFF064E3B), blue = Color(0xFF1D6FD8),
      navy = Color(0xFF0B1E3A), gold = Color(0xFFF2B33D), goldDeep = Color(0xFFC9962B);

  @override
  void paint(Canvas canvas, Size s) {
    canvas.scale(s.width / 100, s.height / 116);

    final shield = Path()
      ..moveTo(50, 3)
      ..cubicTo(64, 10, 80, 13, 95, 14)
      ..cubicTo(96, 60, 82, 93, 50, 113)
      ..cubicTo(18, 93, 4, 60, 5, 14)
      ..cubicTo(20, 13, 36, 10, 50, 3)
      ..close();

    // soft drop shadow
    canvas.drawPath(shield.shift(const Offset(0, 3)), Paint()
      ..color = Colors.black.withValues(alpha: .22)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4));

    // body: green gradient
    canvas.drawPath(shield, Paint()
      ..shader = const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [green, greenDeep])
          .createShader(const Rect.fromLTWH(0, 0, 100, 116)));

    canvas.save();
    canvas.clipPath(shield);
    // white band (wave)
    final white = Path()
      ..moveTo(0, 80)
      ..quadraticBezierTo(25, 70, 50, 78)
      ..quadraticBezierTo(75, 86, 100, 74)
      ..lineTo(100, 116)
      ..lineTo(0, 116)
      ..close();
    canvas.drawPath(white, Paint()..color = Colors.white);
    // blue sea (wave)
    final sea = Path()
      ..moveTo(0, 88)
      ..quadraticBezierTo(25, 79, 50, 87)
      ..quadraticBezierTo(75, 95, 100, 83)
      ..lineTo(100, 116)
      ..lineTo(0, 116)
      ..close();
    canvas.drawPath(sea, Paint()
      ..shader = const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [blue, Color(0xFF0F4FA8)])
          .createShader(const Rect.fromLTWH(0, 80, 100, 36)));
    // subtle sheen across the top-left
    canvas.drawPath(Path()..moveTo(5, 14)..lineTo(50, 3)..lineTo(50, 60)..lineTo(5, 70)..close(),
        Paint()..color = Colors.white.withValues(alpha: .06));
    canvas.restore();

    // gold rim
    canvas.drawPath(shield, Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.2
      ..shader = const LinearGradient(colors: [gold, goldDeep, gold]).createShader(const Rect.fromLTWH(0, 0, 100, 116)));

    // rays of light
    final ray = Paint()
      ..color = gold
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round;
    const c = Offset(50, 42);
    for (final a in [-150, -120, -90, -60, -30]) {
      final r = a * math.pi / 180;
      canvas.drawLine(c + Offset(math.cos(r), math.sin(r)) * 24, c + Offset(math.cos(r), math.sin(r)) * 30, ray);
    }

    // bulb
    final bulb = Path()
      ..addOval(Rect.fromCircle(center: c, radius: 18))
      ..moveTo(40, 54)
      ..lineTo(60, 54)
      ..lineTo(57, 63)
      ..lineTo(43, 63)
      ..close();
    canvas.drawPath(bulb, Paint()..color = Colors.white);
    // screw base
    final base = Paint()..color = gold;
    canvas.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(42, 64, 16, 3.4), const Radius.circular(1.5)), base);
    canvas.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(43, 68.5, 14, 3.4), const Radius.circular(1.5)), base);
    canvas.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(46, 73, 8, 3), const Radius.circular(1.5)), base);

    // keyhole cut into the bulb
    final key = Paint()..color = navy;
    canvas.drawCircle(const Offset(50, 39), 5.5, key);
    canvas.drawPath(Path()..moveTo(47.2, 41)..lineTo(52.8, 41)..lineTo(55, 53)..lineTo(45, 53)..close(), key);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Full lockup: emblem + wordmark.
class LogoLockup extends StatelessWidget {
  final double size;
  final bool light;
  const LogoLockup({super.key, this.size = 40, this.light = false});
  @override
  Widget build(BuildContext context) {
    final dark = light || Theme.of(context).brightness == Brightness.dark;
    final ink = dark ? Colors.white : const Color(0xFF0B1E3A);
    return Row(mainAxisSize: MainAxisSize.min, children: [
      LogoMark(size: size),
      SizedBox(width: size * .28),
      Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
        RichText(
          text: TextSpan(style: TextStyle(fontFamily: 'PlusJakartaSans', fontWeight: FontWeight.w900, fontSize: size * .52, color: ink, letterSpacing: -.5, height: 1), children: [
            const TextSpan(text: 'IP'),
            TextSpan(text: '·', style: TextStyle(color: _LogoPainter.gold, fontSize: size * .6)),
            TextSpan(text: 'SL', style: TextStyle(color: dark ? const Color(0xFF6EE7B7) : _LogoPainter.green)),
          ]),
        ),
        SizedBox(height: size * .06),
        Text('REGISTRAR GENERAL · SIERRA LEONE',
            style: TextStyle(fontFamily: 'PlusJakartaSans', fontSize: size * .2, fontWeight: FontWeight.w700, letterSpacing: size * .035, color: ink.withValues(alpha: .6))),
      ]),
    ]);
  }
}
