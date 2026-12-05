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
  static const green = Color(0xFF0A5C36), blue = Color(0xFF0072C6),
      navy = Color(0xFF0B2E4F), gold = Color(0xFF1EB53A), goldDeep = Color(0xFF0072C6);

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

    // body: flat green
    canvas.drawPath(shield, Paint()..color = green);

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
    canvas.drawPath(sea, Paint()..color = blue);
    canvas.restore();

    // gold rim
    canvas.drawPath(shield, Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.2
      ..color = goldDeep);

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
    final base = Paint()..color = goldDeep;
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

/// SLIPR emblem: the official logo artwork when present (assets/branding/slipr_mark.png),
/// otherwise the vector emblem.
class BrandMark extends StatelessWidget {
  final double size;
  const BrandMark({super.key, this.size = 40});
  @override
  Widget build(BuildContext context) => SizedBox(
        width: size, height: size,
        child: Image.asset('assets/branding/slipr_mark.png', fit: BoxFit.contain, filterQuality: FilterQuality.high,
            errorBuilder: (_, _, _) => Center(child: LogoMark(size: size * .86))),
      );
}

/// Full lockup: emblem + SLIPR wordmark.
class LogoLockup extends StatelessWidget {
  final double size;
  final bool light;
  const LogoLockup({super.key, this.size = 40, this.light = false});
  @override
  Widget build(BuildContext context) {
    final dark = light || Theme.of(context).brightness == Brightness.dark;
    final ink = dark ? Colors.white : const Color(0xFF00357A);
    final mark = BrandMark(size: size * 1.55);
    return Row(mainAxisSize: MainAxisSize.min, children: [
      // On dark surfaces the seal sits on a white tile so its navy lettering stays legible.
      dark ? Container(padding: EdgeInsets.all(size * .08), decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(6)), child: mark) : mark,
      SizedBox(width: size * .26),
      Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
        Text('SLIPR', style: TextStyle(fontFamily: 'PlexSans', fontWeight: FontWeight.w700, fontSize: size * .56, color: ink, height: 1, letterSpacing: size * .03)),
        SizedBox(height: size * .07),
        Text('INTELLECTUAL PROPERTY REGISTRY', style: TextStyle(fontFamily: 'PlexSans', fontSize: size * .19, fontWeight: FontWeight.w600,
            letterSpacing: size * .02, color: ink.withValues(alpha: .7))),
      ]),
    ]);
  }
}

/// Full official logo (with tagline) for large placements; falls back to the lockup.
class FullLogo extends StatelessWidget {
  final double height;
  const FullLogo({super.key, this.height = 160});
  @override
  Widget build(BuildContext context) => Image.asset('assets/branding/slipr_logo.png', height: height, fit: BoxFit.contain,
      filterQuality: FilterQuality.high, errorBuilder: (_, _, _) => LogoLockup(size: height * .32));
}
